// Donnees chargees par la fiche marque : description, modeles, succes.
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/database/brand_reference_data.dart';
import '../../core/database/brands_database.dart';
import '../../core/database/car_model.dart';
import '../../core/repositories/collection_repository.dart';
import '../../core/services/bounded_json_cache.dart';
import '../../core/services/brand_achievement_service.dart';
import '../../core/services/storage_providers.dart';

/// Récupère la description réelle d'une marque depuis l'API Wikipédia (avec priorité aux termes automobiles)
Future<String> _fetchWikipediaSummary(
    String brandName, http.Client client) async {
  final cleanName = brandName.trim();

  // Priorité absolue aux suffixes liés à l'automobile pour éviter les homonymies (ex. Jaguar l'animal)
  final List<String> titlesToTry = [
    '$cleanName (automobile)',
    '$cleanName (constructeur)',
    '$cleanName (constructeur automobile)',
    '$cleanName (entreprise)',
    cleanName,
  ];

  for (final title in titlesToTry) {
    try {
      final encodedTitle = Uri.encodeComponent(title.replaceAll(' ', '_'));
      final url = Uri.parse(
          'https://fr.wikipedia.org/api/rest_v1/page/summary/$encodedTitle');
      final response = await client.get(
        url,
        headers: const {
          // La politique de Wikimedia demande un agent identifiable ;
          // l'ancien annoncait une adresse de contact inexistante.
          'User-Agent': 'CARDEX/1.0 (application de collection automobile)',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final String? extract = data['extract'] as String?;
        final String? type = data['type'] as String?;

        if (extract != null && extract.isNotEmpty && type != 'disambiguation') {
          return extract;
        }
      }
    } catch (_) {}
  }

  // Tenter l'anglais avec les mêmes filtres si rien de trouvé en français
  final List<String> enTitlesToTry = [
    '$cleanName (car)',
    '$cleanName (automobile)',
    '$cleanName (company)',
    cleanName,
  ];

  for (final title in enTitlesToTry) {
    try {
      final encodedTitle = Uri.encodeComponent(title.replaceAll(' ', '_'));
      final url = Uri.parse(
          'https://en.wikipedia.org/api/rest_v1/page/summary/$encodedTitle');
      final response = await client.get(
        url,
        headers: const {
          'User-Agent': 'CARDEX/1.0 (application de collection automobile)',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final String? extract = data['extract'] as String?;
        if (extract != null && extract.isNotEmpty) {
          return extract;
        }
      }
    } catch (_) {}
  }

  return '';
}

/// Provider pour charger la description d'une marque (avec cache local et Wikipédia ciblé)
/// Les resumes Wikipedia s'accumulaient eux aussi sans limite dans les
/// preferences. Une marque de la collection tient largement dans 100 entrees.
const _brandSummaryCache =
    BoundedJsonCache(prefix: 'brand_summary_', maxEntries: 100);

/// Description d'une marque, avec sa provenance.
///
/// La provenance compte : la licence CC BY-SA n'oblige a crediter Wikipedia
/// que pour les textes qui en viennent. Les descriptions redigees a la main et
/// le repli local ne doivent pas porter cette mention.
class BrandDescription {
  final String text;
  final bool fromWikipedia;

  const BrandDescription(this.text, {this.fromWikipedia = false});
}

final brandSummaryProvider = StreamProvider.family
    .autoDispose<BrandDescription, String>((ref, brandName) async* {
  final clean = brandName.toLowerCase().trim();
  final curated = kCuratedDescriptions[clean];
  if (curated != null) {
    yield BrandDescription(curated);
    return;
  }
  final prefs = ref.watch(sharedPreferencesProvider);
  final key = 'brand_summary_$clean';
  final cached = _brandSummaryCache.read(prefs, key);
  if (cached != null && cached.isNotEmpty) {
    yield BrandDescription(cached, fromWikipedia: true);
    return;
  }
  final matches = kAllBrands.where((b) => b.name.toLowerCase() == clean);
  final country = matches.isEmpty ? null : matches.first.countryName;
  yield BrandDescription(country == null || country == 'Autre'
      ? '$brandName · Constructeur automobile'
      : '$brandName · $country');
  final client = http.Client();
  bool disposed = false;
  ref.onDispose(() {
    disposed = true;
    client.close();
  });
  try {
    final summary = await _fetchWikipediaSummary(brandName, client)
        .timeout(const Duration(seconds: 12), onTimeout: () => '');
    if (!disposed && summary.isNotEmpty) {
      await _brandSummaryCache.write(prefs, key, summary);
      yield BrandDescription(summary, fromWikipedia: true);
    }
  } finally {
    client.close();
  }
});

/// Provider pour charger les modèles d'une marque donnée réactivement
final brandModelsProvider = FutureProvider.family
    .autoDispose<List<CarModel>, String>((ref, brand) async {
  final repo = ref.watch(collectionRepositoryProvider);
  return repo.getModelsForBrand(brand);
});

final brandAchievementsProvider = FutureProvider.family
    .autoDispose<List<BrandAchievementResult>, String>((ref, brandName) async {
  final repo = ref.watch(collectionRepositoryProvider);
  final captures = await repo.getAllCaptures();
  return BrandAchievementService.getForBrand(brandName, captures);
});
