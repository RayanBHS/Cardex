import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'package:archive/archive_io.dart';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/car_capture.dart';
import '../database/car_model.dart';
import '../repositories/collection_repository.dart';

/// Contenu d'une sauvegarde deja desérialisé et validé, prêt à être écrit.
class BackupBundle {
  final List<CarModel> models;
  final List<BackupCapture> captures;

  /// Nom du fichier image dans l'archive, par capture (même ordre que
  /// [captures]). `null` quand la capture n'a pas de photo embarquée.
  final List<String?> imageFileNames;

  const BackupBundle({
    required this.models,
    required this.captures,
    required this.imageFileNames,
  });
}

/// Lecture et écriture des sauvegardes de collection.
///
/// Une sauvegarde est une archive ZIP contenant un manifeste JSON **et les
/// photos**. Les versions précédentes n'exportaient que le manifeste, dont les
/// `imagePath` désignent des fichiers privés à l'application : restaurer
/// ailleurs, ou après une réinstallation, ne rendait que des vignettes cassées.
/// Le format JSON brut reste accepté à l'import pour ne pas invalider les
/// sauvegardes déjà réalisées.
class BackupService {
  BackupService._();

  static const manifestName = 'cardex_backup.json';
  static const photosFolder = 'photos';
  static const formatVersion = 2;

  // --- Écriture ---

  /// Construit le manifeste JSON d'une collection.
  ///
  /// Format unique, partagé par l'export local et la synchronisation cloud :
  /// les deux divergeaient, et la charge envoyée au cloud omettait
  /// `modelUniqueKey`, ce qui la rendait impossible à réimporter.
  static Map<String, dynamic> buildManifest({
    required List<CarModel> models,
    required List<CarCapture> captures,
    Map<int, String>? imageFileNames,
  }) {
    return {
      'formatVersion': formatVersion,
      'timestamp': DateTime.now().toIso8601String(),
      'models': models
          .map((m) => {
                'uniqueKey': m.uniqueKey,
                'brand': m.brand,
                'model': m.model,
              })
          .toList(),
      'captures': captures.map((c) {
        final embedded = imageFileNames?[c.id];
        return {
          'favorite': c.favorite,
          'tags': c.tags,
          'album': c.album,
          'imagePath': c.imagePath,
          if (embedded != null) 'imageFile': embedded,
          'date': c.date.toIso8601String(),
          'latitude': c.latitude,
          'longitude': c.longitude,
          'locationName': c.locationName,
          'confidence': c.confidence,
          'recognitionProvider': c.recognitionProvider,
          'manuallyVerified': c.manuallyVerified,
          'modelUniqueKey': c.carModel?.uniqueKey ?? '',
        };
      }).toList(),
    };
  }

  /// Écrit une archive de sauvegarde dans le répertoire temporaire et renvoie
  /// le fichier produit.
  static Future<File> exportArchive(CollectionRepository repo,
      {void Function(double)? onProgress,
      bool Function()? isCancelled,
      List<String>? goals}) async {
    final models = await repo.getAllModels();
    final captures = await repo.getAllCaptures();
    final files = <String, String>{};
    final embedded = <int, String>{};
    for (final c in captures) {
      if (c.imagePath.startsWith('http') || !await File(c.imagePath).exists()) {
        continue;
      }
      final name = '${c.id}_${path.basename(c.imagePath)}';
      files['$photosFolder/$name'] = c.imagePath;
      embedded[c.id] = name;
    }
    final manifestData = buildManifest(
        models: models, captures: captures, imageFileNames: embedded);
    if (goals != null) manifestData['goals'] = goals;
    final manifest = jsonEncode(manifestData);
    final temp = await getTemporaryDirectory();
    final target =
        File(path.join(temp.path, 'cardex_backup_${const Uuid().v4()}.zip'));
    final port = ReceivePort();
    final worker = await Isolate.spawn(
        _encodeBackup, [port.sendPort, target.path, files, manifest]);
    SendPort? commands;
    try {
      await for (final message in port) {
        if (message is SendPort) {
          commands = message;
          continue;
        }
        if (message == 'done') return target;
        if (message is String) throw FormatException(message);
        if (message is double) {
          onProgress?.call(message);
          commands!.send(!(isCancelled?.call() ?? false));
        }
      }
      throw const FormatException('Sauvegarde interrompue');
    } catch (_) {
      // Le worker ferme les fichiers avant de signaler une erreur.
      if (await target.exists()) {
        try {
          await target.delete();
        } catch (_) {}
      }
      rethrow;
    } finally {
      worker.kill();
      port.close();
    }
  }

  // --- Lecture ---

