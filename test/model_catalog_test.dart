import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:cardex/core/models/ai_provider.dart';
import 'package:cardex/core/services/ai_recognition/model_catalog.dart';

void main() {
  test('Gemini : seuls les modeles gemini qui generent du texte', () {
    final body = jsonEncode({
      'models': [
        {'name': 'models/gemini-9-flash', 'supportedGenerationMethods': ['generateContent']},
        {'name': 'models/text-embedding-004', 'supportedGenerationMethods': ['embedContent']},
        {'name': 'models/gemini-embedding-001', 'supportedGenerationMethods': ['generateContent']},
        {'name': 'models/imagen-4', 'supportedGenerationMethods': ['predict']},
      ],
    });
    final ids = ModelCatalog.parse(AiProvider.gemini, body).map((m) => m.id);
    expect(ids, ['gemini-9-flash']);
  });

  test('OpenAI : ecarte audio, images et embeddings', () {
    final body = jsonEncode({
      'data': [
        {'id': 'gpt-9'},
        {'id': 'whisper-1'},
        {'id': 'text-embedding-3-large'},
        {'id': 'dall-e-3'},
        {'id': 'gpt-9-realtime'},
      ],
    });
    expect(ModelCatalog.parse(AiProvider.openai, body).map((m) => m.id), ['gpt-9']);
  });

  test('OpenRouter : uniquement les modeles qui lisent les images', () {
    final body = jsonEncode({
      'data': [
        {'id': 'a/vision', 'architecture': {'input_modalities': ['text', 'image']}},
        {'id': 'b/text', 'architecture': {'input_modalities': ['text']}},
      ],
    });
    final list = ModelCatalog.parse(AiProvider.openrouter, body);
    expect(list.map((m) => m.id), ['a/vision']);
    expect(list.single.vision, isTrue);
  });

  test('Mistral : la vision annoncee passe en tete', () {
    final body = jsonEncode({
      'data': [
        {'id': 'z-text', 'capabilities': {'vision': false}},
        {'id': 'a-vision', 'capabilities': {'vision': true}},
      ],
    });
    final list = ModelCatalog.parse(AiProvider.mistral, body);
    expect(list.map((m) => m.id), ['a-vision', 'z-text']);
    expect(list.last.vision, isFalse);
  });

  test('Claude : en-tetes Anthropic et vision', () async {
    late http.Request seen;
    final client = MockClient((req) async {
      seen = req;
      return http.Response(jsonEncode({'data': [{'id': 'claude-x'}]}), 200);
    });
    final list = await ModelCatalog(client: client).fetch(AiProvider.claude, 'sk-ant-test');
    expect(seen.headers['x-api-key'], 'sk-ant-test');
    expect(seen.headers['anthropic-version'], isNotNull);
    expect(list!.single.vision, isTrue);
  });

  test('Cle refusee : null, l\'ecran garde les suggestions', () async {
    final client = MockClient((_) async => http.Response('{}', 401));
    expect(await ModelCatalog(client: client).fetch(AiProvider.openai, 'sk-bad'), isNull);
    expect(await const ModelCatalog().fetch(AiProvider.mock, 'x'), isNull);
  });
}
