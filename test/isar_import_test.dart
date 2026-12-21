import 'dart:io';

import 'package:cardex/core/database/app_database.dart';
import 'package:cardex/core/database/isar_import.dart';
import 'package:cardex/core/database/legacy_isar/car_capture.dart';
import 'package:cardex/core/database/legacy_isar/car_model.dart';
import 'package:cardex/core/repositories/collection_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_database.dart';

/// Reprise des données de l'ancienne base Isar.
///
/// Ces tests écrivent une vraie base Isar, exactement comme la version
/// précédente de l'application le faisait, puis vérifient que le passage à
/// Drift ne perd rien.
void main() {
  late Directory dir;
  late AppDatabase db;
  late SharedPreferences prefs;

  setUpAll(() async {
    await Isar.initializeIsarCore(download: true);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    dir = await Directory.systemTemp.createTemp('cardex_import');
    db = openTestDatabase();
  });

  tearDown(() async {
    await db.close();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  /// Écrit une base Isar au format de l'ancienne version.
  Future<void> seedLegacyDatabase() async {
    final isar = await Isar.open(
      [CarModelSchema, CarCaptureSchema],
      directory: dir.path,
    );

    await isar.writeTxn(() async {
      final koenigsegg = CarModel()
        ..uniqueKey = 'koenigsegg_jesko'
        ..brand = 'Koenigsegg'
        ..model = 'Jesko';
      final mercedes = CarModel()
        ..uniqueKey = 'mercedes_cla_45'
        ..brand = 'Mercedes'
        ..model = 'CLA 45';
      await isar.carModels.putAll([koenigsegg, mercedes]);

      final first = CarCapture()
        ..imagePath = '/photos/a.jpg'
        ..date = DateTime(2026, 1, 1, 12)
        ..latitude = 48.8566
        ..longitude = 2.3522
        ..locationName = 'Paris, France'
        ..confidence = 0.97
        ..recognitionProvider = 'gemini'
        ..manuallyVerified = true;
      first.carModel.value = koenigsegg;

      final second = CarCapture()
        ..imagePath = '/photos/b.jpg'
        ..date = DateTime(2026, 1, 2, 9)
        ..confidence = 0.91
        ..recognitionProvider = 'openai'
        ..manuallyVerified = false;
      second.carModel.value = mercedes;

      await isar.carCaptures.putAll([first, second]);
      await first.carModel.save();
      await second.carModel.save();
    });

    await isar.close();
  }

  test('reprend integralement une base Isar existante', () async {
    await seedLegacyDatabase();

    final imported = await IsarImport.runIfNeeded(
      database: db,
      prefs: prefs,
      directory: dir.path,
    );

    expect(imported, 2, reason: 'les deux captures doivent etre reprises');

    final repo = CollectionRepository(db);
    final captures = await repo.getAllCaptures();
    expect(captures, hasLength(2));

    final paris = captures.firstWhere((c) => c.locationName == 'Paris, France');
    expect(paris.carModel!.brand, 'Koenigsegg');
    expect(paris.carModel!.model, 'Jesko');
    expect(paris.imagePath, '/photos/a.jpg');
    expect(paris.date, DateTime(2026, 1, 1, 12));
    expect(paris.latitude, closeTo(48.8566, 0.0001));
    expect(paris.longitude, closeTo(2.3522, 0.0001));
    expect(paris.confidence, closeTo(0.97, 0.0001));
    expect(paris.recognitionProvider, 'gemini');
    expect(paris.manuallyVerified, isTrue);

    final autre = captures.firstWhere((c) => c.locationName == null);
    expect(autre.carModel!.model, 'CLA 45');
    expect(autre.manuallyVerified, isFalse);
    expect(autre.latitude, isNull);
  });

  test('ne reprend pas deux fois', () async {
    await seedLegacyDatabase();

    expect(
      await IsarImport.runIfNeeded(
          database: db, prefs: prefs, directory: dir.path),
      2,
    );
    expect(
      await IsarImport.runIfNeeded(
          database: db, prefs: prefs, directory: dir.path),
      -1,
      reason: 'une seconde reprise ecraserait des donnees deja migrees',
    );

    expect(await CollectionRepository(db).getAllCaptures(), hasLength(2));
  });

  test('une reprise retentée préserve les captures récentes', () async {
    await seedLegacyDatabase();
    final repo = CollectionRepository(db);
    await repo.addCapture(
        brand: 'Porsche',
        model: '911',
        imagePath: '/photos/new.jpg',
        confidence: 1,
        recognitionProvider: 'mock',
        manuallyVerified: true);
    expect(
        await IsarImport.runIfNeeded(
            database: db, prefs: prefs, directory: dir.path),
        -1);
    expect((await repo.getAllCaptures()).single.carModel!.brand, 'Porsche');
  });

  test('ne fait rien sur une installation neuve', () async {
    final imported = await IsarImport.runIfNeeded(
      database: db,
      prefs: prefs,
      directory: dir.path,
    );

    expect(imported, -1);
    expect(await CollectionRepository(db).getAllCaptures(), isEmpty);
  });

  test('conserve l ancienne base apres reprise', () async {
    await seedLegacyDatabase();
    await IsarImport.runIfNeeded(
        database: db, prefs: prefs, directory: dir.path);

    // Filet de securite : en cas de doute, l'ancienne base reste lisible.
    expect(await File('${dir.path}/default.isar').exists(), isTrue);
  });

  test('un fichier qui n est pas une base ne bloque pas le demarrage',
      () async {
    // Isar n'echoue pas sur ce fichier : il n'y trouve simplement rien. Ce qui
    // compte est que le demarrage ne soit ni bloque ni corrompu.
    await File('${dir.path}/default.isar')
        .writeAsString('ceci n est pas une base');

    final imported = await IsarImport.runIfNeeded(
      database: db,
      prefs: prefs,
      directory: dir.path,
    );

    expect(imported, lessThanOrEqualTo(0),
        reason: 'aucune capture a reprendre');
    expect(await CollectionRepository(db).getAllCaptures(), isEmpty);
  });
}
