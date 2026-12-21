class CarPrediction {
  final String brand;
  final String model;
  final double confidence;
  final List<CarPrediction> alternatives;

  CarPrediction({
    required this.brand,
    required this.model,
    required this.confidence,
    this.alternatives = const [],
  });

  factory CarPrediction.fromJson(Map<String, dynamic> json) {
    return CarPrediction(
      alternatives: (json['alternatives'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .take(3)
          .map((j) => CarPrediction(
              brand: j['brand'] as String? ?? '',
              model: j['model'] as String? ?? '',
              confidence: (j['confidence'] as num? ?? 0).toDouble()))
          .toList(),
      brand: json['brand'] as String? ?? 'Inconnue',
      model: json['model'] as String? ?? 'Inconnu',
      confidence: (json['confidence'] as num? ?? 0.0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'brand': brand,
        'model': model,
        'confidence': confidence,
      };
}

class CarRecognitionResult {
  final bool success;
  final CarPrediction? prediction;
  final String? errorMessage;

  CarRecognitionResult({
    required this.success,
    this.prediction,
    this.errorMessage,
  });

  factory CarRecognitionResult.success(CarPrediction prediction) {
    return CarRecognitionResult(
      success: true,
      prediction: prediction,
    );
  }

  factory CarRecognitionResult.failure(String message) {
    return CarRecognitionResult(
      success: false,
      errorMessage: message,
    );
  }
}
