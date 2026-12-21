import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_fonts.dart';
import '../../core/database/brand_achievements_data.dart';
import '../../core/database/brands_database.dart';
import '../../core/database/car_capture.dart';
import '../../core/repositories/collection_repository.dart';
import '../../core/services/brand_achievement_service.dart';
import '../../core/services/general_achievements.dart';
import '../../core/services/vehicle_classifier.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/glass_selector.dart';
import '../../core/theme/stat_tiles.dart';
import '../navigation/main_navigation_screen.dart';
import 'gamification.dart';
import '../collection/collection_detail_screen.dart';
import '../brands/brand_logo.dart';
import '../widgets/car_image.dart';

class AchievementProgress {
  final String title;
  final String description;
  final String emoji;
  final int currentValue;
  final int targetValue;
  final double percent;
  final int currentLevel;
  final int totalLevels;
  final bool isCompletedAll;
  final String levelName;
  final List<CarCapture> primaryCaptures;
  final List<CarCapture> secondaryCaptures;

  const AchievementProgress({
    required this.title,
    required this.description,
    required this.emoji,
    required this.currentValue,
    required this.targetValue,
    required this.percent,
    required this.currentLevel,
    required this.totalLevels,
    required this.isCompletedAll,
    required this.levelName,
    this.primaryCaptures = const [],
    this.secondaryCaptures = const [],
  });
}

/// Donnees agregees de l'ecran Succes.
class SuccessData {
  final List<CarCapture> captures;
  final Map<String, List<BrandAchievementResult>> brandResults;
  final int brandUnlockedCount;

  const SuccessData({
    required this.captures,
    required this.brandResults,
    required this.brandUnlockedCount,
  });
}

/// Calcul des succes de marque pour l'ensemble de la collection.
///
/// Doit rester hors du `build()` : la barre de filtres passe par setState, et
/// un Future construit dans build() relancerait le parcours des 31 groupes de
/// succes a chaque appui sur un filtre.
final successDataProvider = FutureProvider.autoDispose<SuccessData>((ref) async {
  final repo = ref.watch(collectionRepositoryProvider);
  final captures = await repo.getAllCaptures();

  final brandResults = <String, List<BrandAchievementResult>>{};
  var brandUnlockedCount = 0;

  for (final entry in kBrandAchievements.entries) {
    final results = await BrandAchievementService.getForBrand(entry.key, captures);
    brandResults[entry.key] = results;
    brandUnlockedCount += results.where((r) => r.isUnlocked).length;
  }

  return SuccessData(
    captures: captures,
    brandResults: brandResults,
    brandUnlockedCount: brandUnlockedCount,
  );
});

enum _AchievementFilterTab { all, general, brands, unlocked }

class SuccessScreen extends ConsumerStatefulWidget {
  const SuccessScreen({super.key});

  @override
  ConsumerState<SuccessScreen> createState() => _SuccessScreenState();
}

class _SuccessScreenState extends ConsumerState<SuccessScreen> {
  _AchievementFilterTab _activeTab = _AchievementFilterTab.all;

  AchievementProgress _calculateProgress({
    required String title,
    required String emoji,
    required int currentValue,
    required List<AchievementTier> tiers,
    List<CarCapture> primaryCaptures = const [],
    List<CarCapture> secondaryCaptures = const [],
  }) {
    int currentLevel = 0;
    bool isCompletedAll = false;
    AchievementTier activeTier = tiers.first;

    for (int i = 0; i < tiers.length; i++) {
      if (currentValue >= tiers[i].targetValue) {
        currentLevel = i + 1;
      } else {
        activeTier = tiers[i];
        break;
      }
    }

    if (currentLevel == tiers.length) {
      isCompletedAll = true;
      activeTier = tiers.last;
    }

    final targetVal = activeTier.targetValue;
    final prevTargetVal = currentLevel > 0 ? tiers[currentLevel - 1].targetValue : 0;

    double percent = 0.0;
    if (isCompletedAll) {
      percent = 1.0;
    } else {
      final range = targetVal - prevTargetVal;
      final progressInRange = currentValue - prevTargetVal;
      percent = range > 0 ? (progressInRange / range).clamp(0.0, 1.0) : 1.0;
    }

    return AchievementProgress(
      title: title,
      description: isCompletedAll
          ? 'Félicitations ! Vous avez atteint le niveau maximum de ce succès.'
          : activeTier.description,
      emoji: emoji,
      currentValue: currentValue,
      targetValue: targetVal,
      percent: percent,
      currentLevel: currentLevel,
      totalLevels: tiers.length,
      isCompletedAll: isCompletedAll,
      levelName: isCompletedAll ? 'Max' : activeTier.levelName,
      primaryCaptures: primaryCaptures,
      secondaryCaptures: secondaryCaptures,
    );
  }

