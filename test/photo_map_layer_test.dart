import 'dart:math' as math;
import 'package:cardex/core/database/car_capture.dart';
import 'package:cardex/features/map/map_layers.dart';
import 'package:cardex/features/map/photo_map_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

CarCapture capture(int id) => CarCapture(id: id)
  ..imagePath = '/missing-map-photo-$id.jpg'
  ..date = DateTime(2026, 1, id)
  ..latitude = 48.8566
  ..longitude = 2.3522;

void main() {
  test('overlap across grid boundaries groups under newest photo', () {
    final photos = [capture(3), capture(2), capture(1)];
    final groups = groupMapPhotos(
        photos,
        (c) => math.Point(
            c.id == 3
                ? 63.0
                : c.id == 2
                    ? 65.0
                    : 250.0,
            100),
        const Size(400, 800));
    expect(groups, hasLength(2));
    expect(groups.first.captures.map((c) => c.id), [3, 2]);
    expect(groups.first.newest.id, 3);
  });

  test('collision lookup retains all 10,000 coincident photo IDs', () {
    final photos = List.generate(10000, (i) => capture(i + 1));
    final watch = Stopwatch()..start();
    final groups = groupMapPhotos(photos,
        (c) => math.Point(c.id == 1 ? 5000 : 100, 100), const Size(400, 800));
    watch.stop();
    expect(groups, hasLength(1));
    expect(groups.single.captures, hasLength(9999));
    // Diagnostic only: device frame times require profiling on the phone.
    debugPrint('Map grouping 10,000 photos: ${watch.elapsedMicroseconds} us');
  });

  test('spread has no eight-photo cap and keeps 250 positions separated', () {
    final offsets = spreadPhotoOffsets(250);
    expect(offsets, hasLength(250));
    for (var i = 0; i < offsets.length; i++) {
      for (var j = i + 1; j < offsets.length; j++) {
        expect((offsets[i] - offsets[j]).distance, greaterThan(79.2));
      }
    }
  });

  testWidgets('all photos present immediately, unlimited spread and pan',
      (tester) async {
    final controller = MapController();
    CarCapture? selected;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: FlutterMap(
      mapController: controller,
      options: const MapOptions(
          initialCenter: LatLng(48.8566, 2.3522), initialZoom: 13, maxZoom: 18),
      children: [
        PhotoMapLayer(
            controller: controller,
            captures: List.generate(10, (i) => capture(i + 1)),
            onSelected: (c) => selected = c)
      ],
    ))));
    await tester.pump();
    expect(find.byType(CaptureMarker), findsNWidgets(10));
    expect(
        tester
            .widget<CaptureMarker>(find.byType(CaptureMarker).last)
            .capture
            .id,
        10);
    expect(find.text('10'), findsNothing);
    await tester.tap(find.byType(CaptureMarker).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.camera.zoom, 15);
    expect(find.byType(CaptureMarker), findsNWidgets(10));
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    final rects = [
      for (final element in find.byType(CaptureMarker).evaluate())
        tester.getRect(find.byWidget(element.widget))
    ];
    for (var i = 0; i < rects.length; i++) {
      for (var j = i + 1; j < rects.length; j++) {
        expect(rects[i].overlaps(rects[j]), isFalse);
      }
    }
    await tester.tap(find.byType(CaptureMarker).first);
    expect(selected?.id, 1);
    await tester.dragFrom(const Offset(50, 500), const Offset(20, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(CaptureMarker), findsNWidgets(10));
    await tester.tap(find.byType(CaptureMarker).last);
    expect(selected?.id, 10);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    expect(tester.takeException(), isNull);
  });
}
