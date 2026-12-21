import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ai_provider.dart';
import '../services/storage_providers.dart';

class SettingsRepository {
  final SharedPreferences _prefs;
  final FlutterSecureStorage _secureStorage;

  static const String _themeKey = 'pref_theme_mode';
  static const String _activeProviderKey = 'pref_active_ai_provider';
  static const String _isOnboardingCompleteKey = 'pref_is_onboarding_complete';

  // Clés API préfixées dans Secure Storage
  static const String _apiKeyPrefix = 'secure_api_key_';
  // Modèles d'IA sélectionnés préfixés dans SharedPreferences
  static const String _aiModelPrefix = 'pref_ai_model_';

  SettingsRepository(this._prefs, this._secureStorage);

  // --- GENERAL PREFERENCES ---

  /// Récupère le mode de thème actuel (Clair, Sombre, Système)
  ThemeMode getThemeMode() {
    final themeStr = _prefs.getString(_themeKey);
    if (themeStr == null) return ThemeMode.system;
    return ThemeMode.values.firstWhere(
      (e) => e.name == themeStr,
      orElse: () => ThemeMode.system,
    );
  }

  /// Met à jour le mode de thème
  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setString(_themeKey, mode.name);
  }

  /// Vérifie si l'onboarding (configuration de bienvenue) a été complété
  bool isOnboardingComplete() {
    return _prefs.getBool(_isOnboardingCompleteKey) ?? false;
  }

  /// Définit l'état de l'onboarding
  Future<void> setOnboardingComplete(bool complete) async {
    await _prefs.setBool(_isOnboardingCompleteKey, complete);
  }

  // --- AI PREFERENCES ---

  /// Récupère le fournisseur d'IA sélectionné
  AiProvider getActiveProvider() {
    final providerStr = _prefs.getString(_activeProviderKey);
    if (providerStr == null) return AiProvider.mock;
    return AiProvider.fromString(providerStr);
  }

  /// Change le fournisseur d'IA sélectionné
  Future<void> setActiveProvider(AiProvider provider) async {
    await _prefs.setString(_activeProviderKey, provider.name);
  }

  // Modèles dépréciés → modèles de remplacement (migration automatique)
  static const Map<String, String> _deprecatedModels = {
    'gemini-1.5-flash': 'gemini-3.8-flash',
    'gemini-1.5-pro': 'gemini-3.8-flash',
    'gemini-2.5-flash': 'gemini-3.8-flash',
    'google/gemini-flash-1.5': 'google/gemini-3.8-flash',
    'google/gemini-flash-1.5-8b': 'google/gemini-3.8-flash',
    'google/gemini-2.0-flash-001': 'google/gemini-3.8-flash',
    'google/gemini-2.0-flash-lite-001': 'google/gemini-3.8-flash',
    'google/gemini-2.5-flash': 'google/gemini-3.8-flash',
    'gpt-4o': 'gpt-5.6-terra',
    'gpt-4o-mini': 'gpt-5.6-terra',
    'claude-3-5-sonnet-20241022': 'claude-sonnet-5',
    'claude-3-5-haiku-20241022': 'claude-haiku-4-5',
    // Identifiants Anthropic mal formés diffusés par une version précédente :
    // le séparateur de version est un tiret, pas un point.
    'claude-haiku-4.5': 'claude-haiku-4-5',
    'claude-fable-5.1': 'claude-fable-5-1',
  };

  /// Récupère le modèle actif pour un fournisseur donné (avec migration des modèles dépréciés)
  String getActiveModel(AiProvider provider) {
    final key = '$_aiModelPrefix${provider.name}';
    final saved = _prefs.getString(key) ?? provider.defaultModel;

    // Migration automatique si le modèle sauvegardé est obsolète
    final migrated = _deprecatedModels[saved];
    if (migrated != null) {
      // Persistance silencieuse du modèle migré
      _prefs.setString(key, migrated);
      return migrated;
    }

    return saved;
  }

  /// Modifie le modèle actif pour un fournisseur donné
  Future<void> setActiveModel(AiProvider provider, String model) async {
    final key = '$_aiModelPrefix${provider.name}';
    await _prefs.setString(key, model);
  }

  // --- API KEY SECURE STORAGE ---

  /// Récupère la clé API chiffrée d'un fournisseur
  Future<String?> getApiKey(AiProvider provider) async {
    if (provider == AiProvider.mock) return 'mock_key';
    final key = '$_apiKeyPrefix${provider.name}';
    return await _secureStorage.read(key: key);
  }

  /// Enregistre de manière sécurisée la clé API d'un fournisseur
  Future<void> setApiKey(AiProvider provider, String apiKey) async {
    if (provider == AiProvider.mock) return;
    final key = '$_apiKeyPrefix${provider.name}';
    await _secureStorage.write(key: key, value: apiKey);
  }

  /// Supprime la clé API d'un fournisseur
  Future<void> deleteApiKey(AiProvider provider) async {
    if (provider == AiProvider.mock) return;
    final key = '$_apiKeyPrefix${provider.name}';
    await _secureStorage.delete(key: key);
  }

  /// Fournisseurs qui ont une cle enregistree.
  Future<Set<AiProvider>> providersWithKey() async {
    final found = <AiProvider>{};
    for (final p in AiProvider.values) {
      if (p == AiProvider.mock) continue;
      final k = await getApiKey(p);
      if (k != null && k.trim().isNotEmpty) found.add(p);
    }
    return found;
  }

  // --- GENERAL ACTIONS ---

  /// Réinitialise tous les paramètres de l'application et supprime les clés API stockées
  Future<void> clearAll() async {
    final pending = _prefs.getStringList('import_queue') ?? [];
    if (pending.isNotEmpty) {
      final docs = await getApplicationDocumentsDirectory();
      final queue = Directory(path.join(docs.path, 'import_queue'));
      if (await queue.exists()) {
        final root = await queue.resolveSymbolicLinks();
        for (final candidate in pending) {
          final file = File(candidate);
          if (await file.exists() &&
              path.isWithin(root, await file.resolveSymbolicLinks())) {
            await file.delete();
          }
        }
      }
    }
    // Le marqueur de migration n'est pas une préférence utilisateur.
    // Le conserver empêche la résurrection de la base historique après reset.
    await _prefs.setBool('isar_import_done_v1', true);
    for (final key in _prefs.getKeys()) {
      if (key != 'isar_import_done_v1') await _prefs.remove(key);
    }
    await _secureStorage.deleteAll();
  }
}

/// Provider pour SettingsRepository
final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final secureStorage = ref.watch(secureStorageProvider);
  return SettingsRepository(prefs, secureStorage);
});
