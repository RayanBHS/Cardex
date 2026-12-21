import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';

/// Expose l'instance de base de données, écrasée au démarrage dans main.dart.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('AppDatabase n\'a pas été initialisée au démarrage');
});
