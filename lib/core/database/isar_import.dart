import 'dart:io';

import 'package:isar/isar.dart' as isar_lib;
import 'package:shared_preferences/shared_preferences.dart';

import 'app_database.dart';
import 'car_capture.dart';
import 'car_model.dart';
import 'legacy_isar/car_capture.dart' as legacy;
import 'legacy_isar/car_model.dart' as legacy;
import '../repositories/collection_repository.dart';

/// Reprise unique des données de l'ancienne base Isar.
///
/// La collection était stockée par Isar, dont le générateur épinglait
/// `analyzer < 6` et bloquait désormais toute autre génération de code. Le
/// passage à Drift ne doit rien faire perdre : au premier lancement de la
/// nouvelle version, si un fichier Isar existe, son contenu est transféré.
///
/// L'opération est marquée comme faite dans les préférences, et l'ancienne base
/// est conservée : en cas de doute, elle reste lisible.
class IsarImport {
  IsarImport._();

  static const _doneKey = 'isar_import_done_v1';
  static const _isarFileName = 'default.isar';

  /// Transfère l'ancienne base si elle existe et n'a pas déjà été reprise.
  ///
  /// Renvoie le nombre de captures reprises, ou `-1` si rien n'était à faire.
  /// N'échoue jamais bruyamment : une reprise impossible ne doit pas empêcher
  /// l'application de démarrer.
  static Future<int> runIfNeeded({
    required AppDatabase database,
    required SharedPreferences prefs,
    required String directory,
  }) async {
    if (prefs.getBool(_doneKey) ?? false) return -1;

    final isarFile = File('$directory/$_isarFileName');
    if (!await isarFile.exists()) {
      // Installation neuve : rien à reprendre, on ne repassera pas ici.
      await prefs.setBool(_doneKey, true);
      return -1;
    }

    try {
      // Une reprise précédemment échouée ne doit pas écraser les captures
      // ajoutées depuis. Conserver les deux bases pour une récupération.
      if (await (database.select(database.carCaptureRows)..limit(1))
              .getSingleOrNull() !=
          null) {
        return -1;
      }
      final imported = await _transfer(database, directory);
      await prefs.setBool(_doneKey, true);
      return imported;
    } catch (_) {
      // Base illisible ou verrouillee : on laisse le drapeau a false pour
      // retenter au prochain lancement plutot que de perdre les donnees.
      return -1;
    }
  }

  static Future<int> _transfer(AppDatabase database, String directory) async {
    final isar = await isar_lib.Isar.open(
      [legacy.CarModelSchema, legacy.CarCaptureSchema],
      directory: directory,
    );

    try {
      final legacyModels = await isar.carModels.where().findAll();
      final legacyCaptures = await isar.carCaptures.where().findAll();
      if (legacyCaptures.isEmpty && legacyModels.isEmpty) return 0;

      // Le lien porte le rattachement : il faut le charger explicitement,
      // c'est la sémantique d'Isar.
      for (final capture in legacyCaptures) {
        await capture.carModel.load();
      }

      final models = legacyModels
          .map((m) => CarModel()
            ..uniqueKey = m.uniqueKey
            ..brand = m.brand
            ..model = m.model)
          .toList();

      final captures = <BackupCapture>[];
      for (final legacyCapture in legacyCaptures) {
        final key = legacyCapture.carModel.value?.uniqueKey;
        if (key == null) continue; // capture orpheline : rien a rattacher

        captures.add(BackupCapture(
          CarCapture()
            ..imagePath = legacyCapture.imagePath
            ..date = legacyCapture.date
            ..latitude = legacyCapture.latitude
            ..longitude = legacyCapture.longitude
            ..locationName = legacyCapture.locationName
            ..confidence = legacyCapture.confidence
            ..recognitionProvider = legacyCapture.recognitionProvider
            ..manuallyVerified = legacyCapture.manuallyVerified,
          key,
        ));
      }

      return CollectionRepository(database)
          .replaceAllFromBackup(models: models, captures: captures);
    } finally {
      await isar.close();
    }
  }
}
