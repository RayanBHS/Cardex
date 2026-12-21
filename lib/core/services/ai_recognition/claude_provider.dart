import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../../models/car_recognition_result.dart';
import '../image_mime.dart';
import 'ai_error.dart';
import 'car_recognition_provider.dart';

class ClaudeProvider implements CarRecognitionProvider {
  @override
  Future<CarRecognitionResult> recognize(
      File image, String apiKey, String model) async {
    try {
      final bytes = await image.readAsBytes();
      final base64Image = base64Encode(bytes);
      // L'API valide le type declare contre les octets reels : le deduire du
      // contenu, jamais de l'extension du fichier.
      final mediaType = sniffImageMimeType(bytes);

      final url = Uri.parse('https://api.anthropic.com/v1/messages');

      const prompt =
          'Analyse cette image de voiture. Renvoie UNIQUEMENT un objet JSON avec les clés "brand" (marque), "model" (modèle) et "confidence" (score de confiance entre 0.0 et 1.0). Si plusieurs modèles sont plausibles, ajoute "alternatives", un tableau de trois objets maximum avec brand, model et confidence. N\'ajoute aucune explication ni texte en dehors du JSON.';

      final body = {
        'model': model,
        'max_tokens': 150,
        'messages': [
          {
            'role': 'user',
            'content': [
              {
                'type': 'image',
                'source': {
                  'type': 'base64',
                  'media_type': mediaType,
                  'data': base64Image,
                }
              },
              {
                'type': 'text',
                'text': prompt,
              }
            ]
          }
        ]
      };

      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'x-api-key': apiKey,
              'anthropic-version': '2023-06-01',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 40));

      if (response.statusCode != 200) {
        return CarRecognitionResult.failure(
          AiError.fromResponse(response.statusCode, response.body,
              provider: 'Claude'),
        );
      }

      final jsonResponse = jsonDecode(response.body) as Map<String, dynamic>;
      final content = jsonResponse['content'] as List<dynamic>?;
      if (content == null || content.isEmpty) {
        return CarRecognitionResult.failure(
            'Aucun contenu retourné par Claude.');
      }

      final textContent = content[0]['text'] as String? ?? '';

      final predictionJson =
          jsonDecode(textContent.trim()) as Map<String, dynamic>;

      return CarRecognitionResult.success(
        CarPrediction.fromJson(predictionJson),
      );
    } catch (e) {
      return CarRecognitionResult.failure(
          AiError.fromException(e, provider: 'Claude'));
    }
  }

  @override
  Future<bool> testConnection(String apiKey, String model) async {
    try {
      final url = Uri.parse('https://api.anthropic.com/v1/messages');
      final body = {
        'model': model,
        'max_tokens': 10,
        'messages': [
          {'role': 'user', 'content': 'Test connection.'}
        ]
      };
      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'x-api-key': apiKey,
              'anthropic-version': '2023-06-01',
            },
            body: jsonEncode(body),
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
      final url = Uri.parse('https://api.anthropic.com/v1/messages');
      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'x-api-key': apiKey,
              'anthropic-version': '2023-06-01',
            },
            body: jsonEncode({
              'model': model,
              'max_tokens': 10,
              'messages': [
                {
                  'role': 'user',
                  'content': [
                    {
                      'type': 'image',
                      'source': {
                        'type': 'base64',
                        'media_type': 'image/png',
                        'data': kTestImageBase64,
                      }
                    },
                    {
                      'type': 'text',
                      'text': 'Réponds OK.',
                    }
                  ]
                }
              ],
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
