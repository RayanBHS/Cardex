import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/ai_provider.dart';

/// Service qui analyse la liste des modèles enregistrés pour une marque
/// et retourne une carte de réorganisation / unification (ex: {"Logan 1": "Logan I", "Logan 2": "Logan II"}).
class ModelGroupingService {
  static Future<Map<String, String>?> groupModels({
    required String brand,
    required List<String> rawModelNames,
    required AiSettings settings,
    required String apiKey,
  }) async {
    if (rawModelNames.isEmpty) return {};

    final prompt = _buildPrompt(brand, rawModelNames);

    try {
      final jsonResult = await _callAi(
        prompt: prompt,
        settings: settings,
        apiKey: apiKey,
      );

      if (jsonResult == null) return null;

      final mappingRaw = jsonResult['mapping'] as Map<String, dynamic>?;
      if (mappingRaw == null) return null;

      final mapping = <String, String>{};
      for (final entry in mappingRaw.entries) {
        mapping[entry.key] = entry.value.toString();
      }
      return mapping;
    } catch (_) {
      return null;
    }
  }

  static String _buildPrompt(String brand, List<String> rawModels) {
    final listStr = rawModels.map((m) => '"$m"').join(', ');
    return '''Tu es un expert en classification automobile.
Pour la marque "$brand", voici une liste de noms de modèles saisis dans une application :
[$listStr]

Certains noms désignent le même modèle ou la même génération sous une orthographe légèrement différente (ex: "Logan 1" et "Logan I", "Golf 7" et "Golf VII", "M4" et "M4 Competition").
Harmonise et unifie ces noms en utilisant la nomenclature officielle standardisée avec des chiffres romains ou la dénomination officielle exacte.

Retourne UNIQUEMENT un objet JSON brut respectant la structure suivante (sans balise markdown) :
{
  "mapping": {
    "Nom Bruto 1": "Nom Officiel Unifié 1",
    "Nom Bruto 2": "Nom Officiel Unifié 2"
  }
}
Chaque nom original présent dans la liste d'entrée DOIT être une clé dans l'objet "mapping".''';
  }

  static Future<Map<String, dynamic>?> _callAi({
    required String prompt,
    required AiSettings settings,
    required String apiKey,
  }) async {
    switch (settings.provider) {
      case AiProvider.gemini:
        return _callGemini(prompt, apiKey, settings.model);
      case AiProvider.claude:
        return _callClaude(prompt, apiKey, settings.model);
      default:
        final baseUrl = _getBaseUrl(settings.provider);
        if (baseUrl == null) return null;
        final extraHeaders = _getExtraHeaders(settings.provider);
        return _callOpenAiCompatible(prompt, apiKey, settings.model, baseUrl, extraHeaders);
    }
  }

  static Future<Map<String, dynamic>?> _callGemini(
      String prompt, String apiKey, String model) async {
    final url = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
    );
    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': apiKey,
      },
      body: jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt}
            ]
          }
        ],
        'generationConfig': {'response_mime_type': 'application/json'},
      }),
    ).timeout(const Duration(seconds: 60));

    if (response.statusCode != 200) return null;
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = json['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) return null;
    final content = candidates[0]['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>?;
    if (parts == null || parts.isEmpty) return null;
    final text = (parts[0]['text'] as String? ?? '').trim();
    return _parseJsonText(text);
  }

  static Future<Map<String, dynamic>?> _callClaude(
      String prompt, String apiKey, String model) async {
    final response = await http.post(
      Uri.parse('https://api.anthropic.com/v1/messages'),
      headers: {
        'Content-Type': 'application/json',
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
      },
      body: jsonEncode({
        'model': model,
        'max_tokens': 2000,
        'messages': [
          {'role': 'user', 'content': prompt}
        ],
      }),
    ).timeout(const Duration(seconds: 60));

    if (response.statusCode != 200) return null;
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final content = json['content'] as List<dynamic>?;
    if (content == null || content.isEmpty) return null;
    final text = (content[0]['text'] as String? ?? '').trim();
    return _parseJsonText(text);
  }

  static Future<Map<String, dynamic>?> _callOpenAiCompatible(
      String prompt, String apiKey, String model, String baseUrl,
      [Map<String, String> extraHeaders = const {}]) async {
    final response = await http.post(
      Uri.parse(baseUrl),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
        ...extraHeaders,
      },
      body: jsonEncode({
        'model': model,
        'messages': [
          {'role': 'user', 'content': prompt}
        ],
        'response_format': {'type': 'json_object'},
        'max_tokens': 2000,
      }),
    ).timeout(const Duration(seconds: 60));

    if (response.statusCode != 200) return null;
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = json['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) return null;
    final message = choices[0]['message'] as Map<String, dynamic>?;
    final text = (message?['content'] as String? ?? '').trim();
    return _parseJsonText(text);
  }

  static Map<String, dynamic>? _parseJsonText(String text) {
    try {
      var cleaned = text;
      if (cleaned.startsWith('```json')) {
        cleaned = cleaned.substring(7);
      } else if (cleaned.startsWith('```')) {
      cleaned = cleaned.substring(3);
    }
      if (cleaned.endsWith('```')) cleaned = cleaned.substring(0, cleaned.length - 3);
      return jsonDecode(cleaned.trim()) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static String? _getBaseUrl(AiProvider provider) {
    switch (provider) {
      case AiProvider.openai:
        return 'https://api.openai.com/v1/chat/completions';
      case AiProvider.groq:
        return 'https://api.groq.com/openai/v1/chat/completions';
      case AiProvider.mistral:
        return 'https://api.mistral.ai/v1/chat/completions';
      case AiProvider.grok:
        return 'https://api.x.ai/v1/chat/completions';
      case AiProvider.openrouter:
        return 'https://openrouter.ai/api/v1/chat/completions';
      case AiProvider.deepseek:
        return 'https://api.deepseek.com/chat/completions';
      case AiProvider.qwen:
        return 'https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions';
      default:
        return null;
    }
  }

  static Map<String, String> _getExtraHeaders(AiProvider provider) {
    if (provider == AiProvider.openrouter) {
      return {
        'HTTP-Referer': 'https://cardex.app',
        'X-Title': 'CARDEX App',
      };
    }
    return {};
  }
}