  /// Désérialise un manifeste sans rien écrire.
  ///
  /// Toute donnée invalide lève ici, donc avant que la collection existante ne
  /// soit touchée.
  static BackupBundle parseManifest(Map<String, dynamic> json) {
    final modelsData = json['models'] as List<dynamic>;
    final capturesData = json['captures'] as List<dynamic>;

    final models = <CarModel>[];
    for (final entry in modelsData) {
      final m = entry as Map<String, dynamic>;
      models.add(CarModel()
        ..uniqueKey = m['uniqueKey'] as String
        ..brand = m['brand'] as String
        ..model = m['model'] as String);
    }

    final captures = <BackupCapture>[];
    final imageFileNames = <String?>[];
    for (final entry in capturesData) {
      final c = entry as Map<String, dynamic>;
      final capture = CarCapture()
        ..favorite = c['favorite'] as bool? ?? false
        ..tags = (c['tags'] as List<dynamic>? ?? []).cast<String>()
        ..album = c['album'] as String? ?? ''
        ..imagePath = c['imagePath'] as String
        ..date = DateTime.parse(c['date'] as String)
        ..latitude = (c['latitude'] as num?)?.toDouble()
        ..longitude = (c['longitude'] as num?)?.toDouble()
        ..locationName = c['locationName'] as String?
        ..confidence = (c['confidence'] as num?)?.toDouble() ?? 0.0
        ..recognitionProvider = c['recognitionProvider'] as String? ?? 'inconnu'
        ..manuallyVerified = c['manuallyVerified'] as bool? ?? false;

      captures.add(BackupCapture(capture, c['modelUniqueKey'] as String));
      imageFileNames.add(c['imageFile'] as String?);
    }

    CollectionRepository.validateBackup(models: models, captures: captures);
    return BackupBundle(
      models: models,
      captures: captures,
      imageFileNames: imageFileNames,
    );
  }

  /// Restaure une sauvegarde depuis une archive ZIP ou un manifeste JSON brut.
  ///
  /// Renvoie le nombre de captures restaurées. Lève si le contenu est illisible
  /// — auquel cas la collection existante n'a pas été modifiée.
  static Future<int> importFrom(File file, CollectionRepository repo) async {
    final bytes = await file.readAsBytes();

    Archive? archive;
    Map<String, dynamic> manifest;

    if (_looksLikeZip(bytes)) {
      archive = ZipDecoder().decodeBytes(bytes);
      final entry = archive.findFile(manifestName);
      if (entry == null) {
        throw const FormatException(
          'Archive invalide : $manifestName est absent.',
        );
      }
      manifest = jsonDecode(utf8.decode(entry.content)) as Map<String, dynamic>;
    } else {
      manifest = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    }

    return importFromManifest(manifest, repo, archive: archive);
  }

  /// Restaure depuis un manifeste déjà désérialisé (chemin partagé avec le
  /// collage de JSON et, à terme, la restauration cloud).
  static Future<int> importFromManifest(
    Map<String, dynamic> manifest,
    CollectionRepository repo, {
    Archive? archive,
  }) async {
    // Phase 1 : tout valider avant d'écrire quoi que ce soit.
    final goals =
        (manifest['goals'] as List<dynamic>?)?.cast<String>().toList();
    final bundle = parseManifest(manifest);

    // Phase 2 : extraire les photos embarquées vers le stockage de l'app.
    if (archive != null) {
      final appDir = await getApplicationDocumentsDirectory();
      final photosDir = Directory(path.join(appDir.path, photosFolder));
      if (!await photosDir.exists()) {
        await photosDir.create(recursive: true);
      }

      for (var i = 0; i < bundle.captures.length; i++) {
        final name = bundle.imageFileNames[i];
        if (name == null) continue;

        final entry = archive.findFile('$photosFolder/$name');
        if (entry == null) continue;

        final restored = File(path.join(
          photosDir.path,
          '${const Uuid().v4()}${path.extension(name)}',
        ));
        await restored.writeAsBytes(entry.content);
        bundle.captures[i].capture.imagePath = restored.path;
      }
    }

    // Phase 3 : une seule transaction, effacement et réinsertion.
    final restored = await repo.replaceAllFromBackup(
      models: bundle.models,
      captures: bundle.captures,
    );
    if (goals != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('collection_goals', goals);
    }
    return restored;
  }

  /// En-tête d'une archive ZIP (« PK\x03\x04 »).
  static bool _looksLikeZip(List<int> bytes) =>
      bytes.length >= 4 &&
      bytes[0] == 0x50 &&
      bytes[1] == 0x4B &&
      bytes[2] == 0x03 &&
      bytes[3] == 0x04;
}

Future<void> _encodeBackup(List<Object> args) async {
  final port = args[0] as SendPort;
  final encoder = ZipFileEncoder();
  final commands = ReceivePort();
  final iterator = StreamIterator<dynamic>(commands);
  port.send(commands.sendPort);
  Future<void> checkpoint(double progress) async {
    port.send(progress);
    if (!await iterator.moveNext() || iterator.current != true) {
      throw const FormatException('Sauvegarde annulée');
    }
  }

  Object? failure;
  try {
    encoder.create(args[1] as String);
    final files = args[2] as Map<String, String>;
    var done = 0;
    await checkpoint(0);
    for (final entry in files.entries) {
      await encoder.addFile(File(entry.value), entry.key, ZipFileEncoder.store);
      await checkpoint(++done / (files.length + 1));
    }
    encoder.addArchiveFile(
        ArchiveFile.string(BackupService.manifestName, args[3] as String));
    await checkpoint(1);
  } catch (e) {
    failure = e;
  } finally {
    try {
      await encoder.close();
    } catch (e) {
      failure ??= e;
    }
    await iterator.cancel();
    commands.close();
  }
  port.send(failure?.toString() ?? 'done');
}
