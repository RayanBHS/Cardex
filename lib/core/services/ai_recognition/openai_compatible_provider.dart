import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../../models/car_recognition_result.dart';
import '../image_mime.dart';
import 'ai_error.dart';
import 'car_recognition_provider.dart';

class OpenAiCompatibleProvider implements CarRecognitionProvider {
  final String baseUrl;
  final String testUrl;
  final Map<String, String> extraHeaders;
  final bool useJsonResponseFormat;

  const OpenAiCompatibleProvider({
    required this.baseUrl,
    required this.testUrl,
    this.extraHeaders = const {},
    this.useJsonResponseFormat = true,
  });

  @override
  Future<CarRecognitionResult> recognize(
      File image, String apiKey, String model) async {
    try {
      final bytes = await image.readAsBytes();
      final base64Image = base64Encode(bytes);
      final mimeType = sniffImageMimeType(bytes);

      final url = Uri.parse(baseUrl);

      const prompt =
          'Analyse cette image de voiture. Renvoie UNIQUEMENT un objet JSON avec les clés "brand" (marque), "model" (modèle) et "confidence" (score de confiance entre 0.0 et 1.0). En cas de doute, ajoute un tableau "alternatives" de trois objets maximum avec brand, model et confidence. N\'ajoute aucune explication en dehors du JSON.';

      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
        ...extraHeaders,
      };

      final body = <String, dynamic>{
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
        'max_tokens': 500,
      };

      if (useJsonResponseFormat && !baseUrl.contains('openrouter.ai')) {
        body['response_format'] = {'type': 'json_object'};
      }

      var response = await http
          .post(
            url,
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 40));

      // Repli si le provider refuse le format json_object
      if (response.statusCode != 200 && body.containsKey('response_format')) {
        body.remove('response_format');
        response = await http
            .post(
              url,
              headers: headers,
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 40));
      }

      if (response.statusCode != 200) {
        return CarRecognitionResult.failure(
          AiError.fromResponse(response.statusCode, response.body,
              provider: url.host),
        );
      }

      final jsonResponse = jsonDecode(response.body) as Map<String, dynamic>;
      final choices = jsonResponse['choices'] as List<dynamic>?;
      if (choices == null || choices.isEmpty) {
        return CarRecognitionResult.failure(
            'Aucun choix retourné par le modèle.');
      }

      final message = choices[0]['message'] as Map<String, dynamic>?;
      final textContent = message?['content'] as String? ?? '';

      final cleanJson = _extractJson(textContent);
      final predictionJson = jsonDecode(cleanJson) as Map<String, dynamic>;

      return CarRecognitionResult.success(
        CarPrediction.fromJson(predictionJson),
      );
    } catch (e) {
      return CarRecognitionResult.failure(
          AiError.fromException(e, provider: Uri.parse(baseUrl).host));
    }
  }

  String _extractJson(String text) {
    var s = text.trim();
    if (s.startsWith('```json')) {
      s = s.substring(7);
    } else if (s.startsWith('```')) {
      s = s.substring(3);
    }
    if (s.endsWith('```')) s = s.substring(0, s.length - 3);
    s = s.trim();

    final firstBrace = s.indexOf('{');
    final lastBrace = s.lastIndexOf('}');
    if (firstBrace != -1 && lastBrace != -1 && lastBrace > firstBrace) {
      s = s.substring(firstBrace, lastBrace + 1);
    }
    return s;
  }

  @override
  Future<bool> testConnection(String apiKey, String model) async {
    try {
      final headers = {
        'Authorization': 'Bearer $apiKey',
        ...extraHeaders,
      };

      final response = await http
          .get(
            Uri.parse(testUrl),
            headers: headers,
          )
          .timeout(const Duration(seconds: 7));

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
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
        ...extraHeaders,
      };

      final response = await http
          .post(
            Uri.parse(baseUrl),
            headers: headers,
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
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) return VisionTestResult.success();

      final body = response.body.toLowerCase();
      if (body.contains('vision') ||
          body.contains('image') ||
          body.contains('does not support') ||
          body.contains('multimodal') ||
          response.statusCode == 400 ||
          response.statusCode == 422) {
        return VisionTestResult.noVision();
      }
      return VisionTestResult.success();
    } catch (_) {
      return VisionTestResult.success();
    }
  }
}
