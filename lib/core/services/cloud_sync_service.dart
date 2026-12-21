import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum CloudProvider { googleDrive }

class CloudAccountInfo {
  final CloudProvider provider;
  final String email;
  final String displayName;
  final String? photoUrl;
  final DateTime connectedAt;

  const CloudAccountInfo({
    required this.provider,
    required this.email,
    required this.displayName,
    this.photoUrl,
    required this.connectedAt,
  });

  Map<String, dynamic> toJson() => {
        'provider': provider.name,
        'email': email,
        'displayName': displayName,
        'photoUrl': photoUrl,
        'connectedAt': connectedAt.toIso8601String(),
      };

  /// Désérialise un compte, ou null si le fournisseur enregistré n'existe plus.
  ///
  /// L'ancienne version repliait tout fournisseur inconnu sur googleDrive : un
  /// compte OneDrive laissé par une installation précédente serait affiché
  /// comme un compte Google. Mieux vaut l'ignorer.
  static CloudAccountInfo? tryFromJson(Map<String, dynamic> json) {
    final name = json['provider'];
    CloudProvider? provider;
    for (final candidate in CloudProvider.values) {
      if (candidate.name == name) provider = candidate;
    }
    if (provider == null) return null;

    return CloudAccountInfo(
      provider: provider,
      email: json['email'] as String? ?? '',
      displayName: json['displayName'] as String? ?? 'Utilisateur',
      photoUrl: json['photoUrl'] as String?,
      connectedAt: DateTime.tryParse(json['connectedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

/// Service global de gestion de la synchronisation et des comptes Cloud (Google Drive & OneDrive)
class CloudSyncService {
  static const _storage = FlutterSecureStorage();
  static const _googleAccountKey = 'cloud_account_google_drive';

  static String _accountKeyFor(CloudProvider provider) => _googleAccountKey;

  /// Vérifie si un service cloud est connecté
  static Future<bool> isConnected(CloudProvider provider) async {
    final info = await getAccountInfo(provider);
    return info != null;
  }

  /// Récupère les informations du compte cloud connecté
  static Future<CloudAccountInfo?> getAccountInfo(CloudProvider provider) async {
    final key = _accountKeyFor(provider);
    final jsonStr = await _storage.read(key: key);
    if (jsonStr == null || jsonStr.isEmpty) return null;
    try {
      final json = jsonDecode(jsonStr) as Map<String, dynamic>;
      final info = CloudAccountInfo.tryFromJson(json);
      // Un compte enregistre pour un autre fournisseur que celui demande est
      // un residu : on ne le fait pas passer pour celui-ci.
      if (info == null || info.provider != provider) return null;
      return info;
    } catch (_) {
      return null;
    }
  }

  /// Enregistre les informations d'un compte connecté
  static Future<void> saveAccountInfo(CloudAccountInfo info) async {
    final key = _accountKeyFor(info.provider);
    final jsonStr = jsonEncode(info.toJson());
    await _storage.write(key: key, value: jsonStr);
  }

  /// Déconnecte un compte cloud
  static Future<void> disconnect(CloudProvider provider) async {
    final key = _accountKeyFor(provider);
    await _storage.delete(key: key);
    // Supprimer également les tokens d'accès associés
    final tokenKey = 'cloud_token_${provider.name}';
    await _storage.delete(key: tokenKey);
  }

  /// Stocke un jeton d'accès OAuth
  static Future<void> setAccessToken(CloudProvider provider, String token) async {
    await _storage.write(key: 'cloud_token_${provider.name}', value: token);
  }

  /// Récupère le jeton d'accès OAuth
  static Future<String?> getAccessToken(CloudProvider provider) async {
    return _storage.read(key: 'cloud_token_${provider.name}');
  }

}
