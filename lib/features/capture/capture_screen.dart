import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../../core/services/location_service.dart';
import '../../core/theme/app_fonts.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/liquid_glass.dart';
import '../validation/validation_screen.dart';
import '../gallery/gallery_viewmodel.dart';
import 'photo_framing.dart';
import 'android_photo_camera.dart';
import 'import_queue_screen.dart';

class CaptureScreen extends ConsumerStatefulWidget {
  @visibleForTesting
  final bool? useNativeCamera;
  const CaptureScreen({super.key, this.useNativeCamera});

  @override
  ConsumerState<CaptureScreen> createState() => _CaptureScreenState();
}

/// Pourquoi le viseur n'est pas disponible.
///
/// L'ecran basculait auparavant sur un fond noir muet quelle que soit la
/// cause : l'utilisateur ayant refuse la permission n'avait aucun moyen de
/// comprendre ce qui se passait, ni quoi faire.
enum CameraUnavailableReason {
  permissionRefusee,
  aucuneCamera,
  erreurTechnique
}

class _CaptureScreenState extends ConsumerState<CaptureScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  List<PhotoLens> _lenses = [];
  bool _hasOpenedCamera = false;
  AndroidPhotoController? _previousPreview;
  final _retiredPreviews = <AndroidPhotoController>{};
  final _retirementTimers = <Timer>{};
  ({double target, bool optical})? _pendingZoom;
  double? _gestureZoomTarget;
  ({
    AndroidPhotoController from,
    double fromZoom,
    double targetZoom
  })? _previewHandoff;
  bool _zoomWorker = false;
  final _failedLensIds = <String>{};
  bool _starting = false;
  bool _inForeground = true;
  bool get _landscape =>
      MediaQuery.orientationOf(context) == Orientation.landscape;
  static const _cameraOrientations = [
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight
  ];
  bool _isInitialized = false;
  bool _cameraUnavailable = false;
  CameraUnavailableReason? _unavailableReason;

  /// Empeche deux bascules simultanees : deux appuis rapides sur le bouton de
  /// retournement appelaient dispose() deux fois sur le meme controleur.
  bool _isSwitchingCamera = false;
  int _currentCameraIndex = 0;
  ({int index, double zoom})? _rearBeforeSelfie;
  final double _flipTurns = 0;

  // Zoom
  double _minZoomLevel = 1.0;
  double _maxZoomLevel = 1.0;
  final _zoomLevel = ValueNotifier<double>(1);
  double get _currentZoomLevel => _zoomLevel.value;
  set _currentZoomLevel(double value) => _zoomLevel.value = value;
  double _zoomScaleBase = 1.0;

  // Reglages
  FlashMode _flashMode = FlashMode.off;
  PhotoFormat _format = PhotoFormat.portrait34;
  bool _showGrid = false;
  bool _isGpsEnabled = true;

  // Mise au point et exposition
  Offset? _focusPoint; // dans le repere du viseur
  bool _focusLocked = false;
  bool _focusVisible = false;
  Timer? _focusTimer;
  double _minExposure = 0;
  double _maxExposure = 0;
  double _exposure = 0;
  bool _adjustingExposure = false;

  // Declenchement
  bool _isCapturing = false;
  bool _shutterDown = false;
  late final AnimationController _blink;

  // Bulle d'information (« Flash auto », « 1:1 »…)
  String? _hud;
  Timer? _hudTimer;

  @override
  void initState() {
    super.initState();
    _blink = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 260));
    WidgetsBinding.instance.addObserver(this);
    unawaited(SystemChrome.setPreferredOrientations(_cameraOrientations));
    _initCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focusTimer?.cancel();
    _hudTimer?.cancel();
    _blink.dispose();
    _zoomLevel.dispose();
    _controller?.dispose();
    for (final timer in _retirementTimers) {
      timer.cancel();
    }
    for (final controller in _retiredPreviews) {
      controller.dispose();
    }
    _retiredPreviews.clear();
    unawaited(
        SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (state == AppLifecycleState.resumed) {
      _inForeground = true;
      if (!_isInitialized) _initCamera();
      return;
    }
    if (state == AppLifecycleState.inactive &&
        controller?.value.isInitialized != true) {
      return;
    }

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _inForeground = false;
      _pendingZoom = null;
      _gestureZoomTarget = null;
      _previewHandoff = null;
      _previousPreview = null;
      for (final retired in _retiredPreviews) {
        retired.dispose();
      }
      _retiredPreviews.clear();
      // Liberer le capteur en arriere-plan : le garder monopolise la camera
      // pour les autres applications et fait echouer la reprise sur Android.
      _controller = null;
      _isInitialized = false;
      controller?.dispose();
      if (mounted) setState(() {});
    }
  }

  // ── Camera ────────────────────────────────────────────────────────────────

  void _markUnavailable(CameraUnavailableReason reason) {
    if (!mounted) return;
    setState(() {
      _cameraUnavailable = true;
      _unavailableReason = reason;
      _isInitialized = false;
    });
  }

  Future<void> _initCamera() async {
    if (_starting || _isSwitchingCamera || !mounted || !_inForeground) return;
    _starting = true;
    try {
      if (widget.useNativeCamera ?? Platform.isAndroid) {
        _failedLensIds.clear();
        _lenses = await AndroidPhotoController.discover();
        _cameras = _lenses.map((lens) => lens.description).toList();
        if (!_hasOpenedCamera && _lenses.isNotEmpty) {
          final rear = _lenses.where((l) => !l.front).toList();
          if (rear.isNotEmpty) {
            final main = rear.reduce((a, b) =>
                (a.baseZoom - 1).abs() <= (b.baseZoom - 1).abs() ? a : b);
            _currentCameraIndex = _lenses.indexOf(main);
          }
        }
      } else {
        _cameras = await availableCameras();
      }
      if (_cameras.isEmpty) {
        _markUnavailable(CameraUnavailableReason.aucuneCamera);
        return;
      }
      await _startController(_cameras[_currentCameraIndex % _cameras.length]);
    } on CameraException catch (e) {
      if (e.code == 'cancelled') return;
      // Le plugin remonte un code distinct quand l'utilisateur a refuse.
      const refus = {
        'CameraAccessDenied',
        'CameraAccessDeniedWithoutPrompt',
        'CameraAccessRestricted',
      };
      _markUnavailable(refus.contains(e.code)
          ? CameraUnavailableReason.permissionRefusee
          : CameraUnavailableReason.erreurTechnique);
    } catch (_) {
      _markUnavailable(CameraUnavailableReason.erreurTechnique);
    } finally {
      _starting = false;
      if (mounted &&
          _inForeground &&
          _controller == null &&
          !_cameraUnavailable) {
        unawaited(_initCamera());
      }
    }
  }

  Future<void> _startController(CameraDescription camera,
      {double? zoom}) async {
    final lens = _lenses.where((lens) => lens.id == camera.name).firstOrNull;
    CameraController? opened;
    if (lens == null) {
      opened =
          CameraController(camera, ResolutionPreset.max, enableAudio: false);
      _controller = opened;
      await opened.initialize();
    } else {
      Object? failure;
      for (final mode in lens.captureModes) {
        if (!mounted || !_inForeground) {
          throw CameraException('cancelled', 'Camera left foreground');
        }
        final candidate = AndroidPhotoController(lens, mode,
            preserveRetiredOnClose: _retiredPreviews.isNotEmpty,
            initialZoom:
                lens.front ? 1 : (zoom ?? lens.baseZoom) / lens.baseZoom);
        _controller = candidate;
        try {
          await candidate.initialize();
          opened = candidate;
          break;
        } catch (e) {
          failure = e;
          await candidate.dispose();
          if (identical(_controller, candidate)) _controller = null;
          if (e is CameraException &&
              (e.code == 'cancelled' || e.code.startsWith('CameraAccess'))) {
            rethrow;
          }
        }
      }
      if (opened == null) {
        throw failure ??
            CameraException('cameraUnavailable', 'No capture mode available');
      }
    }
    final controller = opened;
    if (!mounted || !_inForeground || !identical(_controller, controller)) {
      await controller.dispose();
      throw CameraException('cancelled', 'Camera changed');
    }

    final minZoom = await controller.getMinZoomLevel();
    final maxZoom = await controller.getMaxZoomLevel();
    if (!mounted || !identical(_controller, controller)) return;
    _minZoomLevel = minZoom;
    _maxZoomLevel = maxZoom;
    if (lens != null && !lens.front) {
      final rear = _lenses.where((l) => !l.front).toList();
      _minZoomLevel = math.min(lens.baseZoom * minZoom,
          rear.map((l) => l.baseZoom).reduce(math.min));
      _maxZoomLevel = math.max(lens.baseZoom * maxZoom,
          rear.map((l) => l.baseZoom * l.maxZoom).reduce(math.max));
      _currentZoomLevel = (zoom ?? lens.baseZoom)
          .clamp(lens.baseZoom * minZoom, lens.baseZoom * maxZoom);
    } else {
      _currentZoomLevel = 1.0.clamp(_minZoomLevel, _maxZoomLevel);
    }
    try {
      _minExposure = await controller.getMinExposureOffset();
      _maxExposure = await controller.getMaxExposureOffset();
    } catch (_) {
      _minExposure = _maxExposure = 0;
    }
    _exposure = 0;
    _focusLocked = false;
    _focusVisible = false;

    // Le flash choisi survit au retournement quand le capteur le permet.
    try {
      await controller.setFlashMode(_flashMode);
    } catch (_) {
      _flashMode = FlashMode.off;
    }

    if (mounted && _inForeground && identical(_controller, controller)) {
      setState(() {
        _previousPreview = null;
        _hasOpenedCamera = true;
        _isInitialized = true;
        _cameraUnavailable = false;
        _unavailableReason = null;
      });
    }
  }

  bool get _hasPreview => _ready || _previousPreview != null;

  bool get _ready =>
      _isInitialized && _controller != null && !_cameraUnavailable;

  /// Rapport largeur / hauteur du capteur, tenu en portrait.
  double get _sensorRatio {
    final size = _controller?.value.previewSize;
    if (size == null) return 3 / 4;
    return _landscape ? size.width / size.height : size.height / size.width;
  }

  Future<void> _setZoom(double zoom, {bool gesture = false}) async {
    if ((!_ready && _previousPreview == null) || _isCapturing) return;
    final target = zoom.clamp(_minZoomLevel, _maxZoomLevel);
    _gestureZoomTarget = gesture ? target : null;
    _pendingZoom = (target: target, optical: !gesture);
    if (!_zoomWorker && !_isSwitchingCamera) await _drainZoom();
  }

  void _finishZoomGesture() {
    final target = _gestureZoomTarget;
    if (target != null) unawaited(_setZoom(target));
  }

  Future<void> _drainZoom() async {
    if (_zoomWorker) return;
    _zoomWorker = true;
    try {
      while (mounted && _inForeground && _pendingZoom != null) {
        final zoom = _pendingZoom!;
        final target = zoom.target;
        _pendingZoom = null;
        if (!_ready) break;
        if (_controller case final AndroidPhotoController controller) {
          final lens = controller.lens;
          if (zoom.optical && !lens.front) {
            final targetLens = choosePhotoLens(_lenses, target);
            // A logical zoom ratio does not promise a particular sensor. Use
            // the catalogued lens when crossing its optical zoom threshold.
            if (targetLens.id != lens.id &&
                !_failedLensIds.contains(targetLens.id)) {
              if (!await _switchTo(_lenses.indexOf(targetLens), zoom: target)) {
                _failedLensIds.add(targetLens.id);
              }
            }
          }
        }
        if (!_ready || !mounted || !_inForeground) break;
        final controller = _controller!;
        final base =
            controller is AndroidPhotoController && !controller.lens.front
                ? controller.lens.baseZoom
                : 1.0;
        try {
          final digital = (target / base).clamp(
              await controller.getMinZoomLevel(),
              await controller.getMaxZoomLevel());
          await controller.setZoomLevel(digital);
          if (mounted && identical(_controller, controller)) {
            _currentZoomLevel = digital * base;
          }
        } catch (_) {
          if (mounted) _showHud('Zoom indisponible sur cet objectif');
        }
      }
    } finally {
      _zoomWorker = false;
    }
  }

  void _retirePreview(AndroidPhotoController old) {
    late final Timer timer;
    timer = Timer(const Duration(milliseconds: 240), () {
      _retirementTimers.remove(timer);
      if (_retiredPreviews.remove(old)) unawaited(old.dispose());
      if (identical(_previewHandoff?.from, old)) _previewHandoff = null;
    });
    _retirementTimers.add(timer);
  }

  Future<bool> _switchTo(int index, {double? zoom}) async {
    if (_isSwitchingCamera || _isCapturing) return false;
    final oldIndex = _currentCameraIndex;
    final oldZoom = _currentZoomLevel;
    final old = _controller;
    setState(() {
      _isSwitchingCamera = true;
      _previewHandoff = old is AndroidPhotoController &&
              !old.lens.front &&
              zoom != null &&
              _cameras[index].lensDirection == CameraLensDirection.back
          ? (from: old, fromZoom: oldZoom, targetZoom: zoom)
          : null;
    });
    try {
      if (old is AndroidPhotoController) {
        await old.suspendForSwitch();
        if (!mounted || !_inForeground) {
          await old.dispose();
          return false;
        }
        _retiredPreviews.add(old);
        _previousPreview = old;
      } else {
        await old?.dispose();
      }
      if (!mounted || !_inForeground) return false;
      setState(() {
        _isInitialized = false;
        _controller = null;
        _currentCameraIndex = index;
      });
      await _startController(_cameras[index], zoom: zoom);
      return true;
    } catch (_) {
      await _controller?.dispose();
      _controller = null;
      if (!mounted || !_inForeground) return false;
      _currentCameraIndex = oldIndex;
      try {
        await _startController(_cameras[oldIndex], zoom: oldZoom);
      } catch (_) {
        _previousPreview = null;
        _markUnavailable(CameraUnavailableReason.erreurTechnique);
      }
      if (mounted) _showHud('Objectif indisponible · zoom numérique conservé');
      return false;
    } finally {
      if (old is AndroidPhotoController && _retiredPreviews.contains(old)) {
        _retirePreview(old);
      }
      if (mounted) {
        setState(() => _isSwitchingCamera = false);
        if (_pendingZoom != null && !_zoomWorker) unawaited(_drainZoom());
        if (_controller == null && !_cameraUnavailable && _inForeground) {
          unawaited(_initCamera());
        }
      }
    }
  }

  int get _selfieTargetIndex {
    if (!_ready || _isSwitchingCamera || _isCapturing) return -1;
    final front =
        _controller!.description.lensDirection == CameraLensDirection.front;
    final previous = _rearBeforeSelfie;
    if (front &&
        previous != null &&
        previous.index < _cameras.length &&
        _cameras[previous.index].lensDirection == CameraLensDirection.back) {
      return previous.index;
    }
    final direction =
        front ? CameraLensDirection.back : CameraLensDirection.front;
    return _cameras.indexWhere((camera) => camera.lensDirection == direction);
  }

  Future<void> _toggleCamera() async {
    final target = _selfieTargetIndex;
    if (target == -1) return;
    if (_cameras[target].lensDirection == CameraLensDirection.front) {
      _rearBeforeSelfie = (index: _currentCameraIndex, zoom: _currentZoomLevel);
      await _switchTo(target);
    } else {
      await _switchTo(target, zoom: _rearBeforeSelfie?.zoom);
    }
  }

  Future<T?> _choice<T>(List<(T, String)> choices, T selected,
          {String? hint}) =>
      showMenu<T>(
        context: context,
        position: RelativeRect.fromLTRB(
            math.max(16, MediaQuery.sizeOf(context).width - 310),
            MediaQuery.paddingOf(context).top + 65,
            16,
            0),
        color: const Color(0xF01D1D24),
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        items: [
          if (hint != null)
            PopupMenuItem<T>(
                enabled: false,
                height: 70,
                child: Text(hint,
                    style:
                        AppFonts.redHat(color: Colors.white60, fontSize: 12))),
          for (final (value, label) in choices)
            PopupMenuItem<T>(
                value: value,
                child: Row(children: [
                  Icon(value == selected ? Icons.check_rounded : null,
                      size: 18, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text(label,
                          style: AppFonts.redHat(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600))),
                ])),
        ],
      );

  Future<void> _cycleFlash() async {
    if (!_ready) return;
    final next = await _choice<FlashMode>([
      (FlashMode.off, 'Désactivé'),
      (FlashMode.auto, 'Automatique'),
      (FlashMode.always, 'Activé'),
      (FlashMode.torch, 'Lampe'),
    ], _flashMode);
    if (next == null || !mounted || !_ready) return;
    try {
      await _controller!.setFlashMode(next);
      unawaited(HapticFeedback.selectionClick());
      setState(() => _flashMode = next);
      _showHud(switch (next) {
        FlashMode.off => 'Flash désactivé',
        FlashMode.auto => 'Flash automatique',
        FlashMode.always => 'Flash activé',
        FlashMode.torch => 'Lampe allumée',
      });
    } catch (_) {
      _showHud('Flash indisponible sur cet objectif');
    }
  }

  Future<void> _cycleFormat() async {
    final selected = await _choice<PhotoFormat>([
      for (final format in PhotoFormat.values)
        (
          format,
          _landscape && format != PhotoFormat.square
              ? (format == PhotoFormat.portrait34 ? '4:3' : '16:9')
              : format.label
        ),
    ], _format);
    if (selected == null || !mounted) return;
    setState(() => _format = selected);
  }

  void _toggleGrid() {
    HapticFeedback.selectionClick();
    setState(() => _showGrid = !_showGrid);
    _showHud(_showGrid ? 'Grille affichée' : 'Grille masquée');
  }

  void _toggleGps() {
    HapticFeedback.selectionClick();
    setState(() => _isGpsEnabled = !_isGpsEnabled);
    // L'utilisateur doit savoir que ses coordonnees partent chez un tiers
    // avant de laisser l'option active.
    _showHud(
      _isGpsEnabled
          ? 'Lieu enregistré · nom trouvé via OpenStreetMap'
          : 'Lieu non enregistré',
      duration: const Duration(milliseconds: 2600),
    );
  }

  void _showHud(String text,
      {Duration duration = const Duration(milliseconds: 1400)}) {
    _hudTimer?.cancel();
    setState(() => _hud = text);
    _hudTimer = Timer(duration, () {
      if (mounted) setState(() => _hud = null);
    });
  }

  // ── Mise au point ─────────────────────────────────────────────────────────

  /// Convertit un point du viseur (recadre en `cover`) en coordonnees
  /// normalisees de l'apercu complet attendues par le plugin.
  Offset _toSensor(Offset local, Size box) {
    var x = local.dx / box.width;
    var y = local.dy / box.height;
    final sensor = _sensorRatio;
    final frame = box.width / box.height;
    if (frame > sensor) {
      y = 0.5 + (y - 0.5) * (sensor / frame);
    } else {
      x = 0.5 + (x - 0.5) * (frame / sensor);
    }
    return Offset(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0));
  }

  Future<void> _focusAt(Offset local, Size box, {bool lock = false}) async {
    if (!_ready) return;
    final controller = _controller!;
    final point = _toSensor(local, box);
    unawaited(HapticFeedback.selectionClick());

    setState(() {
      _focusPoint = local;
      _focusVisible = true;
      _focusLocked = lock;
      _exposure = 0;
    });
    _focusTimer?.cancel();
    if (!lock) {
      _focusTimer = Timer(const Duration(milliseconds: 2600), () {
        if (mounted && !_focusLocked && !_adjustingExposure) {
          setState(() => _focusVisible = false);
        }
      });
    }

    try {
      await controller.setExposureOffset(0);
      if (controller.value.focusPointSupported) {
        await controller.setFocusPoint(point);
      }
      if (controller.value.exposurePointSupported) {
        await controller.setExposurePoint(point);
      }
      await controller.setFocusMode(lock ? FocusMode.locked : FocusMode.auto);
      await controller
          .setExposureMode(lock ? ExposureMode.locked : ExposureMode.auto);
    } catch (e) {
      debugPrint('Mise au point impossible : $e');
    }
    if (lock) _showHud('Mise au point et exposition verrouillées');
  }

  Future<void> _unlockFocus() async {
    if (!_ready) return;
    setState(() {
      _focusLocked = false;
      _focusVisible = false;
    });
    try {
      await _controller!.setFocusMode(FocusMode.auto);
      await _controller!.setExposureMode(ExposureMode.auto);
      await _controller!.setFocusPoint(null);
      await _controller!.setExposurePoint(null);
    } catch (_) {}
  }

  Future<void> _nudgeExposure(double dy) async {
    if (!_ready || _maxExposure <= _minExposure) return;
    final range = _maxExposure - _minExposure;
    final next =
        (_exposure - dy / 220 * range).clamp(_minExposure, _maxExposure);
    if ((next - _exposure).abs() < 0.01) return;
    setState(() => _exposure = next);
    try {
      await _controller!.setExposureOffset(next);
    } catch (_) {}
  }

  // ── Capture ───────────────────────────────────────────────────────────────

  // Image JPEG 1x1 factice pour le mode simulateur.
  Future<File> _createMockImageFile() async {
    final tempDir = await getTemporaryDirectory();
    final mockFile = File(path.join(tempDir.path,
        'mock_capture_${DateTime.now().millisecondsSinceEpoch}.jpg'));

    final mockBytes = Uint8List.fromList([
      0xFF,
      0xD8,
      0xFF,
      0xEE,
      0x00,
      0x0E,
      0x41,
      0x64,
      0x6F,
      0x62,
      0x65,
      0x00,
      0x64,
      0x80,
      0x00,
      0x00,
      0x00,
      0x00,
      0xFF,
      0xDB,
      0x00,
      0x84,
      0x00,
      0x0C,
      0x08,
      0x08,
      0x08,
      0x08,
      0x08,
      0x08,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x01,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0x0C,
      0xFF,
      0xC0,
      0x00,
      0x11,
      0x08,
      0x00,
      0x01,
      0x00,
      0x01,
      0x03,
      0x01,
      0x11,
      0x00,
      0x02,
      0x11,
      0x01,
      0x03,
      0x11,
      0x01,
      0xFF,
      0xC4,
      0x00,
      0x15,
      0x00,
      0x01,
      0x01,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x05,
      0xFF,
      0xC4,
      0x00,
      0x14,
      0x10,
      0x01,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0xFF,
      0xC4,
      0x00,
      0x15,
      0x01,
      0x01,
      0x01,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x02,
      0xFF,
      0xC4,
      0x00,
      0x14,
      0x11,
      0x01,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0xFF,
      0xDA,
      0x00,
      0x0C,
      0x03,
      0x01,
      0x00,
      0x02,
      0x11,
      0x03,
      0x11,
      0x00,
      0x3F,
      0x00,
      0x00,
      0x94,
      0x80,
      0xFF,
      0xD9
    ]);

    await mockFile.writeAsBytes(mockBytes);
    return mockFile;
  }

  Future<void> _captureAndAnalyze() async {
    if (_isCapturing || !_ready || _isSwitchingCamera) return;
    final captureFormat = _format;
    final captureLandscape = _landscape;
    setState(() => _isCapturing = true);
    unawaited(HapticFeedback.mediumImpact());
    unawaited(_blink.forward(from: 0));

    try {
      File imageFile;
      final simulation = _cameraUnavailable || _controller == null;
      if (simulation) {
        imageFile = await _createMockImageFile();
      } else {
        final XFile file = await _controller!.takePicture();
        // La photo correspond a ce que montrait le viseur.
        imageFile = await PhotoFraming.apply(File(file.path), captureFormat,
            landscape: captureLandscape);
      }

      // Le releve part maintenant, sans bloquer la navigation : la position
      // qui compte est celle du declenchement, pas celle de la validation.
      final pendingLocation = _isGpsEnabled ? LocationService.current() : null;

      if (!mounted) return;

      await SystemChrome.setPreferredOrientations(
          [DeviceOrientation.portraitUp]);
      if (!mounted) return;
      unawaited(Navigator.of(context)
          .push(
        MaterialPageRoute<bool>(
          builder: (context) => ValidationScreen(
            imageFile: imageFile,
            isSimulation: simulation,
            isGpsEnabled: _isGpsEnabled,
            pendingLocation: pendingLocation,
          ),
        ),
      )
          .then((saved) {
        if (mounted) {
          unawaited(SystemChrome.setPreferredOrientations(_cameraOrientations));
          if (saved == true) {
            unawaited(ref.read(galleryViewModelProvider.notifier).reload());
          }
        }
      }));
    } catch (e) {
      if (mounted) _showHud('Capture impossible, réessayez');
      debugPrint('Erreur de capture : $e');
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  Future<void> _pickAndAnalyzeImage() async {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    if (!mounted) return;
    await Navigator.push<void>(
        context, MaterialPageRoute(builder: (_) => const ImportQueueScreen()));
    if (mounted) {
      await SystemChrome.setPreferredOrientations(_cameraOrientations);
    }
  }

  // ── Interface ─────────────────────────────────────────────────────────────

  static const double _topBarHeight = 60;
  static const double _zoomDockHeight = 44;

  Rect _fitViewfinder(Rect available, {required bool landscape}) {
    final ratio = landscape ? 1 / _format.ratio : _format.ratio;
    final width = math.min(available.width, available.height * ratio);
    return Rect.fromCenter(
        center: available.center, width: width, height: width / ratio);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (_landscape) return _buildLandscape(media);

    const barHeight = 96.0;
    final barBottom = media.padding.bottom + 12;
    final zoomBottom = barBottom + barHeight + 14;
    final frameTop = media.padding.top + _topBarHeight;
    final available = Rect.fromLTWH(
        0,
        frameTop,
        media.size.width,
        math.max(1,
            media.size.height - frameTop - zoomBottom - _zoomDockHeight - 12));
    final fullWidth = _format == PhotoFormat.tall916;
    final fullWidthHeight = media.size.width / _format.ratio;
    final vfRect = fullWidth
        ? Rect.fromLTWH(0, (media.size.height - fullWidthHeight) / 2,
            media.size.width, fullWidthHeight)
        : _fitViewfinder(available, landscape: false);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // Viseur, anime d'un format a l'autre
            AnimatedPositioned(
              duration: const Duration(milliseconds: 260),
              curve: const Cubic(0.16, 1, 0.3, 1),
              left: vfRect.left,
              top: vfRect.top,
              width: vfRect.width,
              height: vfRect.height,
              child: _buildViewfinder(vfRect.size),
            ),

            if (_hasPreview && _maxZoomLevel > _minZoomLevel)
              Positioned(
                left: 0,
                right: 0,
                bottom: zoomBottom,
                child: Center(child: _buildZoomBar()),
              ),

            // Barre du haut
            Positioned(
              top: media.padding.top + 8,
              left: 16,
              right: 16,
              child: _buildTopBar(),
            ),

            // Commandes du bas
            Positioned(
              left: 0,
              right: 0,
              bottom: barBottom,
              child: _buildBottomBar(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _preview() {
    final controller = _ready ? _controller! : _previousPreview!;
    if (controller is! AndroidPhotoController) {
      final size = controller.value.previewSize!;
      return FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: _landscape ? size.width : size.height,
            height: _landscape ? size.height : size.width,
            child: CameraPreview(controller),
          ));
    }
    // Platform reports sensor orientation; UI orientation chooses the viewport.
    // The display rotation is passed from Android for left/right accuracy below.
    final orientation = MediaQuery.orientationOf(context);
    final handoff = _previewHandoff;
    final outgoing = handoff != null && identical(handoff.from, controller);
    final beginScale = handoff != null && !outgoing
        ? math.max(1.0, handoff.fromZoom / _currentZoomLevel)
        : 1.0;
    final endScale =
        outgoing ? math.max(1.0, handoff.targetZoom / handoff.fromZoom) : 1.0;
    return AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        // Leave the outgoing image opaque under the incoming one. Fading
        // both layers at once exposes the black background between them.
        transitionBuilder: (child, animation) => AnimatedBuilder(
              animation: animation,
              child: child,
              builder: (context, child) => Opacity(
                opacity: animation.status == AnimationStatus.reverse
                    ? 1
                    : animation.value,
                child: child,
              ),
            ),
        // The texture must cover the selected viewport even during a lens fade.
        layoutBuilder: (current, previous) => Stack(
              fit: StackFit.expand,
              children: [...previous, if (current != null) current],
            ),
        child: TweenAnimationBuilder<double>(
            key: ObjectKey(controller),
            tween: Tween(begin: beginScale, end: endScale),
            duration: Duration(milliseconds: outgoing ? 420 : 220),
            curve: Curves.easeInOutCubic,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: NativePhotoPreview(
                controller: controller,
                landscape: orientation == Orientation.landscape)));
  }

  Widget _buildLandscape(MediaQueryData media) {
    final zoomBottom = media.padding.bottom + 12;
    final available = Rect.fromLTWH(
        media.padding.left + 16,
        media.padding.top + 64,
        math.max(1, media.size.width - media.padding.horizontal - 148),
        math.max(
            1,
            media.size.height -
                media.padding.top -
                64 -
                zoomBottom -
                _zoomDockHeight -
                12));
    final rect = _fitViewfinder(available, landscape: true);
    return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
            backgroundColor: Colors.black,
            body: Stack(children: [
              Positioned.fromRect(
                  rect: rect, child: _buildViewfinder(rect.size)),
              if (_hasPreview && _maxZoomLevel > _minZoomLevel)
                Positioned(
                    left: available.left,
                    width: available.width,
                    bottom: zoomBottom,
                    child: Center(child: _buildZoomBar())),
              Positioned(
                  top: media.padding.top + 8,
                  left: media.padding.left + 16,
                  right: media.padding.right + 16,
                  child: _buildTopBar()),
              Positioned(
                  right: media.padding.right + 12,
                  top: media.padding.top + 65,
                  bottom: media.padding.bottom + 12,
                  width: 96,
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        LiquidGlassCircle(
                            icon: Icons.photo_library_rounded,
                            onTap: _pickAndAnalyzeImage,
                            tone: GlassTone.dock,
                            blurBackdrop: false,
                            iconColor: Colors.white),
                        _buildShutter(),
                        LiquidGlassCircle(
                            icon: Icons.cameraswitch_rounded,
                            tooltip: 'Basculer avant/arrière',
                            onTap:
                                _selfieTargetIndex >= 0 ? _toggleCamera : null,
                            tone: GlassTone.dock,
                            blurBackdrop: false,
                            iconColor: Colors.white),
                      ])),
            ])));
  }

  Widget _buildViewfinder(Size box) {
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_ready || _previousPreview != null)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                if (_focusLocked) {
                  _unlockFocus();
                } else {
                  _focusAt(d.localPosition, box);
                }
              },
              onLongPressStart: (d) =>
                  _focusAt(d.localPosition, box, lock: true),
              onScaleStart: (d) {
                _zoomScaleBase = _currentZoomLevel;
                _adjustingExposure = false;
              },
              onScaleUpdate: (d) {
                if (d.pointerCount >= 2) {
                  _setZoom(_zoomScaleBase * d.scale, gesture: true);
                } else if (_focusVisible) {
                  // Glisser a la verticale apres une mise au point regle
                  // l'exposition, comme sur iPhone.
                  _adjustingExposure = true;
                  _focusTimer?.cancel();
                  _nudgeExposure(d.focalPointDelta.dy);
                }
              },
              onScaleEnd: (_) {
                _finishZoomGesture();
                if (_adjustingExposure && !_focusLocked) {
                  _focusTimer = Timer(const Duration(milliseconds: 2000), () {
                    if (mounted && !_focusLocked) {
                      setState(() => _focusVisible = false);
                    }
                  });
                }
                _adjustingExposure = false;
              },
              child: _preview(),
            )
          else if (_cameraUnavailable)
            _buildUnavailable()
          else
            const ColoredBox(color: Color(0xFF08080A)),

          if (_showGrid && _ready)
            const IgnorePointer(child: CustomPaint(painter: _GridPainter())),

          if (_focusPoint != null && _ready)
            _FocusRing(
              center: _focusPoint!,
              visible: _focusVisible,
              locked: _focusLocked,
              exposure: _maxExposure > _minExposure
                  ? (_exposure - _minExposure) / (_maxExposure - _minExposure)
                  : 0.5,
            ),

          // Bulle d'information
          Positioned(
            top: 14,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _hud == null ? 0 : 1,
                duration: const Duration(milliseconds: 180),
                child: Center(
                  child: GlassSurface(
                    tone: GlassTone.dock,
                    blurBackdrop: false,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Text(
                      _hud ?? '',
                      style: AppFonts.redHat(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Clignement du declenchement
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _blink,
              builder: (context, _) {
                final t = _blink.value;
                final o =
                    _blink.isAnimating ? math.sin(t * math.pi) * 0.85 : 0.0;
                return ColoredBox(color: Colors.black.withValues(alpha: o));
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    final (flashIcon, flashOn) = switch (_flashMode) {
      FlashMode.off => (Icons.flash_off_rounded, false),
      FlashMode.auto => (Icons.flash_auto_rounded, true),
      FlashMode.always => (Icons.flash_on_rounded, true),
      FlashMode.torch => (Icons.flashlight_on_rounded, true),
    };

    return SizedBox(
      height: 44,
      child: Row(
        children: [
          LiquidGlassCircle(
            icon: Icons.close_rounded,
            iconSize: 22,
            tone: GlassTone.dock,
            blurBackdrop: false,
            iconColor: Colors.white,
            tooltip: 'Fermer',
            onTap: () => Navigator.of(context).pop(),
          ),
          const Spacer(),
          GlassSurface(
            tone: GlassTone.dock,
            blurBackdrop: false,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _TopButton(
                  tooltip: 'Flash',
                  enabled: _ready,
                  onTap: _cycleFlash,
                  child: Icon(flashIcon,
                      size: 20, color: flashOn ? AppTheme.amber : Colors.white),
                ),
                _TopButton(
                  tooltip: 'Format',
                  enabled: !_isCapturing,
                  onTap: _cycleFormat,
                  child: Text(
                    _landscape && _format != PhotoFormat.square
                        ? (_format == PhotoFormat.portrait34 ? '4:3' : '16:9')
                        : _format.label,
                    style: AppFonts.redHat(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                _TopButton(
                  tooltip: 'Grille',
                  onTap: _toggleGrid,
                  child: Icon(
                    _showGrid ? Icons.grid_on_rounded : Icons.grid_off_rounded,
                    size: 19,
                    color: Colors.white.withValues(alpha: _showGrid ? 1 : 0.55),
                  ),
                ),
                _TopButton(
                  tooltip: 'Lieu',
                  onTap: _toggleGps,
                  child: Icon(
                    _isGpsEnabled
                        ? Icons.location_on_rounded
                        : Icons.location_off_rounded,
                    size: 20,
                    color: Colors.white
                        .withValues(alpha: _isGpsEnabled ? 1 : 0.55),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<double> get _zoomPresets {
    final presets = <double>[
      if (_minZoomLevel < 0.95) _minZoomLevel,
      1.0,
      if (_maxZoomLevel >= 2) 2.0,
      if (_lenses.isNotEmpty &&
          _controller is AndroidPhotoController &&
          !(_controller as AndroidPhotoController).lens.front)
        ..._lenses.where((l) => !l.front).map((l) => l.baseZoom),
      if (_maxZoomLevel >= 3) 3.0,
      if (_maxZoomLevel >= 5) 5.0,
    ];
    return presets
        .where((z) => z >= _minZoomLevel && z <= _maxZoomLevel)
        .toSet()
        .toList()
      ..sort();
  }

  static String _zoomLabel(double z) {
    if (z < 1) return '.${(z * 10).round()}';
    if ((z - z.roundToDouble()).abs() < 0.05) return '${z.round()}';
    return z.toStringAsFixed(1);
  }

  Widget _buildZoomBar() => ValueListenableBuilder<double>(
        valueListenable: _zoomLevel,
        builder: (context, zoom, _) => _buildZoomControls(zoom),
      );

  Widget _buildZoomControls(double zoom) {
    final presets = _zoomPresets;
    // Le pas actif est le plus grand qui ne depasse pas le zoom courant.
    var active = 0;
    for (var i = 0; i < presets.length; i++) {
      if (zoom >= presets[i] - 0.05) active = i;
    }

    return GestureDetector(
      // Glisser sur la barre fait varier le zoom en continu.
      onHorizontalDragUpdate: (d) => _setZoom(
          (_gestureZoomTarget ?? _currentZoomLevel) *
              math.exp(d.delta.dx / 140),
          gesture: true),
      onHorizontalDragEnd: (_) => _finishZoomGesture(),
      onHorizontalDragCancel: _finishZoomGesture,
      child: GlassSurface(
        tone: GlassTone.dock,
        blurBackdrop: false,
        padding: const EdgeInsets.all(4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < presets.length; i++)
              GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  _setZoom(presets[i]);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: const Cubic(0.16, 1, 0.3, 1),
                  width: i == active ? 44 : 36,
                  height: 36,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == active
                        ? Colors.white.withValues(alpha: 0.16)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    i == active
                        ? '${_zoomLabel(zoom)}×'
                        : _zoomLabel(presets[i]),
                    style: AppFonts.redHat(
                      color: i == active ? AppTheme.amber : Colors.white,
                      fontSize: i == active ? 13 : 12,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    return SizedBox(
      height: 96, // barHeight
      child: Row(
        children: [
          Expanded(
            child: Center(
              child: GlassPress(
                onTap: _pickAndAnalyzeImage,
                child: GlassSurface(
                  tone: GlassTone.dock,
                  blurBackdrop: false,
                  width: 52,
                  height: 52,
                  borderRadius: BorderRadius.circular(14),
                  child: const Icon(Icons.photo_library_rounded,
                      color: Colors.white, size: 22),
                ),
              ),
            ),
          ),
          _buildShutter(),
          Expanded(
            child: Center(
              child: AnimatedRotation(
                turns: _flipTurns,
                duration: const Duration(milliseconds: 420),
                curve: const Cubic(0.16, 1, 0.3, 1),
                child: LiquidGlassCircle(
                  icon: Icons.cameraswitch_rounded,
                  size: 52,
                  iconSize: 22,
                  tone: GlassTone.dock,
                  blurBackdrop: false,
                  iconColor:
                      _selfieTargetIndex >= 0 ? Colors.white : Colors.white38,
                  tooltip: 'Basculer avant/arrière',
                  onTap: _selfieTargetIndex >= 0 ? _toggleCamera : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShutter() {
    return Semantics(
      button: true,
      label: 'Prendre la photo',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _shutterDown = true),
        onTapCancel: () => setState(() => _shutterDown = false),
        onTapUp: (_) {
          setState(() => _shutterDown = false);
          _captureAndAnalyze();
        },
        child: Container(
          width: 82,
          height: 82,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
          ),
          alignment: Alignment.center,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            width: _shutterDown ? 58 : 66,
            height: _shutterDown ? 58 : 66,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: _isCapturing ? 0.5 : 1),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUnavailable() {
    final denied =
        _unavailableReason == CameraUnavailableReason.permissionRefusee;
    return ColoredBox(
      color: const Color(0xFF08080A),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                denied
                    ? Icons.no_photography_rounded
                    : Icons.photo_camera_rounded,
                color: Colors.white.withValues(alpha: 0.4),
                size: 40,
              ),
              const SizedBox(height: 16),
              Text(
                _unavailableTitle,
                textAlign: TextAlign.center,
                style: AppFonts.redHat(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _unavailableMessage,
                textAlign: TextAlign.center,
                style: AppFonts.redHat(
                  color: Colors.white.withValues(alpha: 0.58),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),
              ElevatedButton.icon(
                onPressed: _pickAndAnalyzeImage,
                icon: const Icon(Icons.photo_library_rounded, size: 18),
                label: const Text('Importer une photo'),
              ),
              if (_unavailableReason !=
                  CameraUnavailableReason.aucuneCamera) ...[
                const SizedBox(height: 6),
                TextButton(
                  onPressed: _initCamera,
                  child: const Text('Réessayer'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String get _unavailableTitle {
    switch (_unavailableReason) {
      case CameraUnavailableReason.permissionRefusee:
        return 'Accès à l\'appareil photo refusé';
      case CameraUnavailableReason.aucuneCamera:
        return 'Aucun appareil photo';
      default:
        return 'Appareil photo indisponible';
    }
  }

  String get _unavailableMessage {
    switch (_unavailableReason) {
      case CameraUnavailableReason.permissionRefusee:
        return 'Autorisez Cardex dans les réglages du téléphone, ou importez une photo de votre galerie.';
      case CameraUnavailableReason.aucuneCamera:
        return 'Importez une photo de votre galerie pour l\'identifier.';
      default:
        return 'Il est peut-être utilisé par une autre application.';
    }
  }
}

/// Bouton d'icone de la barre du haut (dans la capsule de verre).
class _TopButton extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final String tooltip;
  final bool enabled;

  const _TopButton({
    required this.child,
    required this.onTap,
    required this.tooltip,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: GlassPress(
        onTap: enabled ? onTap : null,
        scale: 0.9,
        child: SizedBox(
          width: 44,
          height: 44,
          child:
              Center(child: Opacity(opacity: enabled ? 1 : 0.4, child: child)),
        ),
      ),
    );
  }
}

/// Carre de mise au point, avec la jauge d'exposition a cote.
class _FocusRing extends StatelessWidget {
  final Offset center;
  final bool visible;
  final bool locked;

  /// Exposition ramenee entre 0 et 1.
  final double exposure;

  const _FocusRing({
    required this.center,
    required this.visible,
    required this.locked,
    required this.exposure,
  });

  static const double size = 76;

  @override
  Widget build(BuildContext context) {
    final color = locked ? AppTheme.amber : Colors.white;
    return Positioned(
      left: center.dx - size / 2,
      top: center.dy - size / 2,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: const Duration(milliseconds: 220),
          child: TweenAnimationBuilder<double>(
            key: ValueKey(center),
            tween: Tween(begin: 1.35, end: 1),
            duration: const Duration(milliseconds: 260),
            curve: const Cubic(0.16, 1, 0.3, 1),
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: SizedBox(
              width: size + 34,
              height: size,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: color, width: 1.5),
                    ),
                  ),
                  // Jauge d'exposition : un soleil qui glisse le long d'un trait.
                  Positioned(
                    left: size + 10,
                    top: 0,
                    bottom: 0,
                    child: SizedBox(
                      width: 20,
                      child: Stack(
                        alignment: Alignment.topCenter,
                        children: [
                          Positioned(
                            top: 0,
                            bottom: 0,
                            child: Container(
                                width: 1, color: color.withValues(alpha: 0.5)),
                          ),
                          Positioned(
                            top: (1 - exposure) * (size - 20),
                            child: Icon(Icons.wb_sunny_rounded,
                                size: 20, color: color),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Grille des tiers, pour aligner la voiture.
class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.32)
      ..strokeWidth = 0.6;
    for (var i = 1; i < 3; i++) {
      final x = size.width * i / 3;
      final y = size.height * i / 3;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) => false;
}
