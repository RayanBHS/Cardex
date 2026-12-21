import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/ai_provider.dart';
import '../providers/settings_provider.dart';
import '../services/ai_recognition/car_recognition_provider.dart';
import '../services/ai_recognition/gemini_provider.dart';
import '../services/ai_recognition/mock_provider.dart';
import '../services/ai_recognition/openai_provider.dart';
import '../services/ai_recognition/openai_compatible_provider.dart';
import '../services/ai_recognition/claude_provider.dart';

/// Provider global qui retourne l'instance active du moteur de reconnaissance IA.
/// Change automatiquement lorsque l'utilisateur sélectionne un autre fournisseur dans les paramètres.
final carRecognitionProvider = Provider<CarRecognitionProvider>((ref) {
  final settings = ref.watch(aiSettingsProvider);
  return recognitionEngineFor(settings.provider);
});

/// Moteur d'un fournisseur donne, actif ou non : permet de verifier une cle
/// avant de basculer l'application sur ce fournisseur.
CarRecognitionProvider recognitionEngineFor(AiProvider provider) {
  switch (provider) {
    case AiProvider.mock:
      return MockCarRecognitionProvider();
    case AiProvider.gemini:
      return const GeminiProvider();
    case AiProvider.openai:
      return OpenAiProvider();
    case AiProvider.claude:
      return ClaudeProvider();
    case AiProvider.groq:
      return const OpenAiCompatibleProvider(
        baseUrl: 'https://api.groq.com/openai/v1/chat/completions',
        testUrl: 'https://api.groq.com/openai/v1/models',
      );
    case AiProvider.mistral:
      return const OpenAiCompatibleProvider(
        baseUrl: 'https://api.mistral.ai/v1/chat/completions',
        testUrl: 'https://api.mistral.ai/v1/models',
      );
    case AiProvider.grok:
      return const OpenAiCompatibleProvider(
        baseUrl: 'https://api.x.ai/v1/chat/completions',
        testUrl: 'https://api.x.ai/v1/models',
      );
    case AiProvider.openrouter:
      return const OpenAiCompatibleProvider(
        baseUrl: 'https://openrouter.ai/api/v1/chat/completions',
        testUrl: 'https://openrouter.ai/api/v1/models',
        extraHeaders: {
          'HTTP-Referer': 'https://cardex.app',
          'X-Title': 'CARDEX',
        },
        useJsonResponseFormat: false, // Certains modèles OpenRouter ne le supportent pas
      );
    case AiProvider.deepseek:
      return const OpenAiCompatibleProvider(
        baseUrl: 'https://api.deepseek.com/chat/completions',
        testUrl: 'https://api.deepseek.com/models',
      );
    case AiProvider.qwen:
      return const OpenAiCompatibleProvider(
        baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions',
        testUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1/models',
      );
    case AiProvider.custom:
      return const GeminiProvider();
  }
}
