import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/ai_provider.dart';

/// Modele propose par le compte de l'utilisateur chez un fournisseur.
class RemoteModel {
  final String id;

  /// true : le fournisseur annonce la lecture d'images ; null : il ne dit rien.
  final bool? vision;

  const RemoteModel(this.id, {this.vision});
}

/// Liste des modeles reellement disponibles avec une cle, lue chez le
/// fournisseur. Les noms ecrits dans l'app (AiProvider.availableModels)
/// vieillissent : cette liste suit les sorties de nouveaux modeles.
class ModelCatalog {
  final http.Client? _client;
  const ModelCatalog({http.Client? client}) : _client = client;

  /// Adresse de la liste des modeles, ou null si le fournisseur n'en a pas.
  static Uri? endpointFor(AiProvider p) => switch (p) {
        AiProvider.gemini || AiProvider.custom => Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models?pageSize=1000'),
        AiProvider.openai => Uri.parse('https://api.openai.com/v1/models'),
        AiProvider.claude =>
          Uri.parse('https://api.anthropic.com/v1/models?limit=100'),
        AiProvider.groq => Uri.parse('https://api.groq.com/openai/v1/models'),
        AiProvider.mistral => Uri.parse('https://api.mistral.ai/v1/models'),
        AiProvider.grok => Uri.parse('https://api.x.ai/v1/models'),
        AiProvider.openrouter =>
          Uri.parse('https://openrouter.ai/api/v1/models'),
        AiProvider.deepseek => Uri.parse('https://api.deepseek.com/models'),
        AiProvider.qwen =>
          Uri.parse('https://dashscope.aliyuncs.com/compatible-mode/v1/models'),
        AiProvider.mock => null,
      };

  static Map<String, String> headersFor(AiProvider p, String key) =>
      switch (p) {
        AiProvider.gemini || AiProvider.custom => {'x-goog-api-key': key},
        AiProvider.claude => {
            'x-api-key': key,
            'anthropic-version': '2023-06-01'
          },
        _ => {'Authorization': 'Bearer $key'},
      };

  /// Modeles du compte, ou null si la liste n'a pas pu etre lue (cle
  /// refusee, reseau...) : l'ecran garde alors les modeles suggeres.
  Future<List<RemoteModel>?> fetch(AiProvider p, String key) async {
    final url = endpointFor(p);
    if (url == null || key.trim().isEmpty) return null;
    try {
      final headers = headersFor(p, key.trim());
      final client = _client;
      final res = await (client != null
              ? client.get(url, headers: headers)
              : http.get(url, headers: headers))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      return parse(p, res.body);
    } catch (_) {
      return null;
    }
  }

  /// Mots qui designent des modeles sans rapport avec l'analyse de photos.
  static const _notChat = [
    'embed',
    'whisper',
    'tts',
    'dall-e',
    'moderation',
    'audio',
    'realtime',
    'transcribe',
    'imagen',
    'image-generation',
    'aqa',
    'veo',
    'babbage',
    'davinci',
    'search',
    'guard',
    'ocr',
  ];

  /// Lit la reponse du fournisseur. Les modeles qui annoncent la vision
  /// passent en tete, puis l'ordre alphabetique inverse (versions recentes
  /// d'abord).
  static List<RemoteModel> parse(AiProvider p, String body) {
    final json = jsonDecode(body);
    final out = <RemoteModel>[];
    if (p == AiProvider.gemini || p == AiProvider.custom) {
      for (final m in (json['models'] as List? ?? const [])) {
        final methods =
            (m['supportedGenerationMethods'] as List?)?.cast<String>() ??
                const [];
        final id = (m['name'] as String? ?? '').replaceFirst('models/', '');
        if (!methods.contains('generateContent') || !id.startsWith('gemini')) {
          continue;
        }
        out.add(RemoteModel(id, vision: true));
      }
    } else {
      for (final m in (json['data'] as List? ?? const [])) {
        final id = m['id'] as String? ?? '';
        if (id.isEmpty) continue;
        bool? vision;
        if (p == AiProvider.claude) {
          vision = true; // tous les modeles Claude lisent les images
        } else if (m['architecture'] is Map) {
          final input =
              (m['architecture']['input_modalities'] as List?)?.cast<String>();
          if (input != null) vision = input.contains('image');
        } else if (m['capabilities'] is Map &&
            m['capabilities']['vision'] is bool) {
          vision = m['capabilities']['vision'] as bool;
        }
        // OpenRouter liste des centaines de modeles : seuls ceux qui lisent les images.
        if (p == AiProvider.openrouter && vision != true) continue;
        out.add(RemoteModel(id, vision: vision));
      }
    }
    final seen = <String>{};
    final kept = [
      for (final m in out)
        if (!_notChat.any(m.id.toLowerCase().contains) && seen.add(m.id)) m,
    ];
    kept.sort((a, b) {
      final va = a.vision == true ? 0 : 1;
      final vb = b.vision == true ? 0 : 1;
      return va != vb ? va - vb : b.id.compareTo(a.id);
    });
    return kept;
  }
}
