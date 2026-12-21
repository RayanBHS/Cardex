import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/database/car_capture.dart';
import 'map_layers.dart';

class MapPhotoGroup {
  final math.Point<double> screenPoint;
  final List<CarCapture> captures;
  MapPhotoGroup(this.screenPoint, CarCapture capture) : captures = [capture];
  CarCapture get newest => captures.first;
}

/// Input is sorted once, newest first. Neighbouring cells are checked too:
/// photos across a cell boundary must not overlap unnoticed.
List<MapPhotoGroup> groupMapPhotos(List<CarCapture> newestFirst,
    math.Point<double> Function(CarCapture) project, Size viewport) {
  const spacing = 64.0;
  final cells = <(int, int), List<MapPhotoGroup>>{};
  final groups = <MapPhotoGroup>[];
  for (final capture in newestFirst) {
    final point = project(capture);
    if (!point.x.isFinite ||
        !point.y.isFinite ||
        point.x < -spacing ||
        point.y < -spacing ||
        point.x > viewport.width + spacing ||
        point.y > viewport.height + spacing) {
      continue;
    }
    final x = (point.x / spacing).floor();
    final y = (point.y / spacing).floor();
    MapPhotoGroup? match;
    for (var dx = -1; dx <= 1 && match == null; dx++) {
      for (var dy = -1; dy <= 1 && match == null; dy++) {
        for (final group in cells[(x + dx, y + dy)] ?? <MapPhotoGroup>[]) {
          if ((point.x - group.screenPoint.x).abs() < spacing &&
              (point.y - group.screenPoint.y).abs() < spacing) {
            match = group;
            break;
          }
        }
      }
    }
    if (match != null) {
      match.captures.add(capture);
    } else {
      final group = MapPhotoGroup(point, capture);
      groups.add(group);
      cells.putIfAbsent((x, y), () => []).add(group);
    }
  }
  return groups;
}

/// Concentric rings have no page size or capture cap. For large piles, the
/// outer rings remain reachable by panning the map; their points are geographic.
List<Offset> spreadPhotoOffsets(int count) {
  final result = <Offset>[];
  var radius = 100.0;
  while (result.length < count) {
    final capacity = (2 * math.pi * radius / 80).floor();
    final slots = math.min(capacity, count - result.length);
    for (var i = 0; i < slots; i++) {
      final angle = -math.pi / 2 + 2 * math.pi * i / slots;
      result.add(Offset(math.cos(angle) * radius, math.sin(angle) * radius));
    }
    radius += 80;
  }
  return result;
}

/// Marker updates are isolated from the screen and throttled during gestures.
/// FlutterMap still moves the existing markers smoothly on every frame.
class PhotoMapLayer extends StatefulWidget {
  final MapController controller;
  final List<CarCapture> captures;
  final int? selectedId;
  final ValueChanged<CarCapture> onSelected;
  const PhotoMapLayer(
      {super.key,
      required this.controller,
      required this.captures,
      required this.onSelected,
      this.selectedId});
  @override
  State<PhotoMapLayer> createState() => _PhotoMapLayerState();
}

class _PhotoMapLayerState extends State<PhotoMapLayer> {
  StreamSubscription<MapEvent>? _events;
  Timer? _refresh;
  List<CarCapture> _sorted = [];
  List<MapPhotoGroup> _groups = [];
  final _spread = <int, LatLng>{};
  final _overlaps = <int, MapPhotoGroup>{};

  LatLng _position(CarCapture capture) =>
      LatLng(capture.latitude!, capture.longitude!);

  @override
  void initState() {
    super.initState();
    _sort();
    _events = widget.controller.mapEventStream.listen(_onEvent);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _update();
    });
  }

  void _sort() {
    _sorted = widget.captures
        .where((c) =>
            c.latitude != null &&
            c.longitude != null &&
            c.latitude!.isFinite &&
            c.longitude!.isFinite &&
            c.latitude!.abs() <= 90 &&
            c.longitude!.abs() <= 180)
        .toList()
      ..sort((a, b) {
        final date = b.date.compareTo(a.date);
        return date != 0 ? date : b.id.compareTo(a.id);
      });
  }

  @override
  void didUpdateWidget(PhotoMapLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.captures, widget.captures)) {
      _sort();
      _spread.clear();
      _rebuildGroups();
    }
  }

  void _onEvent(MapEvent event) {
    if (event is MapEventTap && _spread.isNotEmpty) {
      setState(_spread.clear);
    }
    _refresh ??= Timer(const Duration(milliseconds: 100), () {
      _refresh = null;
      if (mounted) _update();
    });
  }

  void _rebuildGroups() {
    final camera = widget.controller.camera;
    _groups = groupMapPhotos(
        _sorted,
        (c) => camera.latLngToScreenPoint(_position(c)),
        Size(camera.nonRotatedSize.x, camera.nonRotatedSize.y));
    _overlaps.clear();
    for (final group in _groups) {
      for (final capture in group.captures) {
        _overlaps[capture.id] = group;
      }
    }
  }

  void _update() => setState(_rebuildGroups);

  void _open(MapPhotoGroup group) {
    if (group.captures.length == 1) {
      widget.onSelected(group.newest);
      return;
    }
    final camera = widget.controller.camera;
    widget.controller
        .move(_position(group.newest), math.min(18, camera.zoom + 2));
    final zoomed = widget.controller.camera;
    final center = zoomed.latLngToScreenPoint(_position(group.newest));
    final offsets = spreadPhotoOffsets(group.captures.length);
    setState(() {
      _spread.clear();
      for (var i = 0; i < group.captures.length; i++) {
        _spread[group.captures[i].id] = zoomed.pointToLatLng(
            math.Point(center.x + offsets[i].dx, center.y + offsets[i].dy));
      }
    });
  }

  @override
  void dispose() {
    _refresh?.cancel();
    _events?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MarkerLayer(markers: [
        // Every geolocated photo has a marker. Newer photos are painted last.
        // MarkerLayer culls offscreen widgets without removing any captures.
        for (final capture in _sorted.reversed)
          Marker(
            key: ValueKey(capture.id),
            point: _spread[capture.id] ?? _position(capture),
            width: 56,
            height: 56,
            child: _photo(capture, () {
              final overlap = _overlaps[capture.id];
              if (!_spread.containsKey(capture.id) &&
                  overlap != null &&
                  overlap.captures.length > 1) {
                _open(overlap);
              } else {
                widget.onSelected(capture);
              }
            },
                grouped: !_spread.containsKey(capture.id) &&
                    (_overlaps[capture.id]?.captures.length ?? 0) > 1),
          ),
      ]);

  Widget _photo(CarCapture capture, VoidCallback onTap,
          {bool grouped = false}) =>
      RepaintBoundary(
          child: Semantics(
        button: true,
        label: grouped
            ? 'Déployer les photos à cet endroit'
            : '${capture.carModel?.brand ?? ''} ${capture.carModel?.model ?? 'Photo'}',
        child: GestureDetector(
            onTap: onTap,
            child: CaptureMarker(
                capture: capture, selected: capture.id == widget.selectedId)),
      ));
}
