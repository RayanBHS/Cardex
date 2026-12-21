import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/car_specs.dart';
import '../models/ai_provider.dart';
import 'bounded_json_cache.dart';

/// Service qui interroge l'IA active pour obtenir les fiches techniques
/// de chaque motorisation d'un modèle de voiture donné.
class CarSpecsService {
  static const _cachePrefix = 'car_specs_v1_';

  /// Le cache est borne : sans limite, il grossissait indefiniment dans les
  /// preferences, qui sont chargees en entier au demarrage.
  static const cache = BoundedJsonCache(prefix: _cachePrefix, maxEntries: 200);

  /// Cle de cache locale d'une fiche technique.
  ///
  /// Exposee car BrandAchievementService lit le meme cache pour en extraire
  /// l'annee de sortie : dupliquer le format des deux cotes ferait diverger
  /// silencieusement les lectures des ecritures.
  static String cacheKeyFor(String brand, String model) =>
      '$_cachePrefix${brand}_$model'.toLowerCase().replaceAll(' ', '_');

  /// Récupère les specs d'un véhicule, avec mise en cache locale.
  static Future<CarSpecs?> fetchSpecs({
    required String brand,
    required String model,
    required AiSettings settings,
    required String apiKey,
    bool forceRefresh = false,
  }) async {
    final cacheKey = cacheKeyFor(brand, model);

    // 1. Essayer le cache local (SharedPreferences) sauf si forceRefresh est demandé
    if (!forceRefresh) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final cached = cache.read(prefs, cacheKey);
        if (cached != null) {
          final json = jsonDecode(cached) as Map<String, dynamic>;
          return _parseSpecs(brand, model, json, json['_provider'] as String?);
        }
      } catch (_) {}
    }

    // 2. Appeler l'IA
    try {
      final result = await _callAi(
        brand: brand,
        model: model,
        settings: settings,
        apiKey: apiKey,
      );
      if (result == null) return null;

      result['_provider'] = settings.provider.name;

      // Mettre en cache
      try {
        final prefs = await SharedPreferences.getInstance();
        await cache.write(prefs, cacheKey, jsonEncode(result));
      } catch (_) {}

      return _parseSpecs(brand, model, result, settings.provider.name);
    } catch (e) {
      return null;
    }
  }

  /// Récupère les specs depuis le cache local uniquement (sans appel réseau).
  static Future<CarSpecs?> loadCachedSpecs({
    required String brand,
    required String model,
  }) async {
    final cacheKey = cacheKeyFor(brand, model);
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = cache.read(prefs, cacheKey);
      if (cached != null) {
        final json = jsonDecode(cached) as Map<String, dynamic>;
        return _parseSpecs(brand, model, json, json['_provider'] as String?);
      }
    } catch (_) {}
    return null;
  }

  /// Supprime le cache local d'un véhicule.
  static Future<void> clearCachedSpecs({
    required String brand,
    required String model,
  }) async {
    final cacheKey = cacheKeyFor(brand, model);
    try {
      final prefs = await SharedPreferences.getInstance();
      await cache.remove(prefs, cacheKey);
    } catch (_) {}
  }

  static CarSpecs _parseSpecs(String brand, String model, Map<String, dynamic> json,
      [String? provider]) {
    final variantsRaw = json['variants'] as List<dynamic>? ?? [];
    final variants = variantsRaw
        .map((v) => CarEngineVariant.fromJson(v as Map<String, dynamic>))
        .where((v) => v.name.isNotEmpty)
        .toList();

    if (variants.isEmpty) {
      variants.add(CarEngineVariant(
        name: model,
        description: (json['description'] as String?) ?? '',
        launchPrice: json['launch_price'] as String?,
        topSpeed: json['top_speed'] as String?,
        zeroToHundred: json['zero_to_hundred'] as String?,
        fuelType: json['fuel_type'] as String?,
        power: json['power'] as String?,
      ));
    }

    return CarSpecs(brand: brand, model: model, variants: variants, provider: provider);
  }

  static Future<Map<String, dynamic>?> _callAi({
    required String brand,
    required String model,
    required AiSettings settings,
    required String apiKey,
  }) async {
    final prompt = _buildPrompt(brand, model);

    switch (settings.provider) {
      case AiProvider.mock:
        return {
          'variants': [
            {
              'name': '$model Standard',
              'release_year': '2022',
              'description': 'Fiche technique simulée en mode hors-ligne pour la $brand $model.',
              'launch_price': '35 000 €',
              'top_speed': '220 km/h',
              'zero_to_hundred': '6.8 s',
              'fuel_type': 'Essence',
              'power': '190 ch',
              'weight': '1 420 kg',
              'displacement': '2.0 l',
              'range': null,
            }
          ]
        };

      case AiProvider.gemini:
        return _callGemini(prompt, apiKey, settings.model);

      case AiProvider.claude:
        return _callClaude(prompt, apiKey, settings.model);

      case AiProvider.custom:
        if (apiKey.startsWith('AIza') || settings.model.toLowerCase().contains('gemini')) {
          return _callGemini(prompt, apiKey, settings.model);
        } else {
          return _callOpenAiCompatible(
            prompt, apiKey, settings.model, 'https://openrouter.ai/api/v1/chat/completions',
            _getExtraHeaders(AiProvider.openrouter),
          );
        }

      default:
        final baseUrl = _getBaseUrl(settings.provider);
        if (baseUrl == null) return null;
        final extraHeaders = _getExtraHeaders(settings.provider);
        return _callOpenAiCompatible(prompt, apiKey, settings.model, baseUrl, extraHeaders);
    }
  }

  static String _buildPrompt(String brand, String model) {
    return '''Tu es une encyclopédie automobile rigoureuse.
Génère les fiches techniques exactes et réelles pour : $brand $model.

Fournis des caractéristiques réelles très précises :
- "top_speed" : Vitesse max réelle (ex: "250 km/h")
- "zero_to_hundred" : Temps 0 à 100 km/h en secondes (ex: "6.8 s")
- "power" : Puissance DIN en chevaux (ex: "190 ch")
- "launch_price" : Prix de lancement indicatif en euros (ex: "35 900 €")
- "displacement" : Cylindrée du moteur en litres si thermique/hybride (ex: "2.0 l", null si 100% électrique)
- "range" : Autonomie réelle en km si véhicule électrique ou hybride (ex: "520 km", null si purement thermique)
- "description" : Paragraphe de 2-3 phrases décrivant fidèlement ce modèle et sa motorisation.

Retourne UNIQUEMENT un objet JSON valide avec cette structure exacte (sans balises markdown) :
{
  "variants": [
    {
      "name": "Nom de la version (ex: $model 200, $model 45 AMG)",
      "release_year": "Année de sortie du modèle, ex: 2019 ou 2019-2024",
      "description": "Paragraphe de 2-3 phrases décrivant cette version et ses caractéristiques réelles.",
      "launch_price": "Prix de lancement indicatif en euros, ex: 35 900 €",
      "top_speed": "Vitesse max, ex: 220 km/h",
      "zero_to_hundred": "0 à 100 km/h, ex: 7.5 s",
      "fuel_type": "Essence / Diesel / Hybride / Électrique",
      "power": "Puissance, ex: 150 ch",
      "weight": "Poids à vide, ex: 1 450 kg",
      "displacement": "Cylindrée, ex: 2.0 l",
      "range": "Autonomie, ex: 580 km",
      "rarity": "'Commun', 'Rare', 'Épique' ou 'Légendaire'",
      "overall_rating": 88,
      "fut_vit": 315,
      "fut_acc": 850,
      "fut_pui": 639,
      "fut_cyl": 750,
      "fut_val": 890,
      "fut_aut": 720
    }
  ]
}

"overall_rating" est une note globale de 0 à 99. Les six champs "fut_*" sont
des scores de 0 à 999 : vitesse max, accélération, puissance, cylindrée,
rapport prix/valeur et autonomie. Ils alimentent la carte collector.

Sois strictement fidèle aux données réelles. Ne génère QUE du JSON brut.
''';
  }

  static Future<Map<String, dynamic>?> _callGemini(
      String prompt, String apiKey, String model) async {
    final candidateModels = {
      if (model.isNotEmpty) model,
      'gemini-3.8-flash',
      'gemini-3.7-flash',
      'gemini-3.6-flash',
      'gemini-2.5-flash',
      'gemini-2.0-flash',
    }.toList();

    for (final candidate in candidateModels) {
      try {
        final url = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$candidate:generateContent',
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
        ).timeout(const Duration(seconds: 30));

        if (response.statusCode == 200) {
          final json = jsonDecode(response.body) as Map<String, dynamic>;
          final candidates = json['candidates'] as List<dynamic>?;
          if (candidates != null && candidates.isNotEmpty) {
            final content = candidates[0]['content'] as Map<String, dynamic>?;
            final parts = content?['parts'] as List<dynamic>?;
            if (parts != null && parts.isNotEmpty) {
              final text = (parts[0]['text'] as String? ?? '').trim();
              final parsed = _parseJsonText(text);
              if (parsed != null) return parsed;
            }
          }
        }
      } catch (_) {}
    }
    return null;
  }

  static Future<Map<String, dynamic>?> _callClaude(
      String prompt, String apiKey, String model) async {
    try {
      final response = await http.post(
        Uri.parse('https://api.anthropic.com/v1/messages'),
        headers: {
          'Content-Type': 'application/json',
          'x-api-key': apiKey,
          'anthropic-version': '2023-06-01',
        },
        body: jsonEncode({
          'model': model.isNotEmpty ? model : 'claude-opus-5',
          'max_tokens': 2000,
          'messages': [
            {'role': 'user', 'content': prompt}
          ],
        }),
      ).timeout(const Duration(seconds: 35));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final content = json['content'] as List<dynamic>?;
        if (content != null && content.isNotEmpty) {
          final text = (content[0]['text'] as String? ?? '').trim();
          return _parseJsonText(text);
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>?> _callOpenAiCompatible(
      String prompt, String apiKey, String model, String baseUrl,
      [Map<String, String> extraHeaders = const {}]) async {
    final candidateModels = {
      if (model.isNotEmpty) model,
      if (baseUrl.contains('openrouter.ai')) ...[
        'google/gemini-2.5-flash',
        'google/gemini-flash-1.5',
        'openai/gpt-4o-mini',
        'meta-llama/llama-3.3-70b-instruct',
        'deepseek/deepseek-chat',
      ],
      if (baseUrl.contains('openai.com')) 'gpt-4o-mini',
    }.toList();

    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $apiKey',
      ...extraHeaders,
    };

    for (final m in candidateModels) {
      final bodyWithFormat = {
        'model': m,
        'messages': [
          {'role': 'user', 'content': prompt}
        ],
        'response_format': {'type': 'json_object'},
        'max_tokens': 2000,
      };

      final bodyWithoutFormat = {
        'model': m,
        'messages': [
          {'role': 'user', 'content': prompt}
        ],
        'max_tokens': 2000,
      };

      // 1. Essai avec response_format si non OpenRouter
      if (!baseUrl.contains('openrouter.ai')) {
        try {
          final res = await http.post(
            Uri.parse(baseUrl),
            headers: headers,
            body: jsonEncode(bodyWithFormat),
          ).timeout(const Duration(seconds: 25));

          if (res.statusCode == 200) {
            final json = jsonDecode(res.body) as Map<String, dynamic>;
            final choices = json['choices'] as List<dynamic>?;
            if (choices != null && choices.isNotEmpty) {
              final message = choices[0]['message'] as Map<String, dynamic>?;
              final text = (message?['content'] as String? ?? '').trim();
              final parsed = _parseJsonText(text);
              if (parsed != null) return parsed;
            }
          }
        } catch (_) {}
      }

      // 2. Essai sans response_format (OpenRouter & modèles sans support json_object)
      try {
        final res = await http.post(
          Uri.parse(baseUrl),
          headers: headers,
          body: jsonEncode(bodyWithoutFormat),
        ).timeout(const Duration(seconds: 25));

        if (res.statusCode == 200) {
          final json = jsonDecode(res.body) as Map<String, dynamic>;
          final choices = json['choices'] as List<dynamic>?;
          if (choices != null && choices.isNotEmpty) {
            final message = choices[0]['message'] as Map<String, dynamic>?;
            final text = (message?['content'] as String? ?? '').trim();
            final parsed = _parseJsonText(text);
            if (parsed != null) return parsed;
          }
        }
      } catch (_) {}
    }

    return null;
  }

  static Map<String, dynamic>? _parseJsonText(String text) {
    try {
      var cleaned = text.trim();
      if (cleaned.startsWith('```json')) {
        cleaned = cleaned.substring(7);
      } else if (cleaned.startsWith('```')) {
      cleaned = cleaned.substring(3);
    }
      if (cleaned.endsWith('```')) cleaned = cleaned.substring(0, cleaned.length - 3);
      cleaned = cleaned.trim();

      final firstBrace = cleaned.indexOf('{');
      final lastBrace = cleaned.lastIndexOf('}');
      if (firstBrace != -1 && lastBrace != -1 && lastBrace > firstBrace) {
        cleaned = cleaned.substring(firstBrace, lastBrace + 1);
      }

      return jsonDecode(cleaned) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Map<String, String> _getExtraHeaders(AiProvider provider) {
    switch (provider) {
      case AiProvider.openrouter:
        return {
          'HTTP-Referer': 'https://cardex.app',
          'X-Title': 'CARDEX',
        };
      default:
        return {};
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
}