  @override
  Widget build(BuildContext context) {
    final successAsync = ref.watch(successDataProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Paliers : source unique partagee avec le compteur de l'ecran Marques.
    final totalCapturesTiers =
        kGeneralAchievementTiers[GeneralAchievementIds.captures]!;
    final polyglotTiers =
        kGeneralAchievementTiers[GeneralAchievementIds.countries]!;
    final continentTiers =
        kGeneralAchievementTiers[GeneralAchievementIds.continents]!;
    final trinityTiers = kGeneralAchievementTiers[GeneralAchievementIds.trinity]!;
    final italianDreamTiers =
        kGeneralAchievementTiers[GeneralAchievementIds.italianDream]!;
    final ecoTiers = kGeneralAchievementTiers[GeneralAchievementIds.eco]!;
    final offroadTiers = kGeneralAchievementTiers[GeneralAchievementIds.offroad]!;
    final speedTiers = kGeneralAchievementTiers[GeneralAchievementIds.speed]!;
    final loyaltyTiers = kGeneralAchievementTiers[GeneralAchievementIds.loyalty]!;
    final nightTiers = kGeneralAchievementTiers[GeneralAchievementIds.night]!;
    final rarityTiers = kGeneralAchievementTiers[GeneralAchievementIds.rarity]!;
    final precisionTiers =
        kGeneralAchievementTiers[GeneralAchievementIds.precision]!;

    return Scaffold(
      body: SafeArea(
        child: successAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
          ),
          error: (error, stack) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Impossible de charger les succes : $error',
                textAlign: TextAlign.center,
                style: AppFonts.redHat(color: Colors.grey),
              ),
            ),
          ),
          data: (successData) {
            final captures = successData.captures;
            final brandResults = successData.brandResults;
            final brandUnlockedCount = successData.brandUnlockedCount;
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

            // Mappings pour déterminer 1 voiture clé par critère (ex: 1 voiture par pays / continent / marque)
            final Map<String, CarCapture> countryPrimaryMap = {};
            final List<CarCapture> polyglotSecondary = [];

            final Map<String, CarCapture> continentPrimaryMap = {};
            final List<CarCapture> continentSecondary = [];

            final Map<String, CarCapture> trinityPrimaryMap = {};
            final List<CarCapture> trinitySecondary = [];

            final Map<String, CarCapture> italianDreamPrimaryMap = {};
            final List<CarCapture> italianDreamSecondary = [];

            final List<CarCapture> electricCaptures = [];
            final List<CarCapture> offroadCaptures = [];
            final List<CarCapture> sportsCaptures = [];
            final List<CarCapture> nightCaptures = [];
            final List<CarCapture> rareCaptures = [];
            final List<CarCapture> precisionCaptures = [];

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
                  if (!countryPrimaryMap.containsKey(staticBrand.countryCode)) {
                    countryPrimaryMap[staticBrand.countryCode] = c;
                  } else {
                    polyglotSecondary.add(c);
                  }
                }

                if (staticBrand.continent != 'Autre') {
                  distinctContinents.add(staticBrand.continent);
                  if (!continentPrimaryMap.containsKey(staticBrand.continent)) {
                    continentPrimaryMap[staticBrand.continent] = c;
                  } else {
                    continentSecondary.add(c);
                  }
                }

