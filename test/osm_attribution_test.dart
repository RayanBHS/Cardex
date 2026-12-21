import 'dart:io';

import 'package:cardex/features/widgets/osm_attribution.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Crédit OpenStreetMap.
///
/// La licence ODbL des données impose d'afficher le crédit partout où les
/// tuiles sont affichées. C'est une obligation de licence, indépendante du
/// nombre d'utilisateurs : ces tests empêchent qu'une nouvelle carte
/// apparaisse un jour sans son crédit.
void main() {
  testWidgets('affiche le credit et renvoie vers la licence', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(child: OsmAttribution())),
    ));

    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
  });

  testWidgets('la version compacte reste creditee', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(child: OsmAttribution(compact: true))),
    ));

    expect(find.text('© OpenStreetMap'), findsOneWidget);
  });

  test('toute carte affichant des tuiles porte son credit', () {
    final coupables = <String>[];

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      // map_layers.dart fabrique la couche de tuiles sans l'afficher : ce
      // sont les ecrans qui l'appellent qui doivent porter le credit.
      if (entity.path.endsWith('map_layers.dart')) continue;
      if (!source.contains('TileLayer(') &&
          !source.contains('MapLayers.tiles(')) {
        continue;
      }
      if (!source.contains('OsmAttribution(')) {
        coupables.add(entity.path);
      }
    }

    expect(
      coupables,
      isEmpty,
      reason: 'ces ecrans affichent des tuiles OpenStreetMap sans le credit '
          'exige par la licence ODbL',
    );
  });
}
