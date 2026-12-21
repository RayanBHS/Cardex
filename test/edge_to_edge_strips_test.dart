import 'package:cardex/core/database/car_capture.dart';
import 'package:cardex/core/database/car_model.dart';
import 'package:cardex/core/database/database_provider.dart';
import 'package:cardex/core/repositories/collection_repository.dart';
import 'package:cardex/core/services/car_specs_service.dart';
import 'package:cardex/features/collection/collection_detail_screen.dart';
import 'package:cardex/features/map/map_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_database.dart';

/// Bandes horizontales défilantes.
///
/// Elles étaient tranchées net à la marge de leur parent au lieu d'aller
/// jusqu'au bord de l'écran. La marge appartient désormais au défilement
/// lui-même : ces tests vérifient que la bande occupe toute la largeur, et
/// qu'elle garde son retrait visuel au repos.
CarCapture _capture(String brand, String model, double lat) {
  final carModel = CarModel(id: brand.hashCode.abs())
    ..uniqueKey = '${brand}_$model'.toLowerCase()
    ..brand = brand
    ..model = model;

  return CarCapture(id: brand.hashCode.abs(), carModel: carModel)
    ..imagePath = '/photo.jpg'
    ..date = DateTime(2026, 1, 1)
    ..latitude = lat
    ..longitude = 2.35
    ..confidence = 0.9
    ..recognitionProvider = 'mock'
    ..manuallyVerified = false;
}

void main() {
  testWidgets('la bande de filtres de la carte va jusqu aux bords',
      (tester) async {
    // Assez de marques pour que la bande deborde largement de l'ecran.
    final captures = <CarCapture>[
      for (final marque in [
        'Audi',
        'BMW',
        'Bentley',
        'Chevrolet',
        'Citroen',
        'Dacia',
        'Ferrari',
        'Ford',
        'Honda',
        'Jaguar',
        'Lamborghini',
        'Mazda',
      ])
        _capture(marque, 'Modele', 48.0 + marque.length),
    ];

    // La carte tente de telecharger ses tuiles : en test la requete echoue et
    // flutter_map le signale pour chacune. Rien a voir avec ce qu'on mesure.
    final journal = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {};

    await tester.pumpWidget(ProviderScope(
      overrides: [
        mapCapturesProvider.overrideWith((ref) async => captures),
      ],
      child: const MaterialApp(home: MapScreen()),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    debugPrint = journal;

    final camera = MapCamera.of(tester.element(find.byType(MarkerLayer).first));
    for (final capture in captures) {
      expect(
          camera.visibleBounds
              .contains(LatLng(capture.latitude!, capture.longitude!)),
          isTrue,
          reason: 'La carte doit cadrer toutes les voitures dès son ouverture');
    }

    final largeurEcran =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;

    final bande = find.descendant(
      of: find.byType(MapScreen),
      matching: find.byWidgetPredicate(
        (w) => w is ListView && w.scrollDirection == Axis.horizontal,
      ),
    );
    expect(bande, findsOneWidget);

    expect(
      tester.getSize(bande).width,
      largeurEcran,
      reason: 'la bande doit occuper toute la largeur, sinon elle est '
          'tranchee net avant le bord de l ecran',
    );

    // Au repos, la premiere pastille garde son retrait de 16.
    expect(tester.getTopLeft(find.text('Toutes')).dx, greaterThan(16));
    expect(tester.getTopLeft(find.text('Toutes')).dx, lessThan(48));

    // Et la bande deborde bien : la derniere marque n'est pas encore visible.
    expect(find.text('Mazda'), findsNothing);
  });

  testWidgets('la fiche vehicule tient toujours dans sa largeur',
      (tester) async {
    // Le volet de la fiche ne pose plus sa marge lui-meme : chaque section la
    // porte. Ce test verifie qu'aucune ne deborde ni ne casse a l'ouverture.
    // Fiche technique deja en cache : la bande de variantes est donc rendue.
    SharedPreferences.setMockInitialValues({
      CarSpecsService.cacheKeyFor('Koenigsegg', 'Jesko'):
          '{"variants":[{"name":"Jesko Absolut","release_year":"2020",'
              '"description":""},{"name":"Jesko Attack","release_year":"2021",'
              '"description":""}]}',
    });
    final db = openTestDatabase();
    addTearDown(db.close);
    final repo = CollectionRepository(db);
    await repo.addCapture(
      brand: 'Koenigsegg',
      model: 'Jesko',
      imagePath: '/photo.jpg',
      confidence: 0.97,
      recognitionProvider: 'mock',
      manuallyVerified: false,
    );
    final captures = await repo.getAllCaptures();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
      ],
      child: MaterialApp(
        home: CollectionDetailScreen(
          captures: captures,
          initialIndex: 0,
          heroTagPrefix: 'test_',
        ),
      ),
    ));
    await tester.pump();

    expect(find.text('Jesko'), findsWidgets);

    // Le volet s'ouvre a 18% : il faut le deplier pour atteindre l'onglet
    // fiche technique et sa bande de variantes.
    // pumpAndSettle ne convient pas : un indicateur de chargement tourne en
    // continu et l'ecran ne se stabilise jamais.
    await tester.dragFrom(const Offset(400, 500), const Offset(0, -450));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }

    final largeurEcran =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;
    final bande = find.descendant(
      of: find.byType(CollectionDetailScreen),
      matching: find.byWidgetPredicate(
        (w) => w is ListView && w.scrollDirection == Axis.horizontal,
      ),
    );

    expect(bande, findsOneWidget,
        reason: 'la bande de variantes doit etre rendue');
    expect(
      tester.getSize(bande).width,
      largeurEcran,
      reason: 'la bande de variantes doit aller jusqu au bord du volet',
    );
  });
}
