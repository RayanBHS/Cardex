import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:cardex/core/services/google_drive_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final failUpload in [false, true]) {
    test('Drive publie seulement une archive complète (échec=$failUpload)',
        () async {
      FlutterSecureStorage.setMockInitialValues(
          {'cloud_token_googleDrive': 'test-token'});
      final dir = await Directory.systemTemp.createTemp('cardex_cloud_test');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/backup.zip');
      await file.writeAsBytes([80, 75, 3, 4, 1, 2, 3]);
      bool renamed = false, deleted = false;
      final result = await http.runWithClient(
          () => GoogleDriveProvider.uploadBackupArchive(file),
          () => MockClient((request) async {
                expect(request.headers['Authorization'], 'Bearer test-token');
                if (request.method == 'GET') {
                  return http.Response('{"files":[{"id":"folder"}]}', 200);
                }
                if (request.method == 'POST') {
                  expect(
                      (jsonDecode(request.body)
                          as Map<String, dynamic>)['name'],
                      endsWith('.pending'));
                  return http.Response('{"id":"backup"}', 200);
                }
                if (request.method == 'DELETE') {
                  deleted = true;
                  return http.Response('', 204);
                }
                if (request.url.path.contains('/upload/')) {
                  expect(request.bodyBytes, [80, 75, 3, 4, 1, 2, 3]);
                  return http.Response('{}', failUpload ? 500 : 200);
                }
                renamed = true;
                expect(
                    (jsonDecode(request.body) as Map<String, dynamic>)['name'],
                    startsWith('cardex_backup_'));
                return http.Response('{}', 200);
              }));
      expect(result, !failUpload);
      expect(renamed, !failUpload);
      expect(deleted, failUpload);
    });
  }
}
