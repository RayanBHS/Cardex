import 'package:cardex/core/database/brand_achievements_data.dart';
import 'package:cardex/core/database/car_capture.dart';
import 'package:cardex/core/database/car_model.dart';
import 'package:cardex/core/services/brand_achievement_service.dart';
import 'package:cardex/features/success/success_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tests de rendu de l'ecran Succes.
///
/// `successDataProvider` est surcharge plutot qu'alimente par un vrai Isar :
/// `testWidgets` s'execute sous horloge simulee, ou les futures natives d'Isar
/// n'aboutissent jamais. Le calcul lui-meme est couvert par
/// brand_achievement_service_test.dart ; ce fichier verifie le cablage de
/// l'ecran sur le provider.
void main() {
  CarCapture capture(String brand, String model) {
    return CarCapture()
      ..imagePath = '/p.jpg'
      ..date = DateTime(2026, 1, 1)
      ..confidence = 0.95
      ..recognitionProvider = 'mock'
      ..manuallyVerified = false
      ..carModel = (CarModel()
        ..uniqueKey = '${brand}_$model'.toLowerCase()
        ..brand = brand
        ..model = model);
  }

  Widget wrap(SuccessData data) => ProviderScope(
        overrides: [successDataProvider.overrideWith((ref) => data)],
        child: const MaterialApp(home: SuccessScreen()),
      );

  const empty = SuccessData(captures: [], brandResults: {}, brandUnlockedCount: 0);

  /// Indicateur de chargement, c'est-a-dire indetermine.
  ///
  /// La branche « donnees » affiche elle aussi des CircularProgressIndicator,
  /// mais determines (anneau de progression des succes) : les distinguer par
  /// leur `value` evite de confondre « en cours de calcul » et « calcule ».
  final loadingSpinner = find.byWidgetPredicate(
    (w) => w is CircularProgressIndicator && w.value == null,
  );

  testWidgets('rend la barre de filtres a partir du provider', (tester) async {
    await tester.pumpWidget(wrap(empty));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(loadingSpinner, findsNothing);
    expect(find.text('Tous'), findsOneWidget);
    expect(find.text('Généraux'), findsOneWidget);
    expect(find.text('Marques'), findsOneWidget);
    expect(find.text('Débloqués'), findsOneWidget);
  });

  testWidgets('reste stable avec un succes de marque debloque', (tester) async {
    final defs = kBrandAchievements['Porsche']!;
    final porsche = capture('Porsche', '911 GT3 RS');

    final data = SuccessData(
      captures: [porsche],
      brandResults: {
        'Porsche': [
          BrandAchievementResult(
            definition: defs.first,
            isUnlocked: true,
            unlockedByCapture: porsche,
            unlockedDate: porsche.date,
          ),
          ...defs.skip(1).map(
                (d) => BrandAchievementResult(definition: d, isUnlocked: false),
              ),
        ],
      },
      brandUnlockedCount: 1,
    );

    await tester.pumpWidget(wrap(data));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Tous'), findsOneWidget);
  });

  testWidgets('changer de filtre ne relance pas le chargement (regression M1)',
      (tester) async {
    await tester.pumpWidget(wrap(empty));
    await tester.pump();

    // Un filtre passe par setState. Quand le Future etait construit dans
    // build(), un nouveau Future repartait et l'ecran retombait sur son
    // indicateur de chargement.
    await tester.tap(find.text('Généraux'));
    await tester.pump();

    expect(
      loadingSpinner,
      findsNothing,
      reason: 'un changement de filtre ne doit pas relancer le calcul',
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Marques'));
    await tester.pump();
    expect(loadingSpinner, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
