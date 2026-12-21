import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/database/app_database.dart';
import 'core/database/database_provider.dart';
import 'core/database/isar_import.dart';
import 'core/providers/settings_provider.dart';
import 'core/services/storage_providers.dart';
import 'core/services/temp_file_cleaner.dart';
import 'core/theme/app_theme.dart';
import 'features/navigation/main_navigation_screen.dart';
import 'features/navigation/startup_gate.dart';
import 'features/setup/setup_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();


  // Bloquer l'orientation en portrait
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  // Initialiser SharedPreferences
  final sharedPreferences = await SharedPreferences.getInstance();

  final database = AppDatabase();

  // Reprise unique de l'ancienne base Isar, si l'appareil en porte une.
  // Bloquant volontairement : l'application ne doit pas s'ouvrir sur une
  // collection vide alors que les donnees sont en cours de transfert.
  final dir = await getApplicationDocumentsDirectory();
  await IsarImport.runIfNeeded(
    database: database,
    prefs: sharedPreferences,
    directory: dir.path,
  );

  // Purge les intermediaires laisses par les sessions precedentes (images
  // optimisees, recadrages, copies de partage). Non bloquant : le demarrage
  // n'a pas a attendre un nettoyage de cache.
  unawaited(TempFileCleaner.sweep());

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
        appDatabaseProvider.overrideWithValue(database),
      ],
      child: const CardexApp(),
    ),
  );
}

class CardexApp extends ConsumerWidget {
  const CardexApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final aiSettings = ref.watch(aiSettingsProvider);

    return MaterialApp(
      title: 'CARDEX',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      home: aiSettings.isConfigured
          ? const StartupGate(child: MainNavigationScreen())
          : const SetupScreen(),
    );
  }
}
