import 'dart:io';
import 'dart:async';
import 'package:cardex/core/database/car_capture.dart';
import 'package:cardex/core/repositories/collection_repository.dart';
import 'package:cardex/core/services/thumbnail_service.dart';

import 'package:cardex/core/database/app_database.dart';
import 'package:cardex/core/database/database_provider.dart';
import 'package:cardex/core/models/car_recognition_result.dart';
import 'package:cardex/core/services/storage_providers.dart';
import 'package:cardex/features/validation/validation_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  final String root;
  _FakePathProvider(this.root);

  @override
  Future<String?> getTemporaryPath() async => root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root;
}

/// PNG 1x1 valide : l'ecran decode l'image des initState.
const _png = <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0xF8,
  0xCF,
  0xC0,
  0x00,
  0x00,
  0x03,
  0x01,
  0x01,
  0x00,
  0x18,
  0xDD,
  0x8D,
  0xB0,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
];

class _ControlledSaveRepository extends CollectionRepository {
  final gate = Completer<void>();
  final saved = Completer<void>();
  _ControlledSaveRepository(super.db);
  @override
  Future<CarCapture> addCapture(
      {required String brand,
      required String model,
      required String imagePath,
      required double confidence,
      required String recognitionProvider,
      required bool manuallyVerified,
      double? latitude,
      double? longitude,
      String? locationName}) async {
    await gate.future;
    final capture = await super.addCapture(
        brand: brand,
        model: model,
        imagePath: imagePath,
        confidence: confidence,
        recognitionProvider: recognitionProvider,
        manuallyVerified: manuallyVerified,
        latitude: latitude,
        longitude: longitude,
        locationName: locationName);
    saved.complete();
    return capture;
  }
}

void main() {
  late Directory dir;
  late AppDatabase db;
  late SharedPreferences prefs;
  late File photo;
  late _ControlledSaveRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    dir = await Directory.systemTemp.createTemp('cardex_guard');
    PathProviderPlatform.instance = _FakePathProvider(dir.path);
    db = openTestDatabase();
    repo = _ControlledSaveRepository(db);
    photo = File(p.join(dir.path, 'photo.png'));
    await photo.writeAsBytes(_png);
  });

  tearDown(() async {
    await ThumbnailService.clear();
    await db.close();
    await for (final entry in dir.list(recursive: true)) {
      if (entry is File) await entry.delete();
    }
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  testWidgets(
      'le bouton d enregistrement se verrouille au premier appui (regression M12)',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            collectionRepositoryProvider.overrideWithValue(repo),
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: MaterialApp(
            home: ValidationScreen(
              imageFile: photo,
              recognitionResult: CarRecognitionResult.success(
                CarPrediction(brand: 'Porsche', model: '911', confidence: 0.95),
              ),
              isSimulation: false,
              isGpsEnabled: false,
            ),
          ),
        ),
      );
    });
    await tester.pump();

    final saveButton =
        find.widgetWithText(ElevatedButton, 'Ajouter à ma bibliothèque');
    expect(saveButton, findsOneWidget);
    expect(
      tester.widget<ElevatedButton>(saveButton).onPressed,
      isNotNull,
      reason: 'le bouton doit etre actif avant tout appui',
    );

    await tester.ensureVisible(saveButton);
    await tester.runAsync(() async {
      tester.widget<ElevatedButton>(saveButton).onPressed!();
    });
    await tester.pump();

    // L'enregistrement est en cours : le bouton n'accepte plus rien, donc un
    // second appui ne peut pas creer une deuxieme capture. C'est exactement ce
    // qui manquait -- l'ecriture enchaine plusieurs await sans aucune garde.
    final busyButton = find.byType(ElevatedButton);
    expect(
      tester.widget<ElevatedButton>(busyButton.first).onPressed,
      isNull,
      reason: 'le bouton doit etre desactive pendant l enregistrement',
    );
    expect(
      find.descendant(
          of: busyButton.first,
          matching: find.byType(CircularProgressIndicator)),
      findsOneWidget,
      reason: 'l utilisateur doit voir que l enregistrement est en cours',
    );
    repo.gate.complete();
    await tester.runAsync(() async {
      await repo.saved.future.timeout(const Duration(seconds: 5));
    });
    await tester.pumpWidget(const SizedBox.shrink());
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    await tester.runAsync(() async {
      await ThumbnailService.clear();
    });
    await tester.pump();
  });
}
