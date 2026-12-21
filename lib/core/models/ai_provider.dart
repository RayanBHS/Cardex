/// Informations sur un modèle IA disponible pour un fournisseur donné.
class AiModelInfo {
  final String id;
  final String displayName;
  final bool supportsVision;

  const AiModelInfo(this.id, this.displayName, {this.supportsVision = true});
}

enum AiProvider {
  mock('Simulateur (Local)', 'mock-vision', true),
  gemini('Google Gemini', 'gemini-3.8-flash', true),
  openai('OpenAI GPT', 'gpt-5.6-terra', true),
  claude('Anthropic Claude', 'claude-sonnet-5', true),
  openrouter('OpenRouter', 'google/gemini-3.8-flash', true),
  groq('Groq', 'gpt-oss-120b', true),
  mistral('Mistral AI', 'mistral-medium-latest', true),
  grok('xAI Grok', 'grok-4.6', true),
  deepseek('DeepSeek', 'deepseek-v4-flash', true),
  qwen('Qwen VL', 'qwen3.8-max', true),
  custom('Clé API personnalisée', 'gemini-3.8-flash', true);

  final String displayName;
  final String defaultModel;
  final bool isSupportedV1; // Activé pour tous les fournisseurs dans les paramètres

  const AiProvider(this.displayName, this.defaultModel, this.isSupportedV1);

  static AiProvider fromString(String name) {
    return AiProvider.values.firstWhere(
      (e) => e.name == name.toLowerCase(),
      orElse: () => AiProvider.mock,
    );
  }

  /// Modèles suggérés pour ce fournisseur, avec indication du support vision.
  List<AiModelInfo> get availableModels {
    switch (this) {
      case AiProvider.mock:
        return const [
          AiModelInfo('mock-vision', 'Simulateur (hors-ligne)'),
        ];

      case AiProvider.gemini:
        return const [
          AiModelInfo('gemini-3.8-flash', 'Gemini 3.8 Flash'),
          AiModelInfo('gemini-3.7-flash', 'Gemini 3.7 Flash'),
          AiModelInfo('gemini-3.6-flash', 'Gemini 3.6 Flash'),
          AiModelInfo('gemini-3.8-flash-lite', 'Gemini 3.8 Flash Lite', supportsVision: false),
        ];

      case AiProvider.openai:
        return const [
          AiModelInfo('gpt-5.6-terra', 'GPT-5.6 Terra'),
          AiModelInfo('gpt-5.6-sol', 'GPT-5.6 Sol'),
          AiModelInfo('gpt-5.6-luna', 'GPT-5.6 Luna'),
        ];

      case AiProvider.claude:
        return const [
          AiModelInfo('claude-sonnet-5', 'Claude Sonnet 5'),
          AiModelInfo('claude-fable-5-1', 'Claude Fable 5.1'),
          AiModelInfo('claude-opus-5', 'Claude Opus 5'),
          AiModelInfo('claude-haiku-4-5', 'Claude Haiku 4.5'),
        ];

      case AiProvider.groq:
        return const [
          AiModelInfo('gpt-oss-120b', 'GPT-OSS 120B'),
          AiModelInfo('gpt-oss-20b', 'GPT-OSS 20B'),
          AiModelInfo('qwen3-vl-32b-instruct', 'Qwen3 VL 32B (Vision)'),
        ];

      case AiProvider.mistral:
        return const [
          AiModelInfo('mistral-medium-latest', 'Mistral Medium 3.5'),
          AiModelInfo('mistral-large-latest', 'Mistral Large 3'),
          AiModelInfo('mistral-small-latest', 'Mistral Small 4', supportsVision: false),
        ];

      case AiProvider.grok:
        return const [
          AiModelInfo('grok-4.6', 'Grok 4.6'),
          AiModelInfo('grok-4.5', 'Grok 4.5'),
          AiModelInfo('grok-4.3', 'Grok 4.3'),
          AiModelInfo('grok-4.1-fast', 'Grok 4.1 Fast', supportsVision: false),
        ];

      case AiProvider.openrouter:
        return const [
          AiModelInfo('google/gemini-3.8-flash', 'Gemini 3.8 Flash'),
          AiModelInfo('anthropic/claude-sonnet-5', 'Claude Sonnet 5'),
          AiModelInfo('openai/gpt-5.6-terra', 'GPT-5.6 Terra'),
          AiModelInfo('deepseek/deepseek-v4-flash', 'DeepSeek V4 Flash', supportsVision: false),
        ];

      case AiProvider.deepseek:
        return const [
          AiModelInfo('deepseek-v4-flash-vision-exp', 'DeepSeek V4 Flash Vision'),
          AiModelInfo('deepseek-v4-flash', 'DeepSeek V4 Flash', supportsVision: false),
          AiModelInfo('deepseek-v4-pro', 'DeepSeek V4 Pro', supportsVision: false),
        ];

      case AiProvider.qwen:
        return const [
          AiModelInfo('qwen3.8-max', 'Qwen 3.8 Max'),
          AiModelInfo('qwen3.8-27b', 'Qwen 3.8 27B'),
          AiModelInfo('qwen3-vl-max', 'Qwen3 VL Max'),
          AiModelInfo('qwen3-plus', 'Qwen3 Plus', supportsVision: false),
        ];

      case AiProvider.custom:
        return const [
          AiModelInfo('gemini-3.8-flash', 'Gemini 3.8 Flash'),
        ];
    }
  }

  /// Cherche les informations d'un modèle par son ID.
  /// Retourne null si le modèle n'est pas dans la liste suggérée (modèle personnalisé).
  AiModelInfo? findModel(String modelId) {
    try {
      return availableModels.firstWhere((m) => m.id == modelId);
    } catch (_) {
      return null;
    }
  }
}

class AiSettings {
  final AiProvider provider;
  final String model;
  final bool isConfigured;

  AiSettings({
    required this.provider,
    required this.model,
    required this.isConfigured,
  });

  AiSettings copyWith({
    AiProvider? provider,
    String? model,
    bool? isConfigured,
  }) {
    return AiSettings(
      provider: provider ?? this.provider,
      model: model ?? this.model,
      isConfigured: isConfigured ?? this.isConfigured,
    );
  }
}
