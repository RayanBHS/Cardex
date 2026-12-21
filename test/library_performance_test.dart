import 'dart:convert';
import 'dart:io';
import 'package:cardex/core/database/app_database.dart';
import 'package:cardex/core/repositories/collection_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'test_database.dart';

void main() {
  test('pagination avec 100, 1000 et 10000 captures', () async {
    final results = <Map<String, int>>[];
    for (final count in [100, 1000, 10000]) {
      final db = openTestDatabase();
      try {
        final id = await db.into(db.carModelRows).insert(
            CarModelRowsCompanion.insert(
                uniqueKey: 'porsche_911', brand: 'Porsche', model: '911'));
        await db.batch((b) => b.insertAll(
            db.carCaptureRows,
            List.generate(
                count,
                (i) => CarCaptureRowsCompanion.insert(
                    carModelId: id,
                    imagePath: '/photos/$i.jpg',
                    date: DateTime(2026).add(Duration(seconds: i)),
                    confidence: .9,
                    recognitionProvider: 'mock',
                    manuallyVerified: true))));
        final repo = CollectionRepository(db);
        final clock = Stopwatch()..start();
        final page = await repo.searchCaptures('', limit: 60);
        clock.stop();
        expect(page, hasLength(60));
        final searchClock = Stopwatch()..start();
        expect(await repo.searchCaptures('Porsche', limit: 60), hasLength(60));
        searchClock.stop();
        results.add({
          'captures': count,
          'pageMicroseconds': clock.elapsedMicroseconds,
          'searchMicroseconds': searchClock.elapsedMicroseconds
        });
      } finally {
        await db.close();
      }
    }
    await Directory('build/qa').create(recursive: true);
    await File('build/qa/database_benchmark.json')
        .writeAsString(const JsonEncoder.withIndent('  ').convert(results));
  });
}
