import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/brand_achievements_data.dart';
import '../database/car_capture.dart';
import '../database/car_model.dart';
import '../repositories/collection_repository.dart';
import 'car_specs_service.dart';

/// Résultat du calcul d'un succès de marque pour un utilisateur.
class BrandAchievementResult {
  final BrandAchievementDef definition;
  final bool isUnlocked;
  final CarCapture? unlockedByCapture; // première capture qui a débloqué
  final DateTime? unlockedDate;

  const BrandAchievementResult({
    required this.definition,
    required this.isUnlocked,
    this.unlockedByCapture,
    this.unlockedDate,
  });
}

/// Année de sortie résolue pour chaque modèle d'une passe de calcul.
///
/// Résoudre une année peut demander de lire et désérialiser la fiche technique
/// en cache. Fait à la volée, cela représentait une lecture des préférences et
/// un `jsonDecode` **par couple (succès, capture)** — soit des milliers
/// d'opérations pour une collection ordinaire. L'index les factorise : une
/// seule lecture des préférences, un décodage par modèle distinct.
class _YearIndex {
  final Map<String, int?> _years;

  const _YearIndex(this._years);

  static final RegExp _yearPattern = RegExp(r'\b(19\d\d|20\d\d)\b');

  /// Construit l'index pour l'ensemble des modèles concernés.
  static Future<_YearIndex> build(Iterable<CarModel> models) async {
    final years = <String, int?>{};
    final needsSpecsCache = <CarModel>[];

    for (final model in models) {
      final key = CarSpecsService.cacheKeyFor(model.brand, model.model);
      if (years.containsKey(key)) continue;

      // 1. L'année est souvent déjà dans le nom du modèle : aucun accès disque.
      final inName = _yearPattern.firstMatch(model.model);
      if (inName != null) {
        years[key] = int.tryParse(inName.group(0) ?? '');
      } else {
        years[key] = null;
        needsSpecsCache.add(model);
      }
    }

    if (needsSpecsCache.isEmpty) return _YearIndex(years);

    try {
      final prefs = await SharedPreferences.getInstance();
      for (final model in needsSpecsCache) {
        final key = CarSpecsService.cacheKeyFor(model.brand, model.model);
        years[key] = _yearFromSpecsCache(CarSpecsService.cache.read(prefs, key));
      }
    } catch (_) {
      // Préférences indisponibles : les succès à plage d'années resteront
      // verrouillés, ce qui est le comportement d'origine.
    }

    return _YearIndex(years);
  }

  int? operator [](CarModel model) =>
      _years[CarSpecsService.cacheKeyFor(model.brand, model.model)];

  /// Extrait une année de la fiche technique mise en cache par l'IA.
  static int? _yearFromSpecsCache(String? cached) {
    if (cached == null) return null;
    try {
      final decoded = jsonDecode(cached) as Map<String, dynamic>;
      final variants = decoded['variants'] as List<dynamic>? ?? [];
      for (final v in variants) {
        final variant = v as Map<String, dynamic>;
        final declared = (variant['release_year'] as String?) ??
            (variant['production_years'] as String?) ??
            (variant['year'] as String?);
        if (declared != null) {
          final match = _yearPattern.firstMatch(declared);
          if (match != null) return int.tryParse(match.group(0) ?? '');
        }

        final name = (variant['name'] as String? ?? '').toLowerCase();
        final description = (variant['description'] as String? ?? '').toLowerCase();
        final match = _yearPattern.firstMatch(name) ?? _yearPattern.firstMatch(description);
        if (match != null) return int.tryParse(match.group(0) ?? '');
      }
    } catch (_) {}
    return null;
  }
}

/// Service stateless de calcul des succès de marque.
class BrandAchievementService {
  BrandAchievementService._();

  /// Retourne tous les succès d'une marque avec leur statut (débloqué ou non).
  static Future<List<BrandAchievementResult>> getForBrand(
    String brandName,
    List<CarCapture> allCaptures,
  ) async {
    final defs = _defsForBrand(brandName);
    if (defs.isEmpty) return [];

    // Seules les captures de cette marque peuvent débloquer ses succès.
    final cleanBrand = normalizeBrand(brandName).toLowerCase();
    final captures = _eligible(allCaptures)
        .where((c) => normalizeBrand(c.carModel!.brand).toLowerCase() == cleanBrand)
        .toList();

    final years = await _YearIndex.build(captures.map((c) => c.carModel!));

    return defs.map((def) {
      final match = _findFirstMatch(def, captures, years);
      return BrandAchievementResult(
        definition: def,
        isUnlocked: match != null,
        unlockedByCapture: match,
        unlockedDate: match?.date,
      );
    }).toList();
  }

