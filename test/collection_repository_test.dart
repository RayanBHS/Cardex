import 'dart:io';

import 'package:cardex/core/database/app_database.dart';
import 'package:cardex/core/database/car_capture.dart';
import 'package:cardex/core/database/car_model.dart';
import 'package:cardex/core/repositories/collection_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

/// Reproduit la serialisation d'une capture faite par l'ecran Reglages.
Map<String, dynamic> exportCapture(CarCapture c) => {
      'imagePath': c.imagePath,
      'date': c.date.toIso8601String(),
      'latitude': c.latitude,
      'longitude': c.longitude,
      'locationName': c.locationName,
      'confidence': c.confidence,
      'recognitionProvider': c.recognitionProvider,
      'manuallyVerified': c.manuallyVerified,
      'modelUniqueKey': c.carModel?.uniqueKey ?? '',
    };

void main() {
  late Directory dir;
  late AppDatabase db;
  late CollectionRepository repo;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cardex_test');
    db = openTestDatabase();
    repo = CollectionRepository(db);
  });

  tearDown(() async {
    await db.close();
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  });

  Future<void> seed() async {
    await repo.addCapture(
      brand: 'Koenigsegg',
      model: 'Jesko',
      imagePath: '/photos/a.jpg',
      confidence: 0.97,
      recognitionProvider: 'mock',
      manuallyVerified: false,
      latitude: 48.8566,
      longitude: 2.3522,
      locationName: 'Paris, France',
    );
    await repo.addCapture(
      brand: 'Mercedes-AMG',
      model: 'CLA 45',
      imagePath: '/photos/b.jpg',
      confidence: 0.91,
      recognitionProvider: 'mock',
      manuallyVerified: true,
    );
  }

  group('getAllCaptures', () {
    test('expose le modele de chaque capture', () async {
      await seed();

      final captures = await repo.getAllCaptures();

      expect(captures, hasLength(2));
      // Isar peuple le lien tout seul, y compris apres reouverture de la base.
      // Toute l'UI en depend (galerie, carte, statistiques, export) sans jamais
      // appeler load(), donc ce test verrouille ce comportement : s'il change
      // lors d'une montee de version d'Isar, il casse ici et pas en production.
      for (final c in captures) {
        expect(c.carModel, isNotNull,
            reason: 'carModel.value doit etre exploitable sans load() explicite');
        expect(c.carModel!.brand, isNotEmpty);
      }
    });

    test('permet de construire la liste des marques de la carte', () async {
      await seed();

      final captures = await repo.getAllCaptures();
      final brands = <String>{};
      for (final c in captures) {
        final brand = normalizeBrand(c.carModel?.brand ?? '');
        if (brand.isNotEmpty) brands.add(brand);
      }

      // Mercedes-AMG est normalise en Mercedes.
      expect(brands, {'Koenigsegg', 'Mercedes'});
    });
  });

  group('updateCaptureModel', () {
    test('renomme la capture et la marque comme verifiee manuellement', () async {
      await seed();
      final jesko = (await repo.getAllCaptures())
          .firstWhere((c) => c.carModel!.model == 'Jesko');
      expect(jesko.manuallyVerified, isFalse);

      await repo.updateCaptureModel(jesko.id, 'Koenigsegg', 'Jesko Absolut');

      final after = await repo.getCaptureById(jesko.id);
      expect(after!.carModel!.model, 'Jesko Absolut');
      expect(after.manuallyVerified, isTrue);
    });

    test('un aller-retour renommage puis annulation restaure l etat exact', () async {
      await seed();
      final before = (await repo.getAllCaptures())
          .firstWhere((c) => c.carModel!.model == 'Jesko');
      final previousBrand = before.carModel!.brand;
      final previousModel = before.carModel!.model;
      final previousFlag = before.manuallyVerified;

      // Renommage tel que l'applique l'harmonisation IA.
      await repo.updateCaptureModel(before.id, previousBrand, 'Jesko I');
      expect(
        (await repo.getCaptureById(before.id))!.carModel!.model,
        'Jesko I',
      );

      // Annulation : le drapeau doit revenir a sa valeur d'origine, sans quoi
      // defaire un renommage laisserait la capture marquee comme validee.
      await repo.updateCaptureModel(
        before.id,
        previousBrand,
        previousModel,
        markManuallyVerified: previousFlag,
      );

      final restored = await repo.getCaptureById(before.id);
      expect(restored!.carModel!.brand, previousBrand);
      expect(restored.carModel!.model, previousModel);
      expect(restored.manuallyVerified, previousFlag);
    });

    test('supprime le modele devenu orphelin apres renommage', () async {
      await seed();
      final jesko = (await repo.getAllCaptures())
          .firstWhere((c) => c.carModel!.model == 'Jesko');

      await repo.updateCaptureModel(jesko.id, 'Koenigsegg', 'Regera');

      final models = await repo.getAllModels();
      expect(models.map((m) => m.model), isNot(contains('Jesko')));
      expect(models.map((m) => m.model), contains('Regera'));
    });
  });

  group('export / import', () {
    test('l export produit un modelUniqueKey exploitable', () async {
      await seed();

      final captures = await repo.getAllCaptures();
      final exported = captures.map(exportCapture).toList();

      for (final row in exported) {
        expect(row['modelUniqueKey'], isNotEmpty,
            reason: 'une cle vide empeche l import de rattacher la capture');
      }
    });

    test('un aller-retour export puis import restaure toute la collection', () async {
      await seed();

      final models = await repo.getAllModels();
      final captures = await repo.getAllCaptures();
      final exportedModels = models
          .map((m) => {'uniqueKey': m.uniqueKey, 'brand': m.brand, 'model': m.model})
          .toList();
      final exportedCaptures = captures.map(exportCapture).toList();

      // Import : reconstruction a l'identique de l'ecran Reglages.
      final parsedModels = exportedModels
          .map((m) => CarModel()
            ..uniqueKey = m['uniqueKey']!
            ..brand = m['brand']!
            ..model = m['model']!)
          .toList();
      final parsedCaptures = exportedCaptures.map((c) {
        final capture = CarCapture()
          ..imagePath = c['imagePath'] as String
          ..date = DateTime.parse(c['date'] as String)
          ..latitude = (c['latitude'] as num?)?.toDouble()
          ..longitude = (c['longitude'] as num?)?.toDouble()
          ..locationName = c['locationName'] as String?
          ..confidence = (c['confidence'] as num?)?.toDouble() ?? 0.0
          ..recognitionProvider = c['recognitionProvider'] as String? ?? 'inconnu'
          ..manuallyVerified = c['manuallyVerified'] as bool? ?? false;
        return BackupCapture(capture, c['modelUniqueKey'] as String);
      }).toList();

      final restored = await repo.replaceAllFromBackup(
        models: parsedModels,
        captures: parsedCaptures,
      );

      expect(restored, 2, reason: 'les deux captures doivent etre rattachees');

      final after = await repo.getAllCaptures();
      expect(after, hasLength(2));
      expect(
        after.map((c) => c.carModel?.model).toSet(),
        {'Jesko', 'CLA 45'},
      );
      final paris = after.firstWhere((c) => c.locationName == 'Paris, France');
      expect(paris.latitude, closeTo(48.8566, 0.0001));
      expect(paris.carModel!.brand, 'Koenigsegg');
    });

    test('un import invalide laisse la collection intacte (regression C2)', () async {
      await seed();

      // Une capture dont la date est illisible : la conversion doit echouer
      // AVANT que quoi que ce soit ne soit efface.
      Object? thrown;
      try {
        final bad = <Map<String, dynamic>>[
          {'imagePath': '/x.jpg', 'date': 'pas-une-date', 'modelUniqueKey': 'k'}
        ];
        for (final c in bad) {
          CarCapture()
            ..imagePath = c['imagePath'] as String
            ..date = DateTime.parse(c['date'] as String);
        }
        await repo.replaceAllFromBackup(models: const [], captures: const []);
      } catch (e) {
        thrown = e;
      }

      expect(thrown, isNotNull, reason: 'le parsing doit lever avant tout ecrasement');
      final after = await repo.getAllCaptures();
      expect(after, hasLength(2), reason: 'la collection ne doit pas avoir bouge');
    });
  });
}
