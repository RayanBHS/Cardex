import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Traduction des échecs d'appel aux APIs de vision en messages actionnables.
///
/// Les providers renvoyaient jusqu'ici `'Erreur API: Code $code\n$body'`, donc
/// du JSON brut affiché tel quel dans l'écran de validation : illisible, et
/// selon le fournisseur ce corps peut contenir l'URL appelée ou des fragments
/// de la requête. Le corps reste consultable, mais seulement dans les journaux
/// de debug.
class AiError {
  AiError._();

  /// Message destiné à l'utilisateur pour une réponse HTTP en échec.
  static String fromResponse(int statusCode, String body, {String? provider}) {
    if (kDebugMode) {
      debugPrint('[$provider] HTTP $statusCode — $body');
    }

    final suffix = provider == null ? '' : ' ($provider)';

    switch (statusCode) {
      case 400:
      case 422:
        return 'Requête refusée$suffix. Ce modèle n\'accepte peut-être pas les '
            'images : vérifiez le modèle sélectionné dans les réglages.';
      case 401:
      case 403:
        return 'Clé API invalide ou refusée$suffix. Vérifiez-la dans les réglages.';
      case 404:
        return 'Modèle introuvable$suffix. Vérifiez le nom du modèle dans les réglages.';
      case 413:
        return 'Image trop volumineuse$suffix pour ce fournisseur.';
      case 429:
        return 'Quota dépassé ou trop de requêtes$suffix. Réessayez dans un moment.';
    }

    if (statusCode >= 500) {
      return 'Le service est momentanément indisponible$suffix. Réessayez plus tard.';
    }

    return 'Erreur $statusCode$suffix lors de l\'analyse.';
  }

  /// Message destiné à l'utilisateur pour une exception levée pendant l'appel.
  static String fromException(Object error, {String? provider}) {
    if (kDebugMode) {
      debugPrint('[$provider] exception — $error');
    }

    final suffix = provider == null ? '' : ' ($provider)';

    if (error is TimeoutException) {
      return 'Le fournisseur n\'a pas répondu à temps$suffix. '
          'Vérifiez votre connexion, puis réessayez.';
    }
    if (error is SocketException || error is HttpException) {
      return 'Connexion impossible$suffix. Vérifiez votre accès à Internet.';
    }
    if (error is FormatException) {
      return 'Réponse illisible$suffix : le modèle n\'a pas renvoyé de JSON valide.';
    }

    return 'Erreur lors de l\'analyse$suffix.';
  }
}
