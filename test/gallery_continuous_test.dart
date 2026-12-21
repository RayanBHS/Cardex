import 'package:cardex/core/database/car_capture.dart';
import 'package:cardex/core/repositories/collection_repository.dart';
import 'package:cardex/features/gallery/gallery_timeline.dart';
import 'package:cardex/features/gallery/gallery_viewmodel.dart';
import 'package:cardex/features/widgets/car_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'test_database.dart';

class _Repository extends CollectionRepository {
  final List<CarCapture> photos;
  int? requestedLimit;
  _Repository(super.db, this.photos);
  @override
  Future<List<CarCapture>> searchCaptures(String query,
      {int? limit, int offset = 0}) async {
    requestedLimit = limit;
    return photos;
  }
}

List<CarCapture> photos(int count, {bool separateDays = false}) =>
    List.generate(
        count,
        (i) => CarCapture(id: i + 1)
          ..imagePath = '/missing-continuous-$i.jpg'
          ..date =
              DateTime(2026).subtract(Duration(days: separateDays ? i : 0)));

void main() {
  test('the gallery requests the entire collection, without a photo limit',
      () async {
    final db = openTestDatabase();
    addTearDown(db.close);
    final repository = _Repository(db, photos(10000));
    final model = GalleryViewModel(repository);
    addTearDown(model.dispose);
    await model.reload();
    expect(repository.requestedLimit, isNull);
    expect(model.state.requireValue, hasLength(10000));
    expect(model.state.requireValue.last.id, 10000);
  });

  for (final separateDays in [false, true]) {
    testWidgets(
        '10,000 photos, lazy cells and reachable last photo; days=$separateDays',
        (tester) async {
      final controller = ScrollController();
      final captures = photos(10000, separateDays: separateDays);
      CarCapture? opened;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: CustomScrollView(
        controller: controller,
        slivers: [
          GalleryTimeline(
              captures: captures,
              dateLabel: (date) => '${date.day}/${date.month}/${date.year}',
              onOpen: (capture) => opened = capture)
        ],
      ))));
      await tester.pump();
      expect(find.byType(CarImage).evaluate().length, lessThan(45));
      expect(find.text('Afficher la suite'), findsNothing);
      // Every row has a known extent, including date headings.
      for (var attempt = 0; attempt < 8; attempt++) {
        controller.jumpTo(controller.position.maxScrollExtent);
        await tester.pump();
        if (find
            .byKey(const ValueKey('gallery-photo-10000'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      expect(find.byKey(const ValueKey('gallery-photo-10000')), findsOneWidget);
      expect(find.byType(CarImage).evaluate().length, lessThan(45));
      await tester
          .ensureVisible(find.byKey(const ValueKey('gallery-photo-10000')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('gallery-photo-10000')));
      expect(opened?.id, 10000);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      expect(tester.takeException(), isNull);
    });
  }
}
