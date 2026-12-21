import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Cache de chaînes JSON borné, stocké dans les préférences.
///
/// Les fiches techniques générées par l'IA et les résumés Wikipédia y étaient
/// écrits sans aucune limite ni date d'expiration. Or les préférences sont
/// **intégralement chargées en mémoire au démarrage** : le cache pesait donc
/// sur le temps de lancement et l'empreinte mémoire, indéfiniment.
///
/// Chaque entrée est enveloppée avec sa date d'écriture, ce qui permet
/// d'évincer les plus anciennes sans index séparé. Une valeur écrite par une
/// version précédente, non enveloppée, reste lisible.
class BoundedJsonCache {
  /// Préfixe commun des clés de ce cache.
  final String prefix;

  /// Nombre maximal d'entrées conservées.
  final int maxEntries;

  const BoundedJsonCache({required this.prefix, this.maxEntries = 150});

  static const _wrapperMarker = '_cachedAt';

  /// Lit une entrée, quelle que soit la version qui l'a écrite.
  String? read(SharedPreferences prefs, String key) {
    final raw = prefs.getString(key);
    if (raw == null) return null;
    return _unwrap(raw);
  }

  /// Écrit une entrée, puis applique la limite de taille.
  Future<void> write(SharedPreferences prefs, String key, String value) async {
    await prefs.setString(
      key,
      jsonEncode({
        _wrapperMarker: DateTime.now().millisecondsSinceEpoch,
        'value': value,
      }),
    );
    await evict(prefs);
  }

  Future<void> remove(SharedPreferences prefs, String key) => prefs.remove(key);

  /// Clés de ce cache actuellement présentes.
  Iterable<String> keys(SharedPreferences prefs) =>
      prefs.getKeys().where((k) => k.startsWith(prefix));

  /// Supprime les entrées les plus anciennes au-delà de [maxEntries].
  ///
  /// Renvoie le nombre d'entrées supprimées.
  Future<int> evict(SharedPreferences prefs) async {
    final existing = keys(prefs).toList();
    if (existing.length <= maxEntries) return 0;

    // Une entrée sans date connue est traitée comme la plus ancienne : elle
    // vient d'une version anterieure et sera regeneree au besoin.
    final dated = <String, int>{};
    for (final key in existing) {
      dated[key] = _writtenAt(prefs.getString(key)) ?? 0;
    }

    existing.sort((a, b) => dated[a]!.compareTo(dated[b]!));

    var removed = 0;
    for (final key in existing.take(existing.length - maxEntries)) {
      await prefs.remove(key);
      removed++;
    }
    return removed;
  }

  /// Vide entièrement ce cache.
  Future<int> clear(SharedPreferences prefs) async {
    final existing = keys(prefs).toList();
    for (final key in existing) {
      await prefs.remove(key);
    }
    return existing.length;
  }

  static String? _unwrap(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> && decoded.containsKey(_wrapperMarker)) {
        return decoded['value'] as String?;
      }
    } catch (_) {
      // Pas du JSON : valeur brute d'une version precedente.
    }
    return raw;
  }

  static int? _writtenAt(String? raw) {
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final at = decoded[_wrapperMarker];
        if (at is int) return at;
      }
    } catch (_) {}
    return null;
  }
}
