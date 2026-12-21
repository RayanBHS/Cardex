import 'dart:convert';
import 'dart:io';

import 'package:cardex/core/models/ai_provider.dart';
import 'package:cardex/core/repositories/collection_repository.dart';
import 'package:cardex/core/repositories/settings_repository.dart';
import 'package:cardex/core/services/backup_service.dart';
import 'package:cardex/core/services/bounded_json_cache.dart';
import 'package:cardex/core/services/car_specs_service.dart';
import 'package:cardex/core/services/cloud_sync_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePathProvider extends PathProviderPlatform with MockPlatformInterfaceMixin {
  final String root;
  _FakePathProvider(this.root);

  @override
  Future<String?> getTemporaryPath() async => root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root;
}

/// Mise a jour depuis la version d'origine, sans perte de donnees.
///
/// Ce fichier reconstitue l'etat exact qu'un appareil portait sous la version
/// anterieure a l'audit (commit 8646697) -- preferences, keychain, base Isar,
/// caches et sauvegarde exportee -- puis verifie que le code actuel le relit
/// integralement.
///
/// Les schemas Isar n'ont pas ete touches : la base est binairement
/// compatible. Ce qui a change, ce sont les formats de cache et la liste des
/// fournisseurs cloud, d'ou les cas ci-dessous.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cardex_migration');
    PathProviderPlatform.instance = _FakePathProvider(dir.path);
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  /// Preferences telles que les ecrivait la version d'origine.
  Map<String, Object> legacyPrefs() => {
        'pref_theme_mode': 'dark',
        'pref_active_ai_provider': 'claude',
        'pref_is_onboarding_complete': true,
        'pref_ai_model_gemini': 'gemini-3.8-flash',
        // Identifiant mal forme diffuse par la version d'origine.
        'pref_ai_model_claude': 'claude-haiku-4.5',
        // Fiche technique : chaine JSON stockee telle quelle, sans enveloppe.
        'car_specs_v1_bmw_serie_3':
            '{"variants":[{"name":"320i","release_year":"1994","description":"Berline"}],"_provider":"gemini"}',
        // Resume Wikipedia : texte brut, pas du JSON.
        'brand_summary_bmw': 'BMW est un constructeur automobile allemand.',
        // Cle devenue orpheline apres la suppression de la sauvegarde auto.
        'cloud_auto_sync_enabled': true,
      };

  group('preferences', () {
    late SettingsRepository repo;

    setUp(() async {
      SharedPreferences.setMockInitialValues(legacyPrefs());
      FlutterSecureStorage.setMockInitialValues({});
      repo = SettingsRepository(
        await SharedPreferences.getInstance(),
        const FlutterSecureStorage(),
      );
    });

    test('le theme, le fournisseur et l onboarding sont conserves', () {
      expect(repo.getThemeMode(), ThemeMode.dark);
      expect(repo.getActiveProvider(), AiProvider.claude);
      expect(repo.isOnboardingComplete(), isTrue);
    });

    test('un modele encore valide n est pas touche', () {
      expect(repo.getActiveModel(AiProvider.gemini), 'gemini-3.8-flash');
    });

    test('l identifiant Claude mal forme est migre', () {
      // La version d'origine proposait claude-haiku-4.5, qui n'existe pas :
      // sans migration, l'utilisateur reste bloque sur un modele en 404.
      expect(repo.getActiveModel(AiProvider.claude), 'claude-haiku-4-5');
    });

    test('la migration est persistee, pas seulement calculee', () async {
      repo.getActiveModel(AiProvider.claude);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('pref_ai_model_claude'), 'claude-haiku-4-5');
    });
  });

  group('cles API du keychain', () {
    test('les cles enregistrees par la version d origine restent lisibles', () async {
      SharedPreferences.setMockInitialValues(legacyPrefs());
      FlutterSecureStorage.setMockInitialValues({
        'secure_api_key_claude': 'sk-ant-cle-existante',
        'secure_api_key_gemini': 'AIza-cle-existante',
      });
      final repo = SettingsRepository(
        await SharedPreferences.getInstance(),
        const FlutterSecureStorage(),
      );

      expect(await repo.getApiKey(AiProvider.claude), 'sk-ant-cle-existante');
      expect(await repo.getApiKey(AiProvider.gemini), 'AIza-cle-existante');
    });
  });

  group('caches', () {
    test('une fiche technique de l ancien format reste lisible', () async {
      SharedPreferences.setMockInitialValues(legacyPrefs());

      final specs = await CarSpecsService.loadCachedSpecs(brand: 'BMW', model: 'Serie 3');

      expect(specs, isNotNull,
          reason: 'le cache borne doit relire une valeur non enveloppee');
      expect(specs!.variants.first.name, '320i');
      expect(specs.variants.first.releaseYear, '1994');
    });

    test('un resume Wikipedia en texte brut reste lisible', () async {
      SharedPreferences.setMockInitialValues(legacyPrefs());
      final prefs = await SharedPreferences.getInstance();

      // Le cache enveloppe desormais ses valeurs en JSON ; un texte brut n'en
      // est pas, et doit malgre tout ressortir intact.
      const summaryCache = BoundedJsonCache(prefix: 'brand_summary_');
      expect(
        summaryCache.read(prefs, 'brand_summary_bmw'),
        'BMW est un constructeur automobile allemand.',
      );
    });
  });

  group('comptes cloud', () {
    test('un compte Google Drive existant est retrouve', () async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({
        'cloud_account_google_drive': jsonEncode({
          'provider': 'googleDrive',
          'email': 'moi@exemple.fr',
          'displayName': 'Moi',
          'connectedAt': '2026-01-01T10:00:00.000',
        }),
      });

      final info = await CloudSyncService.getAccountInfo(CloudProvider.googleDrive);
      expect(info, isNotNull);
      expect(info!.email, 'moi@exemple.fr');
    });

    test('un compte OneDrive residuel n est pas pris pour un compte Google', () async {
      // CloudProvider.oneDrive a ete retire. Sans garde, fromJson retombait sur
      // googleDrive et affichait un compte Microsoft comme un compte Google.
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({
        'cloud_account_google_drive': jsonEncode({
          'provider': 'oneDrive',
          'email': 'moi@outlook.fr',
          'displayName': 'Moi',
          'connectedAt': '2026-01-01T10:00:00.000',
        }),
      });

      final info = await CloudSyncService.getAccountInfo(CloudProvider.googleDrive);
      expect(info, isNull,
          reason: 'un compte d un fournisseur disparu doit etre ignore');
    });
  });

  group('base et sauvegardes', () {
    test('les captures ecrites par la version d origine sont relues', () async {
      final    db = openTestDatabase();
      final repo = CollectionRepository(db);

      // Ecriture avec le meme schema que la version d'origine.
      await repo.addCapture(
        brand: 'Koenigsegg',
        model: 'Jesko',
        imagePath: p.join(dir.path, 'ancienne.jpg'),
        confidence: 0.97,
        recognitionProvider: 'gemini',
        manuallyVerified: true,
        latitude: 48.85,
        longitude: 2.35,
        locationName: 'Paris, France',
      );

      final captures = await repo.getAllCaptures();
      expect(captures, hasLength(1));
      expect(captures.first.carModel!.brand, 'Koenigsegg');
      expect(captures.first.manuallyVerified, isTrue);
      expect(captures.first.recognitionProvider, 'gemini');

    await db.close();
    });

    test('une sauvegarde exportee par la version d origine est importable', () async {
      // Format exact produit par l'ancien _exportBackup : JSON brut copie dans
      // le presse-papiers, sans formatVersion ni photos embarquees.
      final legacyBackup = jsonEncode({
        'models': [
          {'uniqueKey': 'koenigsegg_jesko', 'brand': 'Koenigsegg', 'model': 'Jesko'},
          {'uniqueKey': 'mercedes_cla_45', 'brand': 'Mercedes', 'model': 'CLA 45'},
        ],
        'captures': [
          {
            'imagePath': '/data/user/0/com.example.cardex/app_flutter/photos/a.jpg',
            'date': '2026-01-01T12:00:00.000',
            'latitude': 48.85,
            'longitude': 2.35,
            'locationName': 'Paris, France',
            'confidence': 0.97,
            'recognitionProvider': 'gemini',
            'manuallyVerified': false,
            'modelUniqueKey': 'koenigsegg_jesko',
          },
          {
            'imagePath': '/data/user/0/com.example.cardex/app_flutter/photos/b.jpg',
            'date': '2026-01-02T12:00:00.000',
            'latitude': null,
            'longitude': null,
            'locationName': 'Lieu inconnu',
            'confidence': 0.91,
            'recognitionProvider': 'openai',
            'manuallyVerified': true,
            'modelUniqueKey': 'mercedes_cla_45',
          },
        ],
      });

      final file = File(p.join(dir.path, 'ancienne_sauvegarde.json'));
      await file.writeAsString(legacyBackup);

      final    db = openTestDatabase();
      final repo = CollectionRepository(db);

      final restored = await BackupService.importFrom(file, repo);

      expect(restored, 2, reason: 'les deux captures doivent etre rattachees');
      final captures = await repo.getAllCaptures();
      expect(
        captures.map((c) => c.carModel!.model).toSet(),
        {'Jesko', 'CLA 45'},
      );
      final paris = captures.firstWhere((c) => c.locationName == 'Paris, France');
      expect(paris.latitude, closeTo(48.85, 0.001));
      expect(paris.recognitionProvider, 'gemini');

    await db.close();
    });
  });
}
