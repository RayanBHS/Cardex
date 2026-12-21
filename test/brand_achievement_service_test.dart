import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:cardex/core/database/app_database.dart';
import 'package:cardex/core/repositories/collection_repository.dart';
import 'package:cardex/core/services/brand_achievement_service.dart';
import 'package:cardex/core/services/car_specs_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory dir;
  late AppDatabase db;
  late CollectionRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('cardex_ach');
    db = openTestDatabase();
    repo = CollectionRepository(db);
  });

  tearDown(() async {
    await db.close();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  Future<void> add(String brand, String model, {DateTime? date}) async {
    await repo.addCapture(
      brand: brand,
      model: model,
      imagePath: '/p.jpg',
      confidence: 0.9,
      recognitionProvider: 'mock',
      manuallyVerified: false,
    );
    if (date != null) {
      final capture = (await repo.getAllCaptures())
          .firstWhere((c) => c.carModel!.model == model);
      await (db.update(db.carCaptureRows)..where((c) => c.id.equals(capture.id)))
          .write(CarCaptureRowsCompanion(date: Value(date)));
    }
  }

  group('getForBrand', () {
    test('debloque le succes dont le targetModel est contenu dans le modele', () async {
      await add('Porsche', '911 GT3 RS');

      final results = await BrandAchievementService.getForBrand(
        'Porsche',
        await repo.getAllCaptures(),
      );

      final f911 = results.firstWhere((r) => r.definition.id == 'porsche_911');
      expect(f911.isUnlocked, isTrue);
      expect(f911.unlockedByCapture, isNotNull);

      final taycan = results.firstWhere((r) => r.definition.id == 'porsche_taycan');
      expect(taycan.isUnlocked, isFalse);
    });

    test('debloque via modelKeywords', () async {
      await add('Ferrari', 'Testarossa');

      final results = await BrandAchievementService.getForBrand(
        'Ferrari',
        await repo.getAllCaptures(),
      );

      expect(
        results.firstWhere((r) => r.definition.id == 'ferrari_cinema').isUnlocked,
        isTrue,
      );
      expect(
        results.firstWhere((r) => r.definition.id == 'ferrari_f40').isUnlocked,
        isFalse,
      );
    });

    test('les captures d une autre marque ne debloquent rien', () async {
      await add('Porsche', '911 Turbo');

      final results = await BrandAchievementService.getForBrand(
        'Ferrari',
        await repo.getAllCaptures(),
      );

      expect(results.every((r) => !r.isUnlocked), isTrue);
    });

    test('retient la capture la plus ancienne comme declencheur', () async {
      await add('Porsche', '911 Carrera', date: DateTime(2024, 5, 1));
      await add('Porsche', '911 GT3', date: DateTime(2023, 1, 1));

      final results = await BrandAchievementService.getForBrand(
        'Porsche',
        await repo.getAllCaptures(),
      );
      final f911 = results.firstWhere((r) => r.definition.id == 'porsche_911');

      expect(f911.unlockedDate, DateTime(2023, 1, 1));
    });

    test('renvoie une liste vide pour une marque sans succes defini', () async {
      await add('Dacia', 'Sandero');
      final results = await BrandAchievementService.getForBrand(
        'Dacia',
        await repo.getAllCaptures(),
      );
      expect(results, isEmpty);
    });
  });

  group('plage d annees', () {
    test('utilise l annee presente dans le nom du modele', () async {
      await add('BMW', 'M3 E36 1995');

      final results = await BrandAchievementService.getForBrand(
        'BMW',
        await repo.getAllCaptures(),
      );

      expect(
        results.firstWhere((r) => r.definition.id == 'bmw_vintage_90s').isUnlocked,
        isTrue,
      );
    });

    test('reste verrouille hors de la plage', () async {
      await add('BMW', 'M3 G80 2023');

      final results = await BrandAchievementService.getForBrand(
        'BMW',
        await repo.getAllCaptures(),
      );

      expect(
        results.firstWhere((r) => r.definition.id == 'bmw_vintage_90s').isUnlocked,
        isFalse,
      );
    });

    test('retombe sur la fiche technique en cache quand le nom ne dit rien', () async {
      SharedPreferences.setMockInitialValues({
        CarSpecsService.cacheKeyFor('BMW', 'Serie 3'):
            '{"variants":[{"name":"320i","release_year":"1994","description":""}]}',
      });
      await add('BMW', 'Serie 3');

      final results = await BrandAchievementService.getForBrand(
        'BMW',
        await repo.getAllCaptures(),
      );

      expect(
        results.firstWhere((r) => r.definition.id == 'bmw_vintage_90s').isUnlocked,
        isTrue,
        reason: 'l annee doit etre lue depuis le cache des fiches techniques',
      );
    });

    test('reste verrouille quand aucune annee n est trouvable', () async {
      await add('BMW', 'Serie 3');

      final results = await BrandAchievementService.getForBrand(
        'BMW',
        await repo.getAllCaptures(),
      );

      expect(
        results.firstWhere((r) => r.definition.id == 'bmw_vintage_90s').isUnlocked,
        isFalse,
      );
    });
  });

  group('countAllUnlocked', () {
    test('vaut zero sur une collection vide', () async {
      expect(await BrandAchievementService.countAllUnlocked([]), 0);
    });

    test('additionne les succes de plusieurs marques', () async {
      await add('Porsche', '911 GT3');
      await add('Ferrari', 'F40');

      final total = await BrandAchievementService.countAllUnlocked(
        await repo.getAllCaptures(),
      );

      final porsche = await BrandAchievementService.getForBrand(
        'Porsche',
        await repo.getAllCaptures(),
      );
      final ferrari = await BrandAchievementService.getForBrand(
        'Ferrari',
        await repo.getAllCaptures(),
      );
      final expected = porsche.where((r) => r.isUnlocked).length +
          ferrari.where((r) => r.isUnlocked).length;

      expect(total, expected);
      expect(total, greaterThan(0));
    });
  });

  group('getForCapture', () {
    test('renvoie les succes detenus grace a cette capture', () async {
      await add('Ferrari', 'F40');
      final captures = await repo.getAllCaptures();

      final defs = await BrandAchievementService.getForCapture(
        captures.first,
        captures,
      );

      expect(defs.map((d) => d.id), contains('ferrari_f40'));
    });

    test('renvoie vide pour un modele qui ne declenche rien', () async {
      await add('Porsche', 'Macan');
      final captures = await repo.getAllCaptures();

      final defs = await BrandAchievementService.getForCapture(
        captures.first,
        captures,
      );

      expect(defs, isEmpty);
    });
  });
}
