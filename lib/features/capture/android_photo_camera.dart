import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PhotoResolution {
  final int width, height;
  final bool maximumPixelMode;
  final String? openId, physicalId;
  final double? logicalZoomMin, logicalZoomMax;
  const PhotoResolution(this.width, this.height,
      {this.maximumPixelMode = false,
      this.openId,
      this.physicalId,
      this.logicalZoomMin,
      this.logicalZoomMax});
  factory PhotoResolution.fromMap(Map<dynamic, dynamic> map) =>
      PhotoResolution(map['width'] as int, map['height'] as int,
          maximumPixelMode: map['maximumPixelMode'] == true,
          openId: map['openId'] as String?,
          physicalId: map['physicalId'] as String?,
          logicalZoomMin: (map['logicalZoomMin'] as num?)?.toDouble(),
          logicalZoomMax: (map['logicalZoomMax'] as num?)?.toDouble());
  bool get usesLogicalZoom =>
      logicalZoomMin != null &&
      logicalZoomMax != null &&
      !maximumPixelMode &&
      width * height <= 13500000;
  int get pixels => width * height;
  Map<String, Object> get arguments =>
      {'width': width, 'height': height, 'maximumPixelMode': maximumPixelMode};
}

class PhotoLens {
  final String id, openId;
  final String? physicalId;
  final bool front;
  final int orientation;
  final double baseZoom, maxZoom;
  final List<PhotoResolution> resolutions;
  PhotoLens.fromMap(Map<dynamic, dynamic> map)
      : id = map['id'] as String,
        openId = map['openId'] as String,
        physicalId = map['physicalId'] as String?,
        front = map['front'] == true,
        orientation = map['orientation'] as int,
        baseZoom = normalizeOpticalZoom((map['baseZoom'] as num).toDouble()),
        maxZoom = (map['maxZoom'] as num).toDouble(),
        resolutions = (map['sizes'] as List)
            .map((s) => PhotoResolution.fromMap({
                  'openId': map['openId'],
                  'physicalId': map['physicalId'],
                  'logicalZoomMin': map['logicalZoomMin'],
                  'logicalZoomMax': map['logicalZoomMax'],
                  ...s as Map
                }))
            .toList();
  CameraDescription get description => CameraDescription(
      name: id,
      lensDirection:
          front ? CameraLensDirection.front : CameraLensDirection.back,
      sensorOrientation: orientation);

  /// Try the largest advertised JPEG first, preserving alternate routes for
  /// the same size. If an identical size works in both pixel modes, prefer
  /// the default mode for its preview compatibility.
  List<PhotoResolution> get captureModes {
    final ranked = resolutions.indexed.toList()
      ..sort((a, b) {
        final size = b.$2.pixels.compareTo(a.$2.pixels);
        if (size != 0) return size;
        if (a.$2.maximumPixelMode != b.$2.maximumPixelMode) {
          return a.$2.maximumPixelMode ? 1 : -1;
        }
        return a.$1.compareTo(b.$1);
      });
    return ranked.map((entry) => entry.$2).toList();
  }
}

/// SurfaceTexture already rotates the sensor buffer to native display orientation.
/// Only compensate for display rotation here, as in camera_android's preview.
int texturePreviewQuarterTurns(int displayRotation) =>
    ((360 - displayRotation) % 360) ~/ 90;

Size orientedPreviewSize(
        Size buffer, int sensorOrientation, int displayRotation) =>
    (sensorOrientation - displayRotation).abs() % 180 == 90
        ? Size(buffer.height, buffer.width)
        : buffer;

double normalizeOpticalZoom(double value) {
  for (final standard in [.5, .6, 1.0, 2.0, 3.0, 5.0, 10.0]) {
    if ((value - standard).abs() / standard < .12) return standard;
  }
  return double.parse(value.toStringAsFixed(2));
}

PhotoLens choosePhotoLens(List<PhotoLens> lenses, double zoom) {
  final sorted = lenses.where((l) => !l.front).toList()
    ..sort((a, b) => a.baseZoom.compareTo(b.baseZoom));
  return sorted.lastWhere((l) => l.baseZoom <= zoom + .02,
      orElse: () => sorted.first);
}

/// Keeps the existing Flutter camera UI, using a still-photo Camera2 backend.
class AndroidPhotoController extends CameraController {
  static const channel = MethodChannel('cardex/photo_camera');
  final PhotoLens lens;
  final PhotoResolution resolution;
  int? _texture;
  double _minExposure = 0, _maxExposure = 0;
  bool _released = false;
  bool _detached = false;
  final bool preserveRetiredOnClose;
  final double initialZoom;
  int previewRotation = 90;
  AndroidPhotoController(this.lens, this.resolution,
      {this.preserveRetiredOnClose = false, this.initialZoom = 1})
      : super(lens.description, ResolutionPreset.max, enableAudio: false);
  static Future<List<PhotoLens>> discover() async {
    final data = await channel.invokeListMethod<dynamic>('catalog') ?? [];
    final unique = <String, PhotoLens>{};
    for (final raw in data) {
      final lens = PhotoLens.fromMap(raw as Map);
      final key = '${lens.front}:${lens.baseZoom}';
      final previous = unique[key];
      if (previous == null) {
        unique[key] = lens;
      } else {
        // Logical and direct physical aliases may expose different JPEG modes.
        // Retain each mode with the route that actually advertised it.
        for (final resolution in lens.resolutions) {
          if (!previous.resolutions.any((r) =>
              r.width == resolution.width &&
              r.height == resolution.height &&
              r.maximumPixelMode == resolution.maximumPixelMode &&
              r.openId == resolution.openId &&
              r.physicalId == resolution.physicalId)) {
            previous.resolutions.add(resolution);
          }
        }
      }
    }
    return unique.values.toList()
      ..sort((a, b) => a.front != b.front
          ? (a.front ? 1 : -1)
          : a.baseZoom.compareTo(b.baseZoom));
  }

