import 'package:cardex/core/database/app_database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

/// Base éphémère, entièrement en mémoire, pour les tests.
///
/// Aucune bibliothèque native n'est téléchargée au premier lancement : c'est un
/// gain net sur l'ancienne base, dont chaque suite devait récupérer un binaire.
AppDatabase openTestDatabase() {
  // Chaque test ouvre la sienne ; l'avertissement de Drift sur les instances
  // multiples ne s'applique pas ici, elles ne partagent aucun fichier.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(NativeDatabase.memory());
}