                if (brand == 'audi') {
                  hasAudi = true;
                  if (!trinityPrimaryMap.containsKey('audi')) {
                    trinityPrimaryMap['audi'] = c;
                  } else {
                    trinitySecondary.add(c);
                  }
                }
                if (brand == 'bmw') {
                  hasBmw = true;
                  if (!trinityPrimaryMap.containsKey('bmw')) {
                    trinityPrimaryMap['bmw'] = c;
                  } else {
                    trinitySecondary.add(c);
                  }
                }
                if (brand == 'mercedes') {
                  hasMercedes = true;
                  if (!trinityPrimaryMap.containsKey('mercedes')) {
                    trinityPrimaryMap['mercedes'] = c;
                  } else {
                    trinitySecondary.add(c);
                  }
                }

                if (brand == 'ferrari') {
                  hasFerrari = true;
                  if (!italianDreamPrimaryMap.containsKey('ferrari')) {
                    italianDreamPrimaryMap['ferrari'] = c;
                  } else {
                    italianDreamSecondary.add(c);
                  }
                }
                if (brand == 'lamborghini') {
                  hasLamborghini = true;
                  if (!italianDreamPrimaryMap.containsKey('lamborghini')) {
                    italianDreamPrimaryMap['lamborghini'] = c;
                  } else {
                    italianDreamSecondary.add(c);
                  }
                }

