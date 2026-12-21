import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'cloud_sync_service.dart';

/// Provider pour la connexion et la synchronisation avec Google Drive (Google Drive v3 REST API)
class GoogleDriveProvider {
  static const _driveApiBaseUrl = 'https://www.googleapis.com/drive/v3';
  static const _uploadApiBaseUrl = 'https://www.googleapis.com/upload/drive/v3';
  static const _appFolderName = 'CARDEX';

  static const _googleClientId =
      '893527324521-fupag3kaqonevap97bvepr6t8tldirco.apps.googleusercontent.com';

  static final GoogleSignIn _googleSignIn = GoogleSignIn(
    clientId: _googleClientId,
    scopes: [
      'https://www.googleapis.com/auth/drive.file',
      'email',
      'profile',
    ],
  );

  /// Ouvre la page officielle de connexion Google dans le navigateur par défaut de l'OS
  static Future<bool> openGoogleOAuthPage({String? clientId}) async {
    try {
      final id = (clientId != null && clientId.trim().isNotEmpty)
          ? clientId.trim()
          : _googleClientId;
      const scope = 'https://www.googleapis.com/auth/drive.file email profile';
      final url = Uri.parse(
        'https://accounts.google.com/o/oauth2/v2/auth?'
        'response_type=token'
        '&client_id=${Uri.encodeComponent(id)}'
        '&redirect_uri=https://developers.google.com/oauthplayground'
        '&scope=${Uri.encodeComponent(scope)}',
      );
      return await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// Déconnexion du compte Google Sign-In
  static Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    await CloudSyncService.disconnect(CloudProvider.googleDrive);
  }

  /// Valide un jeton d'accès OAuth Google Drive en résolvant le compte associé.
  ///
  /// Ne renvoie un compte — et n'enregistre le jeton — que si Google confirme
  /// l'identité. Un jeton invalide ou expiré renvoie null : aucune connexion
  /// n'est persistée, pour ne jamais afficher un compte connecté qui ne l'est pas.
  static Future<CloudAccountInfo?> authenticateWithToken(String accessToken,
      {String? email, String? name}) async {
    if (accessToken.isEmpty) return null;

    try {
      final response = await http.get(
        Uri.parse('https://www.googleapis.com/oauth2/v2/userinfo'),
        headers: {'Authorization': 'Bearer $accessToken'},
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return null;

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final userEmail = json['email'] as String? ?? email ?? '';
      if (userEmail.isEmpty) return null;

      final info = CloudAccountInfo(
        provider: CloudProvider.googleDrive,
        email: userEmail,
        displayName: json['name'] as String? ?? name ?? 'Compte Google Drive',
        connectedAt: DateTime.now(),
      );

      await CloudSyncService.saveAccountInfo(info);
      await CloudSyncService.setAccessToken(
          CloudProvider.googleDrive, accessToken);
      return info;
    } catch (e) {
      return null;
    }
  }

  /// Recherche ou crée le dossier /CARDEX/ dans le Google Drive de l'utilisateur
  static Future<String?> _getOrCreateAppFolder(String accessToken) async {
    try {
      // 1. Rechercher si le dossier /CARDEX/ existe déjà
      final searchUri = Uri.parse(
        '$_driveApiBaseUrl/files?q=name=\'$_appFolderName\' and mimeType=\'application/vnd.google-apps.folder\' and trashed=false',
      );
      final searchRes = await http.get(
        searchUri,
        headers: {'Authorization': 'Bearer $accessToken'},
      ).timeout(const Duration(seconds: 15));

      if (searchRes.statusCode == 200) {
        final data = jsonDecode(searchRes.body) as Map<String, dynamic>;
        final files = data['files'] as List<dynamic>?;
        if (files != null && files.isNotEmpty) {
          return files.first['id'] as String;
        }
      }

      // 2. Créer le dossier /CARDEX/ s'il n'existe pas
      final createUri = Uri.parse('$_driveApiBaseUrl/files');
      final createRes = await http
          .post(
            createUri,
            headers: {
              'Authorization': 'Bearer $accessToken',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'name': _appFolderName,
              'mimeType': 'application/vnd.google-apps.folder',
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (createRes.statusCode == 200 || createRes.statusCode == 201) {
        final data = jsonDecode(createRes.body) as Map<String, dynamic>;
        return data['id'] as String;
      }
    } catch (_) {}
    return null;
  }

  /// Envoie une archive complète, restaurable via l'import local.
  static Future<bool> uploadBackupArchive(File archive) async {
    String? token;
    String? id;
    bool completed = false;
    final client = http.Client();
    try {
      token = await CloudSyncService.getAccessToken(CloudProvider.googleDrive);
      if (token == null || token.isEmpty) return false;
      final folderId = await _getOrCreateAppFolder(token);
      if (folderId == null) return false;
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final metadata = await client
          .post(Uri.parse('$_driveApiBaseUrl/files'),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json'
              },
              body: jsonEncode({
                'name': 'upload_$stamp.pending',
                'parents': [folderId],
                'mimeType': 'application/zip'
              }))
          .timeout(const Duration(seconds: 30));
      if (metadata.statusCode != 200 && metadata.statusCode != 201) {
        return false;
      }
      id = (jsonDecode(metadata.body) as Map<String, dynamic>)['id'] as String;
      final request = http.StreamedRequest(
          'PATCH', Uri.parse('$_uploadApiBaseUrl/files/$id?uploadType=media'));
      request.headers.addAll({
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/zip'
      });
      request.contentLength = await archive.length();
      final responses = await Future.wait<Object?>([
        client.send(request),
        (() async {
          await request.sink.addStream(archive.openRead());
          await request.sink.close();
        })(),
      ], eagerError: true)
          .timeout(const Duration(minutes: 5));
      final response = responses.first as http.StreamedResponse;
      await response.stream.drain<void>().timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) return false;
      final published = await client
          .patch(Uri.parse('$_driveApiBaseUrl/files/$id'),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json'
              },
              body: jsonEncode({'name': 'cardex_backup_$stamp.zip'}))
          .timeout(const Duration(seconds: 30));
      completed = published.statusCode == 200;
      return completed;
    } catch (_) {
      return false;
    } finally {
      client.close();
      if (!completed && id != null && token != null) {
        try {
          await http.delete(Uri.parse('$_driveApiBaseUrl/files/$id'), headers: {
            'Authorization': 'Bearer $token'
          }).timeout(const Duration(seconds: 10));
        } catch (_) {}
      }
    }
  }

  /// Restaure les sauvegardes depuis Google Drive
  static Future<List<Map<String, dynamic>>> listBackups() async {
    final token =
        await CloudSyncService.getAccessToken(CloudProvider.googleDrive);
    if (token == null) throw const FormatException('Connectez Google Drive');
    final folder = await _getOrCreateAppFolder(token);
    if (folder == null) throw const FormatException('Dossier inaccessible');
    final uri = Uri.parse('$_driveApiBaseUrl/files').replace(queryParameters: {
      'q':
          "'$folder' in parents and name contains 'cardex_backup' and trashed=false",
      'orderBy': 'createdTime desc',
      'pageSize': '100',
      'fields': 'files(id,name,createdTime,size)',
    });
    final response = await http.get(uri, headers: {
      'Authorization': 'Bearer $token'
    }).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw const FormatException('Drive inaccessible');
    }
    return ((jsonDecode(response.body) as Map<String, dynamic>)['files']
            as List<dynamic>)
        .cast<Map<String, dynamic>>();
  }

  static Future<File?> fetchLatestBackupArchive({String? backupId}) async {
    final client = http.Client();
    File? target;
    try {
      final token =
          await CloudSyncService.getAccessToken(CloudProvider.googleDrive);
      if (token == null || token.isEmpty) return null;
      final backups = await listBackups();
      final selected = backupId == null
          ? (backups.isEmpty ? null : backups.first)
          : backups.where((b) => b['id'] == backupId).firstOrNull;
      if (selected == null) return null;
      final request = http.Request('GET',
          Uri.parse('$_driveApiBaseUrl/files/${selected['id']}?alt=media'));
      request.headers['Authorization'] = 'Bearer $token';
      final response =
          await client.send(request).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) return null;
      final dir = await getTemporaryDirectory();
      target = File(
          '${dir.path}/cardex_download_${DateTime.now().microsecondsSinceEpoch}.backup');
      await response.stream
          .pipe(target.openWrite())
          .timeout(const Duration(minutes: 5));
      return target;
    } catch (_) {
      if (target != null) {
        try {
          if (await target.exists()) await target.delete();
        } catch (_) {}
      }
      return null;
    } finally {
      client.close();
    }
  }
}
