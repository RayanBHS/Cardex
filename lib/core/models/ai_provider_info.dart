import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'ai_provider.dart';

/// Ce qu'il faut savoir pour obtenir et reconnaitre la cle d'un fournisseur.
extension AiProviderInfo on AiProvider {
  /// Fournisseurs proposes a l'utilisateur. `custom` n'etait qu'un doublon de
  /// Gemini sous un autre nom : il reste lisible pour les anciennes
  /// configurations, mais n'est plus propose.
  static List<AiProvider> get listed =>
      AiProvider.values.where((p) => p != AiProvider.mock && p != AiProvider.custom).toList();

  /// Nom court, sans la marque redondante.
  String get shortName => switch (this) {
        AiProvider.mock => 'Simulateur',
        AiProvider.gemini => 'Gemini',
        AiProvider.openai => 'ChatGPT',
        AiProvider.claude => 'Claude',
        AiProvider.openrouter => 'OpenRouter',
        AiProvider.groq => 'Groq',
        AiProvider.mistral => 'Mistral',
        AiProvider.grok => 'Grok',
        AiProvider.deepseek => 'DeepSeek',
        AiProvider.qwen => 'Qwen',
        AiProvider.custom => 'Gemini',
      };

  String get company => switch (this) {
        AiProvider.mock => 'Hors ligne',
        AiProvider.gemini || AiProvider.custom => 'Google',
        AiProvider.openai => 'OpenAI',
        AiProvider.claude => 'Anthropic',
        AiProvider.openrouter => 'OpenRouter',
        AiProvider.groq => 'Groq',
        AiProvider.mistral => 'Mistral AI',
        AiProvider.grok => 'xAI',
        AiProvider.deepseek => 'DeepSeek',
        AiProvider.qwen => 'Alibaba Cloud',
      };

  /// Une phrase pour aider a choisir.
  String get tagline => switch (this) {
        AiProvider.gemini || AiProvider.custom => 'Recommandé : gratuit pour commencer, très bon en photo.',
        AiProvider.openai => 'Très précis, facturé à l\'usage.',
        AiProvider.claude => 'Très précis, facturé à l\'usage.',
        AiProvider.openrouter => 'Une seule clé pour des dizaines de modèles.',
        AiProvider.groq => 'Très rapide, offre gratuite limitée.',
        AiProvider.mistral => 'Fournisseur européen.',
        AiProvider.grok => 'Les modèles de xAI.',
        AiProvider.deepseek => 'Peu coûteux ; vision limitée selon le modèle.',
        AiProvider.qwen => 'Les modèles d\'Alibaba Cloud.',
        AiProvider.mock => 'Pour essayer l\'app sans clé : résultats fictifs.',
      };

  /// Page ou l'on cree sa cle.
  Uri? get keyUrl => switch (this) {
        AiProvider.gemini || AiProvider.custom => Uri.parse('https://aistudio.google.com/apikey'),
        AiProvider.openai => Uri.parse('https://platform.openai.com/api-keys'),
        AiProvider.claude => Uri.parse('https://console.anthropic.com/settings/keys'),
        AiProvider.openrouter => Uri.parse('https://openrouter.ai/keys'),
        AiProvider.groq => Uri.parse('https://console.groq.com/keys'),
        AiProvider.mistral => Uri.parse('https://console.mistral.ai/api-keys'),
        AiProvider.grok => Uri.parse('https://console.x.ai'),
        AiProvider.deepseek => Uri.parse('https://platform.deepseek.com/api_keys'),
        AiProvider.qwen => Uri.parse('https://www.alibabacloud.com/help/en/model-studio/get-api-key'),
        AiProvider.mock => null,
      };

  /// Debut habituel d'une cle, pour reperer une cle collee au mauvais endroit.
  String? get keyPrefix => switch (this) {
        AiProvider.gemini || AiProvider.custom => 'AIza',
        AiProvider.openai => 'sk-',
        AiProvider.claude => 'sk-ant-',
        AiProvider.openrouter => 'sk-or-',
        AiProvider.groq => 'gsk_',
        AiProvider.grok => 'xai-',
        AiProvider.deepseek => 'sk-',
        AiProvider.qwen => 'sk-',
        AiProvider.mistral || AiProvider.mock => null,
      };

  /// Pastille de couleur (rangs en pastels), toujours la meme par fournisseur.
  Color get tint => switch (this) {
        AiProvider.gemini || AiProvider.custom => AppTheme.blue,
        AiProvider.openai => AppTheme.mint,
        AiProvider.claude => AppTheme.amber,
        AiProvider.openrouter => AppTheme.violet,
        AiProvider.groq => AppTheme.pink,
        AiProvider.mistral => AppTheme.amber,
        AiProvider.grok => AppTheme.blue,
        AiProvider.deepseek => AppTheme.violet,
        AiProvider.qwen => AppTheme.mint,
        AiProvider.mock => Colors.grey,
      };

  /// Fournisseur reconnu par le debut de la cle, quand c'est sans ambiguite.
  static AiProvider? guessFromKey(String key) {
    final k = key.trim();
    if (k.startsWith('AIza')) return AiProvider.gemini;
    if (k.startsWith('sk-ant-')) return AiProvider.claude;
    if (k.startsWith('sk-or-')) return AiProvider.openrouter;
    if (k.startsWith('gsk_')) return AiProvider.groq;
    if (k.startsWith('xai-')) return AiProvider.grok;
    return null;
  }
}
