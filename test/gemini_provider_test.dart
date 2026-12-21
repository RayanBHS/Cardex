import 'dart:convert';
import 'dart:io';

import 'package:cardex/core/services/ai_recognition/gemini_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory dir;
  late File photo;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('gemini');
    photo = File(p.join(dir.path, 'voiture.jpg'));
    // Un JPEG minimal : seul l'en-tete compte pour le sniffing du type MIME.
    await photo.writeAsBytes([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46]);
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  String successBody() => jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': '{"brand":"Porsche","model":"911","confidence":0.93}'}
              ]
            }
          }
        ]
      });

  test('la cle API voyage en en-tete, jamais dans l URL (regression M7)', () async {
    final urls = <Uri>[];
    final headers = <Map<String, String>>[];

    final provider = GeminiProvider(
      client: MockClient((request) async {
        urls.add(request.url);
        headers.add(request.headers);
        return http.Response(successBody(), 200);
      }),
    );

    await provider.recognize(photo, 'CLE-SECRETE', 'gemini-3.8-flash');

    expect(urls, hasLength(1));
    expect(urls.single.toString(), isNot(contains('CLE-SECRETE')));
    expect(urls.single.queryParameters, isEmpty);
    expect(headers.single['x-goog-api-key'], 'CLE-SECRETE');
  });

  test('une cle refusee n est pas retentee sur les autres modeles (regression M7)',
      () async {
    var calls = 0;

    final provider = GeminiProvider(
      client: MockClient((request) async {
        calls++;
        return http.Response('{"error":{"message":"API key not valid"}}', 401);
      }),
    );

    final result = await provider.recognize(photo, 'MAUVAISE', 'gemini-3.8-flash');

    expect(calls, 1,
        reason: 'renvoyer l image six fois sur une cle refusee ne sert a rien');
    expect(result.success, isFalse);
    expect(result.errorMessage, contains('Clé API'));
    expect(result.errorMessage, isNot(contains('API key not valid')));
  });

  test('un quota depasse n est pas retente non plus', () async {
    var calls = 0;
    final provider = GeminiProvider(
      client: MockClient((request) async {
        calls++;
        return http.Response('{}', 429);
      }),
    );

    final result = await provider.recognize(photo, 'CLE', 'gemini-3.8-flash');

    expect(calls, 1);
    expect(result.errorMessage, contains('Quota'));
  });

  test('un modele introuvable bascule bien sur le candidat suivant', () async {
    var calls = 0;
    final provider = GeminiProvider(
      client: MockClient((request) async {
        calls++;
        if (calls == 1) return http.Response('{"error":"not found"}', 404);
        return http.Response(successBody(), 200);
      }),
    );

    final result = await provider.recognize(photo, 'CLE', 'modele-inexistant');

    expect(calls, 2, reason: 'le repli doit servir exactement dans ce cas');
    expect(result.success, isTrue);
    expect(result.prediction!.brand, 'Porsche');
  });

  test('une panne reseau ne declenche pas six tentatives', () async {
    var calls = 0;
    final provider = GeminiProvider(
      client: MockClient((request) async {
        calls++;
        throw const SocketException('reseau coupe');
      }),
    );

    final result = await provider.recognize(photo, 'CLE', 'gemini-3.8-flash');

    expect(calls, 1);
    expect(result.success, isFalse);
    expect(result.errorMessage, contains('Internet'));
  });
}
