import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../../models/car_recognition_result.dart';
import '../image_mime.dart';
import 'ai_error.dart';
import 'car_recognition_provider.dart';

class GeminiProvider implements CarRecognitionProvider {
  /// Client injectable pour les tests. Quand il est absent, on passe par les
  /// fonctions de premier niveau de `http`, comportement d'origine.
  final http.Client? _client;

  const GeminiProvider({http.Client? client}) : _client = client;

  Future<http.Response> _post(
    Uri url, {
    required Map<String, String> headers,
    required Object body,
  }) {
    final client = _client;
    if (client != null) return client.post(url, headers: headers, body: body);
    return http.post(url, headers: headers, body: body);
  }

  /// Modèles candidats à essayer dans l'ordre en cas de 404 (pour parer aux dépréciations Google)
  List<String> _getCandidateModels(String initialModel) {
    final list = <String>[];
    if (initialModel.isNotEmpty) {
      list.add(initialModel);
    }
    list.addAll([
      'gemini-3.8-flash',
      'gemini-3.7-flash',
      'gemini-3.6-flash',
      'gemini-2.5-flash',
      'gemini-2.0-flash',
      'gemini-1.5-flash-latest',
    ]);
    return list.toSet().toList();
  }

  /// Un repli n'a de sens que si le modele demande n'existe pas ou plus.
  ///
  /// Reessayer sur une cle refusee ou un quota depasse renverrait le corps
  /// complet de la requete — image base64 comprise — jusqu'a six fois pour rien.
  static bool _worthTryingAnotherModel(int statusCode) =>
      statusCode == 404 || statusCode == 400;

  Future<http.Response> _postWithFallback(
    String apiKey,
    String model,
    Map<String, dynamic> body, {
    Duration timeout = const Duration(seconds: 40),
  }) async {
    final candidates = _getCandidateModels(model);
    http.Response? lastResponse;
    Object? lastError;

    for (final candidate in candidates) {
      final url = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$candidate:generateContent',
      );
      try {
        final res = await _post(
          url,
          headers: {
            'Content-Type': 'application/json',
            // La cle passe par un en-tete : en query string elle se retrouve
            // dans les journaux des proxies et des outils reseau.
            'x-goog-api-key': apiKey,
          },
          body: jsonEncode(body),
        ).timeout(timeout);

        if (res.statusCode == 200) return res;

        lastResponse = res;
        if (!_worthTryingAnotherModel(res.statusCode)) return res;
      } catch (e) {
        // Reseau ou timeout : le modele suivant echouerait de la meme facon.
        lastError = e;
        break;
      }
    }

    if (lastResponse != null) return lastResponse;
    throw lastError ??
        const SocketException('Impossible de contacter l\'API Gemini');
  }

  @override
  Future<CarRecognitionResult> recognize(
      File image, String apiKey, String model) async {
    try {
      final bytes = await image.readAsBytes();
      final base64Image = base64Encode(bytes);
      final mimeType = sniffImageMimeType(bytes);

      const prompt =
          'Analyse cette image de voiture. Renvoie UNIQUEMENT un objet JSON avec les clés "brand" (marque), "model" (modèle) et "confidence" (score de confiance entre 0.0 et 1.0). Si plusieurs modèles sont plausibles, ajoute "alternatives", un tableau de trois objets maximum avec brand, model et confidence. Ne mets pas de balises de code Markdown (comme ```json). Renvoie le JSON brut.';

      final body = {
        'contents': [
          {
            'parts': [
              {'text': prompt},
              {
                'inlineData': {
                  'mimeType': mimeType,
                  'data': base64Image,
                }
              }
            ]
          }
        ]
      };

      final response = await _postWithFallback(apiKey, model, body);

      if (response.statusCode != 200) {
        return CarRecognitionResult.failure(
          AiError.fromResponse(response.statusCode, response.body,
              provider: 'Gemini'),
        );
      }

      final jsonResponse = jsonDecode(response.body) as Map<String, dynamic>;

      final candidates = jsonResponse['candidates'] as List<dynamic>?;
      if (candidates == null || candidates.isEmpty) {
        return CarRecognitionResult.failure(
            'Aucune réponse générée par Gemini.');
      }

      final content = candidates[0]['content'] as Map<String, dynamic>?;
      final parts = content?['parts'] as List<dynamic>?;
      if (parts == null || parts.isEmpty) {
        return CarRecognitionResult.failure('Contenu de réponse Gemini vide.');
      }

      final text = parts[0]['text'] as String? ?? '';

      final cleanJsonText = _cleanJsonMarkdown(text);
      final predictionJson = jsonDecode(cleanJsonText) as Map<String, dynamic>;

      return CarRecognitionResult.success(
        CarPrediction.fromJson(predictionJson),
      );
    } catch (e) {
      return CarRecognitionResult.failure(
          AiError.fromException(e, provider: 'Gemini'));
    }
  }

  String _cleanJsonMarkdown(String text) {
    var cleaned = text.trim();
    if (cleaned.startsWith('```json')) {
      cleaned = cleaned.substring(7);
    } else if (cleaned.startsWith('```')) {
      cleaned = cleaned.substring(3);
    }
    if (cleaned.endsWith('```')) {
      cleaned = cleaned.substring(0, cleaned.length - 3);
    }
    return cleaned.trim();
  }

  @override
  Future<bool> testConnection(String apiKey, String model) async {
    try {
      final response = await _postWithFallback(
        apiKey,
        model,
        {
          'contents': [
            {
              'parts': [
                {'text': 'ping'}
              ]
            }
          ]
        },
        timeout: const Duration(seconds: 7),
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<VisionTestResult> testVisionSupport(
      String apiKey, String model) async {
    // 1. D'abord tester la connexion basique
    final connectionOk = await testConnection(apiKey, model);
    if (!connectionOk) return VisionTestResult.failure();

    // 2. Tester la vision avec une image minimale
    try {
      final url = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
      );
      final response = await _post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': apiKey,
        },
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': 'Réponds OK.'},
                {
                  'inlineData': {
                    'mimeType': 'image/png',
                    'data': kTestImageBase64,
                  }
                }
              ]
            }
          ]
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return VisionTestResult.success();
      } else {
        final body = response.body.toLowerCase();
        if (body.contains('vision') ||
            body.contains('image') ||
            body.contains('multimodal') ||
            response.statusCode == 400) {
          return VisionTestResult.noVision();
        }
        return VisionTestResult
            .success(); // Probablement OK mais erreur transitoire
      }
    } catch (_) {
      // La connexion texte marche, on assume que la vision est supportée
      return VisionTestResult.success();
    }
  }
}
