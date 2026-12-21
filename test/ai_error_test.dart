import 'dart:async';
import 'dart:io';

import 'package:cardex/core/services/ai_recognition/ai_error.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AiError.fromResponse', () {
    test('ne laisse jamais fuiter le corps de la reponse', () {
      const body = '{"error":{"message":"clef sk-abcdef refusee",'
          '"url":"https://api.exemple.com/v1/chat?key=secret"}}';

      for (final code in [400, 401, 403, 404, 413, 429, 500, 418]) {
        final message = AiError.fromResponse(code, body, provider: 'Test');
        expect(message, isNot(contains('sk-abcdef')),
            reason: 'code $code ne doit pas exposer la cle');
        expect(message, isNot(contains('https://')),
            reason: 'code $code ne doit pas exposer l URL appelee');
        expect(message, isNot(contains('{')),
            reason: 'code $code ne doit pas exposer de JSON brut');
      }
    });

    test('distingue les causes que l utilisateur peut corriger', () {
      expect(AiError.fromResponse(401, ''), contains('Clé API'));
      expect(AiError.fromResponse(403, ''), contains('Clé API'));
      expect(AiError.fromResponse(404, ''), contains('Modèle introuvable'));
      expect(AiError.fromResponse(429, ''), contains('Quota'));
      expect(AiError.fromResponse(413, ''), contains('volumineuse'));
      expect(AiError.fromResponse(400, ''), contains('images'));
    });

    test('regroupe les erreurs serveur', () {
      for (final code in [500, 502, 503, 504]) {
        expect(AiError.fromResponse(code, ''), contains('indisponible'));
      }
    });

    test('mentionne le fournisseur quand il est fourni', () {
      expect(AiError.fromResponse(401, '', provider: 'Claude'), contains('Claude'));
      expect(AiError.fromResponse(401, ''), isNot(contains('(')));
    });
  });

  group('AiError.fromException', () {
    test('nomme le depassement de delai', () {
      final message = AiError.fromException(TimeoutException('x'));
      expect(message, contains('à temps'));
      expect(message, isNot(contains('TimeoutException')));
    });

    test('nomme la perte de connexion', () {
      final message = AiError.fromException(const SocketException('echec'));
      expect(message, contains('Internet'));
      expect(message, isNot(contains('SocketException')));
    });

    test('nomme une reponse non exploitable', () {
      final message = AiError.fromException(const FormatException('bad json'));
      expect(message, contains('JSON valide'));
    });

    test('reste generique sur une erreur inattendue', () {
      final message = AiError.fromException(StateError('interne'));
      expect(message, contains('Erreur lors de l\'analyse'));
      expect(message, isNot(contains('interne')));
    });
  });
}
