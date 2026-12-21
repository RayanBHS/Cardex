import 'dart:convert';
import 'dart:io';
import 'package:cardex/core/services/thumbnail_service.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:archive/archive.dart';
import 'package:cardex/core/database/app_database.dart';
import 'package:cardex/core/repositories/collection_repository.dart';
import 'package:cardex/core/services/backup_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// Redirige path_provider vers un dossier temporaire du test.
class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  final String root;
  _FakePathProvider(this.root);

  @override
  Future<String?> getTemporaryPath() async => root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root;

  @override
  Future<String?> getApplicationSupportPath() async => root;
}

void main() {
  late Directory dir;
  late AppDatabase db;
  late CollectionRepository repo;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cardex_backup');
    PathProviderPlatform.instance = _FakePathProvider(dir.path);
    db = openTestDatabase();
    repo = CollectionRepository(db);
  });

  tearDown(() async {
    await db.close();
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  /// Cree une vraie photo sur disque et la capture associee.
  Future<File> addCaptureWithPhoto(
      String brand, String model, String content) async {
    final photo = File(p.join(dir.path, '$model.jpg'));
    await photo.writeAsString(content);
    await repo.addCapture(
      brand: brand,
      model: model,
      imagePath: photo.path,
      confidence: 0.9,
      recognitionProvider: 'mock',
      manuallyVerified: false,
      latitude: 48.85,
      longitude: 2.35,
      locationName: 'Paris, France',
    );
    return photo;
  }

  group('buildManifest', () {
    test('inclut les champs necessaires au rattachement', () async {
      await addCaptureWithPhoto('Porsche', '911', 'photo-a');

      final manifest = BackupService.buildManifest(
        models: await repo.getAllModels(),
        captures: await repo.getAllCaptures(),
      );

      final capture =
          (manifest['captures'] as List).first as Map<String, dynamic>;
      expect(capture['modelUniqueKey'], isNotEmpty);
      expect(capture.containsKey('recognitionProvider'), isTrue);
      expect(capture.containsKey('manuallyVerified'), isTrue);
      expect(manifest['formatVersion'], BackupService.formatVersion);
    });
  });

  group('exportArchive', () {
    test('embarque les photos a cote du manifeste (regression C3)', () async {
      await addCaptureWithPhoto('Porsche', '911', 'photo-a');
      await addCaptureWithPhoto('Ferrari', 'F40', 'photo-b');

      final zip = await BackupService.exportArchive(repo);
      final archive = ZipDecoder().decodeBytes(await zip.readAsBytes());

      expect(archive.findFile(BackupService.manifestName), isNotNull);
      final photos = archive.files
          .where((f) => f.name.startsWith('${BackupService.photosFolder}/'))
          .toList();
      expect(photos, hasLength(2),
          reason: 'les deux photos doivent etre dans l archive');
      expect(
        photos.map((f) => utf8.decode(f.content)).toSet(),
        {'photo-a', 'photo-b'},
      );
    });

    test('ignore les captures dont le fichier est absent', () async {
      await repo.addCapture(
        brand: 'Porsche',
        model: 'Fantome',
        imagePath: p.join(dir.path, 'inexistant.jpg'),
        confidence: 0.5,
        recognitionProvider: 'mock',
        manuallyVerified: false,
      );

      final zip = await BackupService.exportArchive(repo);
      final archive = ZipDecoder().decodeBytes(await zip.readAsBytes());

      expect(
        archive.files.where((f) => f.name.startsWith('photos/')),
        isEmpty,
      );
      // Le manifeste reste complet malgre la photo manquante.
      final manifest = jsonDecode(
        utf8.decode(archive.findFile(BackupService.manifestName)!.content),
      ) as Map<String, dynamic>;
      expect(manifest['captures'], hasLength(1));
    });
  });

  test('reset supprime les photos privées', () async {
    final photo = await addCaptureWithPhoto('Porsche', '911', 'photo');
    await repo.clearAll();
    expect(await photo.exists(), isFalse);
    expect(await repo.getAllCaptures(), isEmpty);
  });

  test('référence de modèle invalide conserve la collection', () async {
    await addCaptureWithPhoto('Porsche', '911', 'photo');
    final manifest = BackupService.buildManifest(
        models: await repo.getAllModels(),
        captures: await repo.getAllCaptures());
    ((manifest['captures'] as List<dynamic>).first
        as Map<String, dynamic>)['modelUniqueKey'] = 'absent';
    await expectLater(BackupService.importFromManifest(manifest, repo),
        throwsA(isA<FormatException>()));
    expect(await repo.getAllCaptures(), hasLength(1));
  });

  test('archive conserve favoris, tags et album', () async {
    await addCaptureWithPhoto('Porsche', '911', 'photo');
    final c = (await repo.getAllCaptures()).single;
    c.favorite = true;
    c.tags = ['salon'];
    c.album = 'Paris';
    await repo.saveOrganization(c);
    final archive = await BackupService.exportArchive(repo);
    await BackupService.importFrom(archive, repo);
    final restored = (await repo.getAllCaptures()).single;
    expect(restored.favorite, isTrue);
    expect(restored.tags, ['salon']);
    expect(restored.album, 'Paris');
  });

  test('archive conserve les objectifs et signale la progression', () async {
    SharedPreferences.setMockInitialValues({});
    await addCaptureWithPhoto('Porsche', '911', 'photo');
    final progress = <double>[];
    final archive = await BackupService.exportArchive(repo,
        goals: ['Ferrari F40'], onProgress: progress.add);
    await BackupService.importFrom(archive, repo);
    expect(
        (await SharedPreferences.getInstance())
            .getStringList('collection_goals'),
        ['Ferrari F40']);
    expect(progress.last, 1);
  });

  test('annuler un export conserve la collection', () async {
    await addCaptureWithPhoto('Porsche', '911', 'photo');
    await expectLater(
        BackupService.exportArchive(repo, isCancelled: () => true),
        throwsFormatException);
    expect(await repo.getAllCaptures(), hasLength(1));
  });

  test('miniature persistante, bornée et supprimable sans toucher à l’original',
      () async {
    final original = File(p.join(dir.path, 'large.png'));
    final bytes = img.encodePng(img.Image(width: 1200, height: 800));
    await original.writeAsBytes(bytes);
    final thumbnail = await ThumbnailService.forImage(original.path);
    expect(thumbnail.path, isNot(original.path));
    expect(img.decodeJpg(await thumbnail.readAsBytes())!.width, 768);
    expect(
        (await ThumbnailService.forImage(original.path)).path, thumbnail.path);
    await ThumbnailService.deleteForImage(original.path);
    expect(await thumbnail.exists(), isFalse);
    expect(await original.readAsBytes(), bytes);
  });

  group('importFrom', () {
    test('restaure la collection et des photos lisibles', () async {
      await addCaptureWithPhoto('Porsche', '911', 'photo-a');
      await addCaptureWithPhoto('Ferrari', 'F40', 'photo-b');
      final zip = await BackupService.exportArchive(repo);

      // Collection effacee, comme sur un nouvel appareil.
      await repo.clearAll();
      expect(await repo.getAllCaptures(), isEmpty);

      final restored = await BackupService.importFrom(zip, repo);
      expect(restored, 2);

      final captures = await repo.getAllCaptures();
      expect(captures, hasLength(2));
      expect(
        captures.map((c) => c.carModel!.model).toSet(),
        {'911', 'F40'},
      );

      // Le coeur du correctif : les photos existent la ou pointe imagePath.
      for (final capture in captures) {
        final file = File(capture.imagePath);
        expect(await file.exists(), isTrue,
            reason: 'la photo restauree doit exister sur disque');
        expect(await file.readAsString(), anyOf('photo-a', 'photo-b'));
      }
    });

    test('accepte encore un manifeste JSON brut (ancien format)', () async {
      await addCaptureWithPhoto('Porsche', '911', 'photo-a');
      final legacy = jsonEncode(BackupService.buildManifest(
        models: await repo.getAllModels(),
        captures: await repo.getAllCaptures(),
      ));
      final legacyFile = File(p.join(dir.path, 'legacy.json'));
      await legacyFile.writeAsString(legacy);

      await repo.clearAll();
      final restored = await BackupService.importFrom(legacyFile, repo);

      expect(restored, 1);
      expect((await repo.getAllCaptures()).first.carModel!.model, '911');
    });

    test('un fichier illisible laisse la collection intacte (regression C2)',
        () async {
      await addCaptureWithPhoto('Porsche', '911', 'photo-a');
      final corrupt = File(p.join(dir.path, 'corrompu.json'));
      await corrupt.writeAsString(
          '{"models": [], "captures": [{"date": "pas-une-date"}]}');

      await expectLater(
        BackupService.importFrom(corrupt, repo),
        throwsA(anything),
      );

      expect(await repo.getAllCaptures(), hasLength(1),
          reason: 'la collection ne doit pas avoir bouge');
    });

    test('une archive sans manifeste est rejetee', () async {
      await addCaptureWithPhoto('Porsche', '911', 'photo-a');

      final archive = Archive()
        ..addFile(ArchiveFile.string('autre.txt', 'rien a voir'));
      final bogus = File(p.join(dir.path, 'bogus.zip'));
      await bogus.writeAsBytes(ZipEncoder().encode(archive));

      await expectLater(
        BackupService.importFrom(bogus, repo),
        throwsA(isA<FormatException>()),
      );
      expect(await repo.getAllCaptures(), hasLength(1));
    });
  });
}
