import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/ai_provider.dart';
import '../repositories/settings_repository.dart';

/// Notifier pour gérer réactivement le mode de thème (Clair / Sombre / Système)
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  final SettingsRepository _repository;

  ThemeModeNotifier(this._repository) : super(_repository.getThemeMode());

  Future<void> setThemeMode(ThemeMode mode) async {
    await _repository.setThemeMode(mode);
    state = mode;
  }
}

/// Provider global pour le ThemeMode de l'application
final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  final repository = ref.watch(settingsRepositoryProvider);
  return ThemeModeNotifier(repository);
});

/// Notifier pour gérer réactivement les réglages d'IA actifs et l'état de l'onboarding
class AiSettingsNotifier extends StateNotifier<AiSettings> {
  final SettingsRepository _repository;

  AiSettingsNotifier(this._repository)
      : super(AiSettings(
          provider: _repository.getActiveProvider(),
          model: _repository.getActiveModel(_repository.getActiveProvider()),
          isConfigured: _repository.isOnboardingComplete(),
        ));

  /// Change le fournisseur d'IA actif
  Future<void> updateProvider(AiProvider provider) async {
    await _repository.setActiveProvider(provider);
    final model = _repository.getActiveModel(provider);
    state = state.copyWith(provider: provider, model: model);
  }

  /// Change le modèle d'IA actif pour le fournisseur actuel
  Future<void> updateModel(String model) async {
    await _repository.setActiveModel(state.provider, model);
    state = state.copyWith(model: model);
  }

  /// Marque l'onboarding comme complété ou non
  Future<void> setOnboardingComplete(bool complete) async {
    await _repository.setOnboardingComplete(complete);
    state = state.copyWith(isConfigured: complete);
  }

  /// Réinitialise tous les réglages
  Future<void> resetAll() async {
    await _repository.clearAll();
    state = AiSettings(
      provider: AiProvider.mock,
      model: AiProvider.mock.defaultModel,
      isConfigured: false,
    );
  }
}

/// Provider global pour les réglages d'IA et de configuration
final aiSettingsProvider = StateNotifierProvider<AiSettingsNotifier, AiSettings>((ref) {
  final repository = ref.watch(settingsRepositoryProvider);
  return AiSettingsNotifier(repository);
});

/// Provider déclencheur pour forcer l'ouverture/focus de la recherche
final searchFocusTriggerProvider = StateProvider<int>((ref) => 0);

