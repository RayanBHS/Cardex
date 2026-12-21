import 'dart:io';
import 'dart:math';
import '../../models/car_recognition_result.dart';
import 'car_recognition_provider.dart';

class MockCarRecognitionProvider implements CarRecognitionProvider {
  static const List<Map<String, dynamic>> _predictions = [
    {'brand': 'Porsche', 'model': '911 GT3 RS', 'confidence': 0.98},
    {'brand': 'Tesla', 'model': 'Model S Plaid', 'confidence': 0.94},
    {'brand': 'Audi', 'model': 'R8 V10 Decennium', 'confidence': 0.96},
    {'brand': 'Alpine', 'model': 'A110 R', 'confidence': 0.93},
    {'brand': 'Ford', 'model': 'GT', 'confidence': 0.95},
    {'brand': 'Ferrari', 'model': 'SF90 Stradale', 'confidence': 0.97},
    {'brand': 'Peugeot', 'model': '208 GT', 'confidence': 0.91},
    {'brand': 'Renault', 'model': 'Clio V E-Tech', 'confidence': 0.92},
    {'brand': 'BMW', 'model': 'M4 Competition', 'confidence': 0.95},
    {'brand': 'Lamborghini', 'model': 'Huracan Tecnica', 'confidence': 0.97},
  ];

  @override
  Future<CarRecognitionResult> recognize(File image, String apiKey, String model) async {
    // Simuler le délai réseau d'une analyse d'image par IA
    await Future<void>.delayed(const Duration(milliseconds: 1800));

    // Sélectionner une voiture aléatoirement
    final random = Random();
    final item = _predictions[random.nextInt(_predictions.length)];

    return CarRecognitionResult.success(
      CarPrediction(
        brand: item['brand'] as String,
        model: item['model'] as String,
        confidence: item['confidence'] as double,
      ),
    );
  }

  @override
  Future<bool> testConnection(String apiKey, String model) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    return true;
  }

  @override
  Future<VisionTestResult> testVisionSupport(String apiKey, String model) async {
    await Future<void>.delayed(const Duration(milliseconds: 800));
    return VisionTestResult.success();
  }
}

