import 'dart:io';

import 'package:cardex/core/services/temp_file_cleaner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cardex_clean');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  Future<File> write(String name, {Duration? age}) async {
    final file = File(p.join(dir.path, name));
    await file.writeAsString('x');
    if (age != null) {
      await file.setLastModified(DateTime.now().subtract(age));
    }
    return file;
  }

  group('sweep', () {
    test('supprime nos intermediaires devenus vieux', () async {
      await write('ai_opt_1.jpg', age: const Duration(hours: 3));
      await write('baked_2.png', age: const Duration(hours: 3));
      await write('cardex_backup_3.zip', age: const Duration(hours: 3));
      await write('CARDEX_Porsche_911_Collector.png', age: const Duration(hours: 3));

      final removed = await TempFileCleaner.sweep(directory: dir);

      expect(removed, 4);
      expect(dir.listSync(), isEmpty);
    });

    test('epargne les fichiers que l application n a pas ecrits', () async {
      // Une photo importee depuis la galerie peut vivre dans le meme dossier ;
      // sur desktop le selecteur renvoie meme le fichier reel de l utilisateur.
      await write('IMG_20260908_vacances.jpg', age: const Duration(days: 30));
      await write('important.pdf', age: const Duration(days: 30));
      await write('ai_opt_1.jpg', age: const Duration(hours: 3));

      final removed = await TempFileCleaner.sweep(directory: dir);

      expect(removed, 1);
      final restants = dir.listSync().map((e) => p.basename(e.path)).toSet();
      expect(restants, {'IMG_20260908_vacances.jpg', 'important.pdf'});
    });

    test('epargne les fichiers recents, potentiellement en cours d usage', () async {
      // Un partage en cours ou une analyse en vol tient encore son fichier.
      await write('ai_opt_recent.jpg');
      await write('cardex_backup_en_cours.zip');

      final removed = await TempFileCleaner.sweep(directory: dir);

      expect(removed, 0);
      expect(dir.listSync(), hasLength(2));
    });

    test('respecte le seuil d age fourni', () async {
      await write('ai_opt_1.jpg', age: const Duration(minutes: 10));

      expect(
        await TempFileCleaner.sweep(directory: dir, olderThan: const Duration(hours: 1)),
        0,
      );
      expect(
        await TempFileCleaner.sweep(directory: dir, olderThan: const Duration(minutes: 5)),
        1,
      );
    });

    test('ne descend pas dans les sous-dossiers', () async {
      final sub = Directory(p.join(dir.path, 'sous'))..createSync();
      final nested = File(p.join(sub.path, 'ai_opt_1.jpg'));
      await nested.writeAsString('x');
      await nested.setLastModified(DateTime.now().subtract(const Duration(days: 1)));

      final removed = await TempFileCleaner.sweep(directory: dir);

      expect(removed, 0);
      expect(await nested.exists(), isTrue);
    });

    test('ne leve pas sur un repertoire absent', () async {
      final absent = Directory(p.join(dir.path, 'nulle-part'));
      expect(await TempFileCleaner.sweep(directory: absent), 0);
    });
  });

  group('deleteIfOurs', () {
    test('supprime un fichier portant un de nos prefixes', () async {
      final file = await write('ai_opt_9.jpg');
      expect(await TempFileCleaner.deleteIfOurs(file), isTrue);
      expect(await file.exists(), isFalse);
    });

    test('refuse de supprimer un fichier etranger, meme recent', () async {
      final photo = await write('DSC_0042.jpg');
      expect(await TempFileCleaner.deleteIfOurs(photo), isFalse);
      expect(await photo.exists(), isTrue,
          reason: 'la photo d origine de l utilisateur ne doit jamais partir');
    });

    test('reste sans effet sur un fichier deja absent', () async {
      final ghost = File(p.join(dir.path, 'ai_opt_fantome.jpg'));
      expect(await TempFileCleaner.deleteIfOurs(ghost), isFalse);
    });
  });
}
