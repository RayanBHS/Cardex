import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../../models/car_recognition_result.dart';
import '../image_mime.dart';
import 'ai_error.dart';
import 'car_recognition_provider.dart';

class OpenAiProvider implements CarRecognitionProvider {
  @override
  Future<CarRecognitionResult> recognize(
      File image, String apiKey, String model) async {
    try {
      final bytes = await image.readAsBytes();
      final base64Image = base64Encode(bytes);
      final mimeType = sniffImageMimeType(bytes);

      final url = Uri.parse('https://api.openai.com/v1/chat/completions');

      const prompt =
          'Analyse cette image de voiture. Renvoie UNIQUEMENT un objet JSON avec les clés "brand" (marque), "model" (modèle) et "confidence" (score de confiance entre 0.0 et 1.0). En cas de doute, ajoute un tableau "alternatives" avec trois objets maximum (brand, model, confidence).';

      final body = {
        'model': model,
        'messages': [
          {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': prompt},
              {
                'type': 'image_url',
                'image_url': {
                  'url': 'data:$mimeType;base64,$base64Image',
                }
              }
            ]
          }
        ],
        'response_format': {'type': 'json_object'},
        'max_tokens': 500,
      };

      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $apiKey',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 40));

      if (response.statusCode != 200) {
        return CarRecognitionResult.failure(
          AiError.fromResponse(response.statusCode, response.body,
              provider: 'OpenAI'),
        );
      }

      final jsonResponse = jsonDecode(response.body) as Map<String, dynamic>;
      final choices = jsonResponse['choices'] as List<dynamic>?;
      if (choices == null || choices.isEmpty) {
        return CarRecognitionResult.failure('Aucun choix retourné par OpenAI.');
      }

      final message = choices[0]['message'] as Map<String, dynamic>?;
      final textContent = message?['content'] as String? ?? '';

      final predictionJson =
          jsonDecode(textContent.trim()) as Map<String, dynamic>;

      return CarRecognitionResult.success(
        CarPrediction.fromJson(predictionJson),
      );
    } catch (e) {
      return CarRecognitionResult.failure(
          AiError.fromException(e, provider: 'OpenAI'));
    }
  }

  @override
  Future<bool> testConnection(String apiKey, String model) async {
    try {
      final url = Uri.parse('https://api.openai.com/v1/chat/completions');
      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $apiKey',
            },
            body: jsonEncode({
              'model': model,
              'messages': [
                {'role': 'user', 'content': 'ping'}
              ],
              'max_tokens': 1,
            }),
          )
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<VisionTestResult> testVisionSupport(
      String apiKey, String model) async {
    final connectionOk = await testConnection(apiKey, model);
    if (!connectionOk) return VisionTestResult.failure();

    try {
      final url = Uri.parse('https://api.openai.com/v1/chat/completions');
      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $apiKey',
            },
            body: jsonEncode({
              'model': model,
              'messages': [
                {
                  'role': 'user',
                  'content': [
                    {'type': 'text', 'text': 'Réponds OK.'},
                    {
                      'type': 'image_url',
                      'image_url': {
                        'url': 'data:image/png;base64,$kTestImageBase64',
                      }
                    }
                  ]
                }
              ],
              'max_tokens': 5,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) return VisionTestResult.success();

      final body = response.body.toLowerCase();
      if (body.contains('vision') ||
          body.contains('image') ||
          body.contains('does not support') ||
          response.statusCode == 400) {
        return VisionTestResult.noVision();
      }
      return VisionTestResult.success();
    } catch (_) {
      return VisionTestResult.success();
    }
  }
}