  @override
  Future<void> initialize() async {
    try {
      final data = (await channel.invokeMapMethod<String, dynamic>('open', {
        'openId': resolution.openId ?? lens.openId,
        'physicalId':
            resolution.openId == null ? lens.physicalId : resolution.physicalId,
        'zoom': initialZoom,
        ...resolution.arguments,
      }))!;
      _texture = (data['texture'] as num).toInt();
      _minExposure = (data['minExposure'] as num).toDouble();
      _maxExposure = (data['maxExposure'] as num).toDouble();
      if (_released) return;
      value = value.copyWith(
          isInitialized: true,
          previewSize: Size((data['previewWidth'] as num).toDouble(),
              (data['previewHeight'] as num).toDouble()),
          focusPointSupported: data['focusSupported'] == true,
          exposurePointSupported: data['exposureSupported'] == true);
    } on PlatformException catch (e) {
      throw CameraException(e.code, e.message);
    }
  }

  Future<void> _set(String method, Object? setting) =>
      channel.invokeMethod<void>(method, {'value': setting});
  @override
  Future<double> getMinZoomLevel() async =>
      resolution.usesLogicalZoom ? resolution.logicalZoomMin! : 1;
  @override
  Future<double> getMaxZoomLevel() async =>
      resolution.usesLogicalZoom ? resolution.logicalZoomMax! : lens.maxZoom;
  @override
  Future<double> getMinExposureOffset() async => _minExposure;
  @override
  Future<double> getMaxExposureOffset() async => _maxExposure;
  @override
  Future<void> setZoomLevel(double zoom) => _set('zoom', zoom);
  @override
  Future<double> setExposureOffset(double offset) async =>
      (await channel.invokeMethod<num>('exposure', {'value': offset}))!
          .toDouble();
  @override
  Future<void> setFlashMode(FlashMode mode) async {
    await _set('flash', mode.name);
    value = value.copyWith(flashMode: mode);
  }

  Future<void> _point(String method, Offset? point) {
    if (point == null) {
      return channel.invokeMethod<void>(method, {'x': null, 'y': null});
    }
    final x = lens.front ? 1 - point.dx : point.dx;
    final y = point.dy;
    final sensor = switch ((previewRotation ~/ 90) % 4) {
      1 => Offset(y, 1 - x),
      2 => Offset(1 - x, 1 - y),
      3 => Offset(1 - y, x),
      _ => Offset(x, y),
    };
    return channel.invokeMethod<void>(method, {'x': sensor.dx, 'y': sensor.dy});
  }

  @override
  Future<void> setFocusPoint(Offset? point) => _point('focusPoint', point);
  @override
  Future<void> setExposurePoint(Offset? point) =>
      _point('exposurePoint', point);
  @override
  Future<void> setFocusMode(FocusMode mode) => _set('focusMode', mode.name);
  @override
  Future<void> setExposureMode(ExposureMode mode) =>
      _set('exposureMode', mode.name);
  @override
  Future<XFile> takePicture() async =>
      XFile((await channel.invokeMethod<String>('capture'))!);
  @override
  Widget buildPreview() => Texture(textureId: _texture!);

  /// Detach the camera while keeping its last displayed frame alive.
  Future<void> suspendForSwitch() async {
    if (_released || _detached) return;
    await channel.invokeMethod<void>('suspend');
    _detached = true;
  }

  @override
  Future<void> dispose() async {
    if (_released) return;
    _released = true;
    if (_detached) {
      await channel.invokeMethod<void>('releaseTexture', {'texture': _texture});
    } else {
      await channel
          .invokeMethod<void>('close', {'keepRetired': preserveRetiredOnClose});
    }
    await super.dispose();
  }
}

class NativePhotoPreview extends StatefulWidget {
  final AndroidPhotoController controller;
  final bool landscape;
  const NativePhotoPreview(
      {super.key, required this.controller, required this.landscape});
  @override
  State<NativePhotoPreview> createState() => _NativePhotoPreviewState();
}

class _NativePhotoPreviewState extends State<NativePhotoPreview>
    with WidgetsBindingObserver {
  int _rotation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void didUpdateWidget(NativePhotoPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.landscape != widget.landscape) {
      _refresh();
    }
  }

  @override
  void didChangeMetrics() {
    _refresh();
  }

  Future<void> _refresh() async {
    final rotation =
        await AndroidPhotoController.channel.invokeMethod<int>('rotation') ?? 0;
    if (mounted && rotation != _rotation) setState(() => _rotation = rotation);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lens = widget.controller.lens;
    final degrees =
        (lens.orientation + (lens.front ? _rotation : -_rotation) + 360) % 360;
    widget.controller.previewRotation = degrees;
    final size = orientedPreviewSize(
        widget.controller.value.previewSize!, lens.orientation, _rotation);
    return FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(
        width: size.width,
        height: size.height,
        child: RotatedBox(
          quarterTurns: texturePreviewQuarterTurns(_rotation),
          child: widget.controller.buildPreview(),
        ),
      ),
    );
  }
}
