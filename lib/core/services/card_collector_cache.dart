import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';

/// Service de persistance et de mise en cache des cartes collector PNG générées.
/// Les cartes restent conservées sur disque jusqu'à la suppression de la photo de voiture.
class CardCollectorCache {
  CardCollectorCache._();

  static Future<File> _getCacheFile(int captureId) async {
    final appDir = await getApplicationDocumentsDirectory();
    final cacheDir = Directory('${appDir.path}/card_collector_cache');
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    return File('${cacheDir.path}/card_capture_$captureId.png');
  }

  /// Récupère l'image PNG de la carte collector si elle existe déjà sur le disque
  static Future<Uint8List?> getCachedCardBytes(int captureId) async {
    try {
      final file = await _getCacheFile(captureId);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty) {
          return bytes;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Enregistre ou met à jour la carte collector PNG générée sur le disque
  static Future<void> saveCachedCardBytes(int captureId, Uint8List bytes) async {
    try {
      final file = await _getCacheFile(captureId);
      await file.writeAsBytes(bytes);
    } catch (_) {}
  }

  /// Supprime la carte collector générée lors de la suppression de la photo de voiture
  static Future<void> deleteCachedCard(int captureId) async {
    try {
      final file = await _getCacheFile(captureId);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  /// Supprime tout le dossier de cartes collector générées
  static Future<void> clearAllCache() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final cacheDir = Directory('${appDir.path}/card_collector_cache');
      if (await cacheDir.exists()) {
        await cacheDir.delete(recursive: true);
      }
    } catch (_) {}
  }
}
