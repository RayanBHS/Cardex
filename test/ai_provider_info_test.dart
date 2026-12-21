import 'package:cardex/core/models/ai_provider.dart';
import 'package:cardex/core/models/ai_provider_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reconnait le fournisseur au debut de la cle', () {
    expect(AiProviderInfo.guessFromKey('AIzaSyB-abc'), AiProvider.gemini);
    expect(AiProviderInfo.guessFromKey('sk-ant-api03-x'), AiProvider.claude);
    expect(AiProviderInfo.guessFromKey('sk-or-v1-x'), AiProvider.openrouter);
    expect(AiProviderInfo.guessFromKey('gsk_x'), AiProvider.groq);
    expect(AiProviderInfo.guessFromKey(' xai-x '), AiProvider.grok);
  });

  test('ne devine pas une cle ambigue', () {
    // « sk- » sert a OpenAI, DeepSeek et Qwen.
    expect(AiProviderInfo.guessFromKey('sk-proj-x'), isNull);
    expect(AiProviderInfo.guessFromKey(''), isNull);
  });

  test('la liste propose chaque fournisseur reel une seule fois', () {
    final listed = AiProviderInfo.listed;
    expect(listed, isNot(contains(AiProvider.mock)));
    expect(listed, isNot(contains(AiProvider.custom)));
    expect(listed.first, AiProvider.gemini);
    for (final p in listed) {
      expect(p.keyUrl, isNotNull, reason: '${p.name} doit dire ou obtenir sa cle');
    }
  });
}
