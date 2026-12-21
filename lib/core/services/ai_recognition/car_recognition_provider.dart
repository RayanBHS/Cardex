import 'dart:io';
import '../../models/car_recognition_result.dart';

/// Résultat détaillé d'un test de connexion avec vérification de la vision.
class VisionTestResult {
  final bool connectionOk;
  final bool visionSupported;
  final String message;

  const VisionTestResult({
    required this.connectionOk,
    required this.visionSupported,
    required this.message,
  });

  factory VisionTestResult.success() => const VisionTestResult(
        connectionOk: true,
        visionSupported: true,
        message: 'Connexion OK — Vision d\'image supportée',
      );

  factory VisionTestResult.noVision() => const VisionTestResult(
        connectionOk: true,
        visionSupported: false,
        message: 'Connexion OK — Ce modèle ne supporte pas la vision d\'image',
      );

  factory VisionTestResult.failure([String? detail]) => VisionTestResult(
        connectionOk: false,
        visionSupported: false,
        message: detail ?? 'Connexion échouée. Vérifiez votre clé API.',
      );
}

/// Image PNG 1×1 pixel blanc encodée en base64 pour les tests de vision.
const kTestImageBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8/5+hHgAHggJ/PchI7wAAAABJRU5ErkJggg==';

abstract class CarRecognitionProvider {
  /// Analyse l'image du véhicule et renvoie un résultat de prédiction ou une erreur.
  Future<CarRecognitionResult> recognize(File image, String apiKey, String model);

  /// Teste la validité de la clé API et de la connexion.
  Future<bool> testConnection(String apiKey, String model);

  /// Teste la connexion ET vérifie si le modèle supporte la vision d'image.
  Future<VisionTestResult> testVisionSupport(String apiKey, String model);
}
