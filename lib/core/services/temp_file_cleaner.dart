import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

/// Nettoyage des fichiers intermédiaires laissés dans le répertoire temporaire.
///
/// Chaque capture en produisait deux à trois — image optimisée pour l'IA, image
/// recadrée, copies destinées au partage — sans qu'aucune ne soit jamais
/// supprimée. Le système finit par purger son cache, mais entre-temps
/// l'application peut occuper plusieurs gigaoctets sans raison visible.
///
/// Règle de sûreté : **on ne supprime que ce que l'application a écrit
/// elle-même**, identifié par un préfixe connu. Une photo importée depuis la
/// galerie peut se trouver dans le même répertoire, et sur desktop le sélecteur
/// de fichiers renvoie le chemin réel du fichier de l'utilisateur.
class TempFileCleaner {
  TempFileCleaner._();

  /// Préfixes des fichiers écrits par l'application.
  static const prefixes = <String>[
    'cardex_thumb_',
    'cardex_download_',
    'cardex_photo',
    'ai_opt_', // ImageOptimizer
    'baked_', // recadrage de l'écran de validation
    'cardex_backup_', // archives de sauvegarde
    'CARDEX_', // cartes collector partagées
    'mock_capture_', // déclencheur en mode simulateur
    'framed_', // photo recadrée au format du viseur
  ];

  /// Un fichier plus récent que ce délai peut être en cours d'utilisation
  /// (partage en cours, analyse en vol) : on n'y touche pas.
  static const defaultMinimumAge = Duration(hours: 1);

  static bool _isOurs(String basename) =>
      prefixes.any((prefix) => basename.startsWith(prefix));

  /// Supprime un fichier intermédiaire dont on sait qu'il a fini de servir.
  ///
  /// Sans effet si le fichier ne porte pas un de nos préfixes : la garde évite
  /// qu'un changement d'appelant ne fasse disparaître la photo d'origine.
  static Future<bool> deleteIfOurs(File file) async {
    if (!_isOurs(path.basename(file.path))) return false;
    try {
      if (await file.exists()) {
        await file.delete();
        return true;
      }
    } catch (_) {}
    return false;
  }

  /// Balaie le répertoire temporaire et renvoie le nombre de fichiers supprimés.
  static Future<int> sweep({
    Directory? directory,
    Duration olderThan = defaultMinimumAge,
  }) async {
    try {
      final dir = directory ?? await getTemporaryDirectory();
      if (!await dir.exists()) return 0;

      final cutoff = DateTime.now().subtract(olderThan);
      var removed = 0;

      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        if (!_isOurs(path.basename(entity.path))) continue;

        try {
          final modified = await entity.lastModified();
          if (modified.isAfter(cutoff)) continue;
          await entity.delete();
          removed++;
        } catch (_) {
          // Fichier verrouillé ou déjà parti : sans importance.
        }
      }

      return removed;
    } catch (_) {
      return 0;
    }
  }
}
