import 'dart:convert';

import 'package:cardex/core/services/bounded_json_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  const cache = BoundedJsonCache(prefix: 'specs_', maxEntries: 3);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('relit ce qu il a ecrit', () async {
    await cache.write(prefs, 'specs_a', '{"power":"200 ch"}');
    expect(cache.read(prefs, 'specs_a'), '{"power":"200 ch"}');
  });

  test('renvoie null sur une cle absente', () {
    expect(cache.read(prefs, 'specs_inconnue'), isNull);
  });

  test('lit encore une valeur ecrite par une version precedente', () async {
    // Ancien format : la chaine JSON etait stockee telle quelle.
    SharedPreferences.setMockInitialValues({'specs_legacy': '{"power":"150 ch"}'});
    prefs = await SharedPreferences.getInstance();

    expect(cache.read(prefs, 'specs_legacy'), '{"power":"150 ch"}');
  });

  test('evince les entrees les plus anciennes au-dela de la limite (regression M6)',
      () async {
    for (final key in ['a', 'b', 'c', 'd', 'e']) {
      await cache.write(prefs, 'specs_$key', '{"k":"$key"}');
      // Les horodatages sont en millisecondes : espacer pour un ordre stable.
      await Future<void>.delayed(const Duration(milliseconds: 3));
    }

    final restantes = cache.keys(prefs).toSet();
    expect(restantes, hasLength(3),
        reason: 'le cache ne doit jamais depasser sa limite');
    expect(restantes, {'specs_c', 'specs_d', 'specs_e'});
    expect(cache.read(prefs, 'specs_a'), isNull);
  });

  test('ne touche pas aux cles des autres caches', () async {
    await prefs.setString('pref_theme_mode', 'dark');
    await prefs.setString('brand_summary_bmw', 'texte');

    for (final key in ['a', 'b', 'c', 'd', 'e']) {
      await cache.write(prefs, 'specs_$key', '{}');
    }

    expect(prefs.getString('pref_theme_mode'), 'dark');
    expect(prefs.getString('brand_summary_bmw'), 'texte');
  });

  test('evince en priorite les entrees sans horodatage connu', () async {
    SharedPreferences.setMockInitialValues({
      'specs_vieille1': '{"raw":1}',
      'specs_vieille2': '{"raw":2}',
    });
    prefs = await SharedPreferences.getInstance();

    await cache.write(prefs, 'specs_neuve1', '{}');
    await Future<void>.delayed(const Duration(milliseconds: 3));
    await cache.write(prefs, 'specs_neuve2', '{}');

    final restantes = cache.keys(prefs).toSet();
    expect(restantes, hasLength(3));
    expect(restantes, contains('specs_neuve1'));
    expect(restantes, contains('specs_neuve2'));
  });

  test('remove et clear', () async {
    await cache.write(prefs, 'specs_a', '{}');
    await cache.write(prefs, 'specs_b', '{}');

    await cache.remove(prefs, 'specs_a');
    expect(cache.read(prefs, 'specs_a'), isNull);
    expect(cache.keys(prefs), hasLength(1));

    expect(await cache.clear(prefs), 1);
    expect(cache.keys(prefs), isEmpty);
  });

  test('l enveloppe reste du JSON valide', () async {
    await cache.write(prefs, 'specs_a', '{"x":1}');
    final raw = prefs.getString('specs_a')!;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    expect(decoded['_cachedAt'], isA<int>());
    expect(decoded['value'], '{"x":1}');
  });
}
