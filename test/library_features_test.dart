import 'dart:io';
import 'package:cardex/main.dart';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cardex/core/database/database_provider.dart';
import 'package:cardex/core/repositories/collection_repository.dart';
import 'package:cardex/core/services/storage_providers.dart';
import 'package:cardex/core/theme/app_theme.dart';
import 'package:cardex/features/gallery/organize_screen.dart';
import 'package:cardex/features/capture/import_queue_screen.dart';
import 'package:cardex/features/settings/settings_screen.dart';
import 'test_database.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('RedHatDisplay')
      ..addFont(rootBundle.load('fonts/RedHatDisplay-Regular.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  test('favoris, tags, album, corbeille et restauration persistent', () async {
    final db = openTestDatabase();
    addTearDown(db.close);
    final repo = CollectionRepository(db);
    final c = await repo.addCapture(
        brand: 'Porsche',
        model: '911',
        imagePath: '/missing.jpg',
        confidence: .9,
        recognitionProvider: 'mock',
        manuallyVerified: true);
    c.favorite = true;
    c.tags = ['salon'];
    c.album = 'Paris';
    await repo.saveOrganization(c);
    expect((await repo.getAllCaptures()).single.tags, ['salon']);
    await repo.moveToTrash(c);
    expect(await repo.getAllCaptures(), isEmpty);
    final restored = (await repo.getLibrary()).single;
    expect(restored.favorite, isTrue);
    expect(restored.album, 'Paris');
    restored.trashed = false;
    await repo.saveOrganization(restored);
    expect(await repo.getAllCaptures(), hasLength(1));
  });
  test('pagination ne répète pas les captures', () async {
    final db = openTestDatabase();
    addTearDown(db.close);
    final repo = CollectionRepository(db);
    for (var i = 0; i < 65; i++) {
      await repo.addCapture(
          brand: 'Porsche',
          model: '$i',
          imagePath: '/missing.jpg',
          confidence: 1,
          recognitionProvider: 'mock',
          manuallyVerified: true);
    }
    final first = await repo.searchCaptures('', limit: 60);
    final next = await repo.searchCaptures('', limit: 60, offset: 60);
    expect(first.length, 60);
    expect(next.length, 5);
    expect({...first.map((c) => c.id), ...next.map((c) => c.id)}.length, 65);
  });
  for (final dark in [true, false]) {
    testWidgets(
        'organisation et import respectent le thème ${dark ? 'sombre' : 'clair'}',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final db = openTestDatabase();
      addTearDown(db.close);
      final key = GlobalKey();
      Future<void> show(Widget screen) async {
        await tester.pumpWidget(ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              sharedPreferencesProvider.overrideWithValue(prefs)
            ],
            child: MaterialApp(
                theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                home: RepaintBoundary(key: key, child: screen))));
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 150));
        });
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await show(const OrganizeScreen());
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory('build/qa');
        await dir.create(recursive: true);
        await File('${dir.path}/organize_${dark ? 'dark' : 'light'}.png')
            .writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
      await tester.tap(find.byIcon(Icons.flag_outlined));
      await tester.pumpAndSettle();
      expect(find.text('À trouver'), findsOneWidget);
      Navigator.of(tester.element(find.text('À trouver'))).pop();
      await tester.pumpAndSettle();
      await show(const ImportQueueScreen());
      expect(find.text('Choisir des photos'), findsOneWidget);
    });
  }
  // Compile aussi le parcours réglages/restauration.
  test('écran réglages disponible', () {
    expect(const SettingsScreen(), isA<Widget>());
    expect(const CardexApp(), isA<Widget>());
  });
}