                if (!staticBrand.isPopular) {
                  rareCaptures.add(c);
                }
              }

              // Source unique, mots entiers : voir VehicleClassifier.
              final rawBrand = c.carModel?.brand ?? '';
              final rawModel = c.carModel?.model ?? '';
              if (VehicleClassifier.isElectrified(rawBrand, rawModel)) electricCaptures.add(c);
              if (VehicleClassifier.isOffroad(rawBrand, rawModel)) offroadCaptures.add(c);
              if (VehicleClassifier.isSports(rawBrand, rawModel)) sportsCaptures.add(c);

              if (c.date.hour >= 22 || c.date.hour < 5) nightCaptures.add(c);
              if (c.confidence >= 0.90) precisionCaptures.add(c);
            }

            int trinityCount = 0;
            if (hasAudi) trinityCount++;
            if (hasBmw) trinityCount++;
            if (hasMercedes) trinityCount++;

            int italianDreamCount = 0;
            if (hasFerrari) italianDreamCount++;
            if (hasLamborghini) italianDreamCount++;

            int maxBrandCaptures = brandCounts.values.fold(0, (max, val) => val > max ? val : max);
            String? topBrand = brandCounts.entries.isEmpty
                ? null
                : brandCounts.entries.reduce((a, b) => a.value > b.value ? a : b).key;

            final loyaltyCaptures = topBrand != null
                ? captures.where((c) => normalizeBrand(c.carModel?.brand ?? '').toLowerCase() == topBrand).toList()
                : <CarCapture>[];

            final generalAchievements = [
              _calculateProgress(
                title: 'Chasseur de photos', emoji: '📸', currentValue: totalCaptures, tiers: totalCapturesTiers,
                primaryCaptures: captures.take(10).toList(), secondaryCaptures: captures.skip(10).toList(),
              ),
              _calculateProgress(
                title: 'Le Polyglotte', emoji: '🗺️', currentValue: distinctCountries.length, tiers: polyglotTiers,
                primaryCaptures: countryPrimaryMap.values.toList(), secondaryCaptures: polyglotSecondary,
              ),
              _calculateProgress(
                title: 'Grand Chelem', emoji: '🧭', currentValue: distinctContinents.length, tiers: continentTiers,
                primaryCaptures: continentPrimaryMap.values.toList(), secondaryCaptures: continentSecondary,
              ),
              _calculateProgress(
                title: 'La Sainte Trinité', emoji: '👑', currentValue: trinityCount, tiers: trinityTiers,
                primaryCaptures: trinityPrimaryMap.values.toList(), secondaryCaptures: trinitySecondary,
              ),
              _calculateProgress(
                title: 'Rêve Italien', emoji: '🐎', currentValue: italianDreamCount, tiers: italianDreamTiers,
                primaryCaptures: italianDreamPrimaryMap.values.toList(), secondaryCaptures: italianDreamSecondary,
              ),
              _calculateProgress(
                title: 'Énergie Propre', emoji: '⚡', currentValue: electricCaptures.length, tiers: ecoTiers,
                primaryCaptures: electricCaptures.take(10).toList(), secondaryCaptures: electricCaptures.skip(10).toList(),
              ),
              _calculateProgress(
                title: 'Aventurier Tout-Terrain', emoji: '🌲', currentValue: offroadCaptures.length, tiers: offroadTiers,
                primaryCaptures: offroadCaptures.take(10).toList(), secondaryCaptures: offroadCaptures.skip(10).toList(),
              ),
              _calculateProgress(
                title: 'Monarque de la Vitesse', emoji: '🏁', currentValue: sportsCaptures.length, tiers: speedTiers,
                primaryCaptures: sportsCaptures.take(10).toList(), secondaryCaptures: sportsCaptures.skip(10).toList(),
              ),
              _calculateProgress(
                title: 'Fidélité Absolue', emoji: '💎', currentValue: maxBrandCaptures, tiers: loyaltyTiers,
                primaryCaptures: loyaltyCaptures.take(10).toList(), secondaryCaptures: loyaltyCaptures.skip(10).toList(),
              ),
              _calculateProgress(
                title: 'Chasseur Nocturne', emoji: '🦉', currentValue: nightCaptures.length, tiers: nightTiers,
                primaryCaptures: nightCaptures.take(10).toList(), secondaryCaptures: nightCaptures.skip(10).toList(),
              ),
              _calculateProgress(
                title: 'Dénicheur de Raretés', emoji: '🦄', currentValue: rareCaptures.length, tiers: rarityTiers,
                primaryCaptures: rareCaptures.take(10).toList(), secondaryCaptures: rareCaptures.skip(10).toList(),
              ),
              _calculateProgress(
                title: 'Précision Chirurgicale', emoji: '🎯', currentValue: precisionCaptures.length, tiers: precisionTiers,
                primaryCaptures: precisionCaptures.take(10).toList(), secondaryCaptures: precisionCaptures.skip(10).toList(),
              ),
            ];

            final generalUnlockedCount = generalAchievements.where((a) => a.currentLevel > 0).length;
            final totalBrandCount = kTotalBrandAchievements;
            final totalCombined = generalAchievements.length + totalBrandCount;
            final unlockedCombined = generalUnlockedCount + brandUnlockedCount;

            final allBrandResults = brandResults.values.expand((r) => r);
            final player = PlayerProgress.compute(
              captures: captures,
              generalLevels: generalAchievements.map((a) => a.currentLevel),
              brandResults: allBrandResults,
            );
            // Objectifs les plus proches : les succes en cours les plus avances.
            final goals = generalAchievements.where((a) => !a.isCompletedAll).toList()
              ..sort((a, b) => b.percent.compareTo(a.percent));

            void openDetail(AchievementProgress a) => _showAchievementCarsModalSheet(
                  context,
                  isDark,
                  a.title,
                  a.emoji,
                  a.description,
                  a.currentLevel > 0,
                  a.primaryCaptures,
                  a.secondaryCaptures,
                  captures,
                );

            Widget medals(Iterable<AchievementProgress> list) => LayoutBuilder(
                  builder: (context, c) {
                    final w = (c.maxWidth - 2 * 12) / 3;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 18,
                      children: [
                        for (final a in list)
                          SizedBox(
                            width: w,
                            child: MedalTile(
                              title: a.title,
                              emoji: a.emoji,
                              level: a.currentLevel,
                              totalLevels: a.totalLevels,
                              percent: a.percent,
                              onTap: () => openDetail(a),
                            ),
                          ),
                      ],
                    );
                  },
                );

            return ListView(
              padding: EdgeInsets.only(
                left: 16.0,
                right: 16.0,
                top: 18, // la page est deja dans un SafeArea
                bottom: DockMetrics.reserved(context) + 32,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 14),
                  child: Text(
                    'Succès',
                    style: AppFonts.redHat(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1.2, color: AppTheme.ink(isDark)),
                  ),
                ),
                PlayerCard(progress: player, unlocked: unlockedCombined, total: totalCombined),

                if (goals.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const GroupTitle('Prochains objectifs'),
                  SizedBox(
                    // Marge pour le texte agrandi par l'accessibilite ; les
                    // cartes gardent leur hauteur naturelle.
                    height: 176,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      // Le rail va d'un bord a l'autre ; son contenu part de la marge.
                      clipBehavior: Clip.none,
                      itemCount: math.min(goals.length, 5),
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, i) {
                        final a = goals[i];
                        // Chaque carte garde sa hauteur : le rail ne l'etire pas.
                        return Align(
                          alignment: Alignment.topLeft,
                          child: GoalCard(
                          title: a.title,
                          emoji: a.emoji,
                          current: a.currentValue,
                          target: a.targetValue,
                          percent: a.percent,
                          nextLevel: a.currentLevel + 1,
                          onTap: () => openDetail(a),
                          ),
                        );
                      },
                    ),
                  ),
                ],

                const SizedBox(height: 24),
                _buildTabSegmentedControl(isDark),
                const SizedBox(height: 20),

                if (_activeTab == _AchievementFilterTab.all || _activeTab == _AchievementFilterTab.general) ...[
                  const GroupTitle('Vitrine'),
                  const SizedBox(height: 6),
                  medals(generalAchievements),
                  const SizedBox(height: 26),
                ],

                if (_activeTab == _AchievementFilterTab.all || _activeTab == _AchievementFilterTab.brands) ...[
                  const GroupTitle('Trophées des marques'),
                  const SizedBox(height: 4),

                  ...brandResults.entries.expand((entry) {
                    final brandName = entry.key;
                    final results = entry.value;

                    final filteredResults = _activeTab == _AchievementFilterTab.unlocked
                        ? results.where((r) => r.isUnlocked).toList()
                        : results;

                    if (filteredResults.isEmpty) return <Widget>[];

                    return [
                      _buildBrandSectionCard(context, isDark, brandName, filteredResults, captures),
                    ];
                  }),
                ],

                if (_activeTab == _AchievementFilterTab.unlocked) ...[
                  if (generalAchievements.any((a) => a.currentLevel > 0)) ...[
                    const GroupTitle('Vitrine'),
                    const SizedBox(height: 6),
                    medals(generalAchievements.where((a) => a.currentLevel > 0)),
                    const SizedBox(height: 26),
                  ],
                  ...brandResults.entries.expand((entry) {
                    final brandName = entry.key;
                    final results = entry.value.where((r) => r.isUnlocked).toList();
                    if (results.isEmpty) return <Widget>[];
                    return [
                      _buildBrandSectionCard(context, isDark, brandName, results, captures),
                    ];
                  }),
                  if (unlockedCombined == 0)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Text(
                          'Aucun succès débloqué pour le moment.\nPrenez des photos pour commencer !',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: isDark ? Colors.white54 : Colors.black54,
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTabSegmentedControl(bool isDark) {
    return GlassSelector<_AchievementFilterTab>(
      value: _activeTab,
      fontSize: 12.5,
      onChanged: (tab) => setState(() => _activeTab = tab),
      items: const [
        GlassSelectorItem(_AchievementFilterTab.all, 'Tous'),
        GlassSelectorItem(_AchievementFilterTab.general, 'Généraux'),
        GlassSelectorItem(_AchievementFilterTab.brands, 'Marques'),
        GlassSelectorItem(_AchievementFilterTab.unlocked, 'Débloqués'),
      ],
    );
  }

  // ── Carte de Succès de Marque Cliquable ──
  Widget _buildBrandSectionCard(
    BuildContext context,
    bool isDark,
    String brandName,
    List<BrandAchievementResult> results,
    List<CarCapture> allCaptures,
  ) {
    final staticBrand = kAllBrands.firstWhere(
      (b) => normalizeBrand(b.name).toLowerCase() == normalizeBrand(brandName).toLowerCase(),
      orElse: () => BrandInfo(
        name: brandName,
        logoUrl: '',
        countryCode: '?',
        countryName: 'Autre',
        continent: 'Autre',
        isPopular: false,
      ),
    );

    final unlockedInBrand = results.where((r) => r.isUnlocked).length;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: isDark
            ? null
            : Border.all(
                color: Colors.black.withValues(alpha: 0.04),
              ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                BrandLogo(logoUrl: staticBrand.logoUrl, name: staticBrand.name, size: 30, radius: 8),
                const SizedBox(width: 10),
                Text(
                  brandName.toUpperCase(),
                  style: AppFonts.redHat(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: unlockedInBrand > 0
                        ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.12)
                        : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04)),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(
                    '$unlockedInBrand / ${results.length}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: unlockedInBrand > 0 ? Theme.of(context).colorScheme.primary : Colors.grey,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04)),

          ...results.map((res) {
            final def = res.definition;
            final isUnlocked = res.isUnlocked;
            final capture = res.unlockedByCapture;

            Color rarityColor;
            String rarityText;
            switch (def.rarity) {
              case AchievementRarity.common:
                rarityColor = Colors.grey;
                rarityText = 'Commun';
                break;
              case AchievementRarity.rare:
                rarityColor = AppTheme.blue;
                rarityText = 'Rare';
                break;
              case AchievementRarity.epic:
                rarityColor = AppTheme.violet;
                rarityText = 'Épique';
                break;
              case AchievementRarity.legendary:
                rarityColor = AppTheme.amber;
                rarityText = 'Légendaire';
                break;
            }

            final brandMatchingCaptures = allCaptures.where((c) {
              final m = c.carModel;
              if (m == null) return false;
              if (normalizeBrand(m.brand).toLowerCase() != normalizeBrand(def.brandName).toLowerCase()) return false;
              final modelLower = m.model.toLowerCase();
              if (def.modelKeywords != null && def.modelKeywords!.isNotEmpty) {
                return def.modelKeywords!.any((kw) => modelLower.contains(kw.toLowerCase()));
              }
              return modelLower.contains(def.targetModel.toLowerCase());
            }).toList();

            final List<CarCapture> primaryCaptures = (isUnlocked && capture != null)
                ? [capture]
                : (brandMatchingCaptures.isNotEmpty ? [brandMatchingCaptures.first] : []);
            final List<CarCapture> secondaryCaptures = brandMatchingCaptures
                .where((c) => !primaryCaptures.any((p) => p.id == c.id))
                .toList();

            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  _showAchievementCarsModalSheet(
                    context,
                    isDark,
                    def.title,
                    def.emoji,
                    def.description,
                    isUnlocked,
                    primaryCaptures,
                    secondaryCaptures,
                    allCaptures,
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: isUnlocked
                              ? rarityColor.withValues(alpha: 0.15)
                              : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03)),
                          shape: BoxShape.circle,
                          border: isUnlocked ? Border.all(color: rarityColor.withValues(alpha: 0.4), width: 1.2) : null,
                        ),
                        alignment: Alignment.center,
                        child: Icon(AppIcons.forEmoji(def.emoji), size: 18, color: rarityColor),
                      ),
                      const SizedBox(width: 12),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    def.title,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                      color: isUnlocked ? (isDark ? Colors.white : Colors.black87) : Colors.grey,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: rarityColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    rarityText,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                      color: rarityColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              def.description,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 8),

                      if (isUnlocked && capture != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 40,
                            height: 40,
                            color: Colors.black12,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                CarImage(imagePath: capture.imagePath, width: 40, height: 40),
                                Positioned(
                                  right: 2,
                                  bottom: 2,
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                      color: Colors.green,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.check, size: 8, color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 18,
                          color: isDark ? Colors.white24 : Colors.black26,
                        ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ── Modal Bottom Sheet Affichant les Voitures d'un Succès ──
  void _showAchievementCarsModalSheet(
    BuildContext context,
    bool isDark,
    String title,
    String emoji,
    String description,
    bool isUnlocked,
    List<CarCapture> primaryCaptures,
    List<CarCapture> secondaryCaptures,
    List<CarCapture> allCaptures,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        bool showSecondary = false;
        final maxHeight = MediaQuery.of(context).size.height * 0.82;

        return StatefulBuilder(
          builder: (context, setModalState) {
            return ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  constraints: BoxConstraints(maxHeight: maxHeight),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1C1C1E).withValues(alpha: 0.94)
                        : Colors.white.withValues(alpha: 0.96),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                    border: Border.all(
                      color: isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.08),
                      width: 0.8,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Poignée iOS
                      Center(
                        child: Container(
                          width: 40,
                          height: 5,
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white24 : Colors.black26,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Titre et Emoji
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(emoji, style: const TextStyle(fontSize: 22)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: AppFonts.redHat(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  isUnlocked
                                      ? 'Succès débloqué !'
                                      : 'En cours de déblocage',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isUnlocked ? AppTheme.amber : Colors.grey,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        description,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Divider(height: 1, color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
                      const SizedBox(height: 12),

                      Expanded(
                        child: ListView(
                          children: [
                            // ── Section 1 : Voiture(s) ayant contribué au succès ──
                            if (primaryCaptures.isNotEmpty) ...[
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8.0),
                                child: Text(
                                  'VOITURE(S) AYANT CONTRIBUÉ (${primaryCaptures.length})',
                                  style: AppFonts.redHat(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.2,
                                    color: AppTheme.amber,
                                  ),
                                ),
                              ),
                              ...primaryCaptures.map((c) => _buildCarListTile(context, isDark, c, allCaptures, isPrimary: true)),
                              const SizedBox(height: 12),
                            ],

                            // ── Section 2 : Bouton "Autres voitures correspondantes (X)" ──
                            if (secondaryCaptures.isNotEmpty) ...[
                              InkWell(
                                onTap: () {
                                  setModalState(() {
                                    showSecondary = !showSecondary;
                                  });
                                },
                                borderRadius: BorderRadius.circular(100),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
                                    borderRadius: BorderRadius.circular(100),
                                    border: Border.all(
                                      color: isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.08),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.directions_car_rounded,
                                            size: 16,
                                            color: isDark ? Colors.white70 : Colors.black87,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Autres voitures correspondantes (${secondaryCaptures.length})',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                      Icon(
                                        showSecondary
                                            ? Icons.keyboard_arrow_up_rounded
                                            : Icons.keyboard_arrow_down_rounded,
                                        size: 20,
                                        color: isDark ? Colors.white54 : Colors.black54,
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              if (showSecondary) ...[
                                const SizedBox(height: 12),
                                ...secondaryCaptures.map((c) => _buildCarListTile(context, isDark, c, allCaptures, isPrimary: false)),
                              ],
                            ],

                            if (primaryCaptures.isEmpty && secondaryCaptures.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 36),
                                child: Center(
                                  child: Column(
                                    children: [
                                      Icon(Icons.lock_outline_rounded, size: 36, color: isDark ? Colors.white24 : Colors.black26),
                                      const SizedBox(height: 10),
                                      Text(
                                        'Aucune voiture ne débloque ce succès pour l\'instant.',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: isDark ? Colors.white54 : Colors.black54,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCarListTile(
    BuildContext context,
    bool isDark,
    CarCapture capture,
    List<CarCapture> allCaptures, {
    required bool isPrimary,
  }) {
    final carModel = capture.carModel;
    final brand = carModel?.brand ?? 'Marque';
    final model = carModel?.model ?? 'Modèle';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isPrimary
            ? Theme.of(context).colorScheme.primary.withValues(alpha: isDark ? 0.15 : 0.08)
            : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.03)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPrimary
              ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.4)
              : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.04)),
          width: isPrimary ? 1.2 : 1.0,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            children: [
              CarImage(
                imagePath: capture.imagePath,
                width: 50,
                height: 50,
              ),
              if (isPrimary)
                Positioned(
                  top: 2,
                  left: 2,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: AppTheme.amber,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.star, size: 8, color: Colors.white),
                  ),
                ),
            ],
          ),
        ),
        title: Text(
          '$brand $model',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: isPrimary ? (isDark ? Colors.white : Colors.black87) : null,
          ),
        ),
        subtitle: Text(
          '${capture.date.day}/${capture.date.month}/${capture.date.year}'
          '${capture.locationName != null ? "• ${capture.locationName}" : ""}',
          style: TextStyle(
            fontSize: 11.5,
            color: isDark ? Colors.white54 : Colors.black54,
          ),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () {
          Navigator.of(context).pop();
          final fullIndex = allCaptures.indexWhere((c) => c.id == capture.id);
          if (fullIndex != -1) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => CollectionDetailScreen(
                  captures: allCaptures,
                  initialIndex: fullIndex,
                  heroTagPrefix: 'modal_success_hero_',
                ),
              ),
            );
          }
        },
      ),
    );
  }
}

