import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/brands_database.dart';
import '../../core/database/car_capture.dart';
import '../../core/repositories/collection_repository.dart';
import '../../core/services/brand_achievement_service.dart';
import '../../core/services/general_achievements.dart';
import '../../core/services/vehicle_classifier.dart';

class CollectionStats {
  final int uniqueBrandsCount;
  final int totalPhotosCount;
  final int completedAchievementsCount;
  final List<BrandSummary> brandSummaries;

  CollectionStats({
    required this.uniqueBrandsCount,
    required this.totalPhotosCount,
    required this.completedAchievementsCount,
    required this.brandSummaries,
  });
}

Future<int> _calculateCompletedAchievements(List<CarCapture> captures) async {
  final totalCaptures = captures.length;

  final distinctBrands = <String>{};
  final distinctCountries = <String>{};
  final distinctContinents = <String>{};
  
  bool hasAudi = false;
  bool hasBmw = false;
  bool hasMercedes = false;
  
  bool hasFerrari = false;
  bool hasLamborghini = false;
  
  final Map<String, int> brandCounts = {};
  
  int electricCount = 0;
  int offroadCount = 0;
  int sportsCount = 0;
  int nightCount = 0;
  int rareCount = 0;
  int precisionCount = 0;

  for (final c in captures) {
    final brand = normalizeBrand(c.carModel?.brand ?? '').toLowerCase();
    
    if (brand.isNotEmpty) {
      distinctBrands.add(brand);
      brandCounts[brand] = (brandCounts[brand] ?? 0) + 1;
      
      final staticBrand = kAllBrands.firstWhere(
        (b) => normalizeBrand(b.name).toLowerCase() == brand,
        orElse: () => BrandInfo(
          name: brand,
          logoUrl: '',
          countryCode: '?',
          countryName: 'Autre',
          continent: 'Autre',
          isPopular: false,
        ),
      );
      
      if (staticBrand.countryCode != '?') {
        distinctCountries.add(staticBrand.countryCode);
      }
      if (staticBrand.continent != 'Autre') {
        distinctContinents.add(staticBrand.continent);
      }
      
      if (brand == 'audi') hasAudi = true;
      if (brand == 'bmw') hasBmw = true;
      if (brand == 'mercedes') hasMercedes = true;
      
      if (brand == 'ferrari') hasFerrari = true;
      if (brand == 'lamborghini') hasLamborghini = true;
      
      if (!staticBrand.isPopular) {
        rareCount++;
      }
    }
    
    // Meme classement que l'ecran Succes (mots entiers, listes de modeles).
    final rawBrand = c.carModel?.brand ?? '';
    final rawModel = c.carModel?.model ?? '';
    if (VehicleClassifier.isElectrified(rawBrand, rawModel)) electricCount++;
    if (VehicleClassifier.isOffroad(rawBrand, rawModel)) offroadCount++;
    if (VehicleClassifier.isSports(rawBrand, rawModel)) sportsCount++;

    if (c.date.hour >= 22 || c.date.hour < 5) {
      nightCount++;
    }
    
    if (c.confidence >= 0.90) {
      precisionCount++;
    }
  }

  int trinityCount = 0;
  if (hasAudi) trinityCount++;
  if (hasBmw) trinityCount++;
  if (hasMercedes) trinityCount++;
  
  int italianDreamCount = 0;
  if (hasFerrari) italianDreamCount++;
  if (hasLamborghini) italianDreamCount++;
  
  int maxBrandCaptures = brandCounts.values.fold(0, (max, val) => val > max ? val : max);

  // Les seuils viennent d'une source unique, partagee avec l'ecran Succes :
  // ils etaient auparavant recopies en dur ici, et pouvaient donc diverger des
  // paliers reellement affiches.
  final metrics = GeneralAchievementMetrics(
    totalCaptures: totalCaptures,
    distinctCountries: distinctCountries.length,
    distinctContinents: distinctContinents.length,
    trinityCount: trinityCount,
    italianDreamCount: italianDreamCount,
    electricCount: electricCount,
    offroadCount: offroadCount,
    sportsCount: sportsCount,
    maxBrandCaptures: maxBrandCaptures,
    nightCount: nightCount,
    rareCount: rareCount,
    precisionCount: precisionCount,
  );

  int completed = countUnlockedGeneralAchievements(metrics);

  // Succès de marques
  final brandAchievementsCount = await BrandAchievementService.countAllUnlocked(captures);
  completed += brandAchievementsCount;

  return completed;
}

final collectionStatsProvider = FutureProvider.autoDispose<CollectionStats>((ref) async {
  final repo = ref.watch(collectionRepositoryProvider);
  
  final brandSummaries = await repo.getBrandsSummary();
  final captures = await repo.getAllCaptures();

  // Charger les liaisons des modèles de voitures pour pouvoir y accéder dans les calculs

  final totalPhotosCount = captures.length;
  final uniqueBrandsCount = brandSummaries.length;
  final completedAchievementsCount = await _calculateCompletedAchievements(captures);

  return CollectionStats(
    uniqueBrandsCount: uniqueBrandsCount,
    totalPhotosCount: totalPhotosCount,
    completedAchievementsCount: completedAchievementsCount,
    brandSummaries: brandSummaries,
  );
});