  /// Retourne la liste des succès de marque détenus grâce à cette capture.
  static Future<List<BrandAchievementDef>> getForCapture(
    CarCapture capture,
    List<CarCapture> allCaptures,
  ) async {
    final carModel = capture.carModel;
    if (carModel == null) return [];

    final defs = _defsForBrand(carModel.brand);
    if (defs.isEmpty) return [];

    final years = await _YearIndex.build([carModel]);
    return defs.where((def) => _matchesDef(def, carModel, years[carModel])).toList();
  }

  /// Compte le nombre total de succès de marque débloqués.
  static Future<int> countAllUnlocked(List<CarCapture> allCaptures) async {
    final eligible = _eligible(allCaptures).toList();
    if (eligible.isEmpty) return 0;

    // Regrouper une fois par marque : un succès Ferrari n'a aucune raison
    // d'être confronté aux captures des trente autres marques.
    final byBrand = <String, List<CarCapture>>{};
    for (final capture in eligible) {
      final brand = normalizeBrand(capture.carModel!.brand).toLowerCase();
      byBrand.putIfAbsent(brand, () => <CarCapture>[]).add(capture);
    }

    final years = await _YearIndex.build(eligible.map((c) => c.carModel!));

    var count = 0;
    for (final entry in kBrandAchievements.entries) {
      final captures = byBrand[normalizeBrand(entry.key).toLowerCase()];
      if (captures == null) continue; // aucune capture de cette marque
      for (final def in entry.value) {
        if (_findFirstMatch(def, captures, years) != null) count++;
      }
    }
    return count;
  }

  // --- Internes ---

  /// Captures dont le modèle est exploitable.
  static Iterable<CarCapture> _eligible(List<CarCapture> captures) =>
      captures.where((c) => c.carModel != null);

  /// Succès définis pour une marque, en tolérant les variantes de nom.
  static List<BrandAchievementDef> _defsForBrand(String brandName) {
    final cleanBrand = normalizeBrand(brandName).toLowerCase();
    for (final entry in kBrandAchievements.entries) {
      if (normalizeBrand(entry.key).toLowerCase() == cleanBrand) {
        return entry.value;
      }
    }
    return const [];
  }

  /// Première capture (la plus ancienne) qui correspond au succès.
  static CarCapture? _findFirstMatch(
    BrandAchievementDef def,
    List<CarCapture> captures,
    _YearIndex years,
  ) {
    CarCapture? oldest;
    for (final capture in captures) {
      final carModel = capture.carModel!;
      if (!_matchesDef(def, carModel, years[carModel])) continue;
      if (oldest == null || capture.date.isBefore(oldest.date)) {
        oldest = capture;
      }
    }
    return oldest;
  }

  /// Vérifie si un modèle correspond à un succès. [year] est l'année déjà
  /// résolue pour ce modèle, ou null si elle est inconnue.
  static bool _matchesDef(BrandAchievementDef def, CarModel carModel, int? year) {
    final brandMatch = normalizeBrand(carModel.brand).toLowerCase() ==
        normalizeBrand(def.brandName).toLowerCase();
    if (!brandMatch) return false;

    final modelLower = carModel.model.toLowerCase();

    // 1. Si matchYearRange est activé, la vérification de l'année est STRICTE et EXCLUSIVE
    if (def.matchYearRange == true && def.minYear != null && def.maxYear != null) {
      if (year == null) return false;
      return year >= def.minYear! && year <= def.maxYear!;
    }

    // 2. Si modelKeywords est fourni, au moins un mot-clé doit matcher
    if (def.modelKeywords != null && def.modelKeywords!.isNotEmpty) {
      for (final keyword in def.modelKeywords!) {
        final kw = keyword.trim().toLowerCase();
        if (kw.isNotEmpty && modelLower.contains(kw)) return true;
      }
      return false;
    }

    // 3. Fallback sur le targetModel classique (s'il n'est pas vide)
    final targetLower = def.targetModel.trim().toLowerCase();
    if (targetLower.isEmpty) return false;

    return modelLower.contains(targetLower);
  }
}
