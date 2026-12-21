import 'package:cardex/core/repositories/settings_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('reset conserve le verrou de migration et efface les préférences',
      () async {
    SharedPreferences.setMockInitialValues({
      'isar_import_done_v1': true,
      'pref_is_onboarding_complete': true,
    });
    final prefs = await SharedPreferences.getInstance();
    const channel =
        MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding
        .instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    await SettingsRepository(prefs, const FlutterSecureStorage()).clearAll();
    expect(prefs.getBool('isar_import_done_v1'), isTrue);
    expect(prefs.containsKey('pref_is_onboarding_complete'), isFalse);
    expect(calls, contains('deleteAll'));
  });
}
