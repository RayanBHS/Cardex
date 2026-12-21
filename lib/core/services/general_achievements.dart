/// Palier d'un succès général.
class AchievementTier {
  final int targetValue;
  final String description;
  final String levelName;

  const AchievementTier({
    required this.targetValue,
    required this.description,
    required this.levelName,
  });
}

/// Compteurs bruts dont dépendent les succès généraux.
class GeneralAchievementMetrics {
  final int totalCaptures;
  final int distinctCountries;
  final int distinctContinents;
  final int trinityCount;
  final int italianDreamCount;
  final int electricCount;
  final int offroadCount;
  final int sportsCount;
  final int maxBrandCaptures;
  final int nightCount;
  final int rareCount;
  final int precisionCount;

  const GeneralAchievementMetrics({
    required this.totalCaptures,
    required this.distinctCountries,
    required this.distinctContinents,
    required this.trinityCount,
    required this.italianDreamCount,
    required this.electricCount,
    required this.offroadCount,
    required this.sportsCount,
    required this.maxBrandCaptures,
    required this.nightCount,
    required this.rareCount,
    required this.precisionCount,
  });

  /// Valeur courante d'un succès, par identifiant.
  int operator [](String id) {
    switch (id) {
      case GeneralAchievementIds.captures:
        return totalCaptures;
      case GeneralAchievementIds.countries:
        return distinctCountries;
      case GeneralAchievementIds.continents:
        return distinctContinents;
      case GeneralAchievementIds.trinity:
        return trinityCount;
      case GeneralAchievementIds.italianDream:
        return italianDreamCount;
      case GeneralAchievementIds.eco:
        return electricCount;
      case GeneralAchievementIds.offroad:
        return offroadCount;
      case GeneralAchievementIds.speed:
        return sportsCount;
      case GeneralAchievementIds.loyalty:
        return maxBrandCaptures;
      case GeneralAchievementIds.night:
        return nightCount;
      case GeneralAchievementIds.rarity:
        return rareCount;
      case GeneralAchievementIds.precision:
        return precisionCount;
      default:
        return 0;
    }
  }
}

/// Identifiants des succès généraux.
class GeneralAchievementIds {
  GeneralAchievementIds._();

  static const captures = 'captures';
  static const countries = 'countries';
  static const continents = 'continents';
  static const trinity = 'trinity';
  static const italianDream = 'italian_dream';
  static const eco = 'eco';
  static const offroad = 'offroad';
  static const speed = 'speed';
  static const loyalty = 'loyalty';
  static const night = 'night';
  static const rarity = 'rarity';
  static const precision = 'precision';

  /// Ordre d'affichage.
  static const all = <String>[
    captures,
    countries,
    continents,
    trinity,
    italianDream,
    eco,
    offroad,
    speed,
    loyalty,
    night,
    rarity,
    precision,
  ];
}

/// Paliers de chaque succès général.
///
/// **Source unique.** L'écran Succès et le compteur de l'écran Marques lisaient
/// auparavant deux jeux de seuils distincts : les paliers étaient déclarés dans
/// le `build()` de l'écran Succès, et l'écran Marques en recopiait les valeurs
/// minimales en dur. Toute modification d'un palier faisait diverger les deux
/// affichages sans que rien ne le signale.
const Map<String, List<AchievementTier>> kGeneralAchievementTiers = {
  GeneralAchievementIds.captures: [
    AchievementTier(targetValue: 1, description: 'Capturer votre toute première voiture.', levelName: 'Novice'),
    AchievementTier(targetValue: 10, description: 'Capturer 10 voitures.', levelName: 'Amateur'),
    AchievementTier(targetValue: 30, description: 'Capturer 30 voitures.', levelName: 'Chasseur Actif'),
    AchievementTier(targetValue: 75, description: 'Capturer 75 voitures.', levelName: 'Photographe Pro'),
    AchievementTier(targetValue: 150, description: 'Capturer 150 voitures dans votre photothèque.', levelName: 'Légende du Cardex 👑'),
  ],
  GeneralAchievementIds.countries: [
    AchievementTier(targetValue: 2, description: "Capturer des voitures de 2 pays d'origine différents.", levelName: 'Curieux'),
    AchievementTier(targetValue: 5, description: 'Capturer des voitures de 5 pays différents.', levelName: 'Voyageur'),
    AchievementTier(targetValue: 10, description: 'Capturer des voitures de 10 pays différents.', levelName: 'Explorateur'),
    AchievementTier(targetValue: 20, description: 'Capturer des voitures de 20 pays différents.', levelName: 'Citoyen du Monde 🌐'),
  ],
  GeneralAchievementIds.continents: [
    AchievementTier(targetValue: 2, description: 'Capturer des modèles provenant de 2 continents différents.', levelName: 'Bi-Continental'),
    AchievementTier(targetValue: 3, description: 'Capturer des modèles provenant de 3 continents différents.', levelName: 'Globe-Trotter'),
    AchievementTier(targetValue: 5, description: 'Découvrir des voitures des 5 continents majeurs.', levelName: 'Maître Cartographe 🧭'),
  ],
  GeneralAchievementIds.trinity: [
    AchievementTier(targetValue: 3, description: 'Posséder au moins une Audi, une BMW et une Mercedes dans sa collection.', levelName: "Monarque de l'Autobahn"),
  ],
  GeneralAchievementIds.italianDream: [
    AchievementTier(targetValue: 2, description: 'Posséder au moins une Ferrari et une Lamborghini.', levelName: 'Dolce Vita Speedster 🐎'),
  ],
  GeneralAchievementIds.eco: [
    AchievementTier(targetValue: 1, description: 'Capturer votre premier modèle électrique ou hybride.', levelName: 'Prise Directe'),
    AchievementTier(targetValue: 4, description: 'Capturer 4 voitures électriques ou hybrides.', levelName: 'Éco-Responsable'),
    AchievementTier(targetValue: 12, description: 'Capturer 12 voitures électriques ou hybrides.', levelName: 'Pilote du Futur ⚡'),
  ],
  GeneralAchievementIds.offroad: [
    AchievementTier(targetValue: 1, description: 'Découvrir votre premier SUV ou modèle tout-terrain.', levelName: 'Hors-Piste'),
    AchievementTier(targetValue: 5, description: 'Capturer 5 véhicules tout-terrain.', levelName: 'Baroudeur'),
    AchievementTier(targetValue: 15, description: 'Capturer 15 véhicules tout-terrain.', levelName: 'Dompteur de Dunes 🌲'),
  ],
  GeneralAchievementIds.speed: [
    AchievementTier(targetValue: 1, description: 'Découvrir une sportive (modèles GT, RS, Sport, AMG, M4, Turbo...).', levelName: 'Amateur de sensations'),
    AchievementTier(targetValue: 6, description: 'Découvrir 6 voitures de sport.', levelName: 'Pilote de circuit'),
    AchievementTier(targetValue: 20, description: 'Découvrir 20 voitures de sport de haut calibre.', levelName: 'As du Volant 🏁'),
  ],
  GeneralAchievementIds.loyalty: [
    AchievementTier(targetValue: 3, description: 'Posséder 3 modèles différents de la même marque.', levelName: 'Affinité'),
    AchievementTier(targetValue: 6, description: 'Posséder 6 modèles différents de la même marque.', levelName: 'Fidèle Client'),
    AchievementTier(targetValue: 12, description: 'Posséder 12 modèles différents de la même marque.', levelName: 'Ambassadeur Exclusif 💎'),
  ],
  GeneralAchievementIds.night: [
    AchievementTier(targetValue: 1, description: 'Capturer une voiture au milieu de la nuit (entre 22h et 5h).', levelName: 'Vampire Automobile'),
    AchievementTier(targetValue: 3, description: 'Prendre 3 photos de nuit.', levelName: 'Hibou des Rues'),
    AchievementTier(targetValue: 10, description: 'Prendre 10 photos de nuit.', levelName: 'Batman du Cardex 🦉'),
  ],
  GeneralAchievementIds.rarity: [
    AchievementTier(targetValue: 1, description: 'Capturer une marque de voiture non-populaire (rare ou insolite).', levelName: 'Oeil de Lynx'),
    AchievementTier(targetValue: 5, description: 'Capturer 5 marques rares.', levelName: "Chercheur d'Or"),
    AchievementTier(targetValue: 15, description: 'Capturer 15 marques de voitures rares.', levelName: 'Conservateur de Musée 🦄'),
  ],
  GeneralAchievementIds.precision: [
    AchievementTier(targetValue: 1, description: "Prendre une photo tellement nette que l'IA est sûre à plus de 90%.", levelName: 'Mise au point'),
    AchievementTier(targetValue: 5, description: 'Avoir 5 captures identifiées avec plus de 90% de confiance.', levelName: 'Cadreur Pro'),
    AchievementTier(targetValue: 15, description: 'Avoir 15 captures identifiées avec plus de 90% de confiance.', levelName: 'Perfectionniste 🎯'),
  ],
};

/// Nombre de succès généraux dont au moins un palier est atteint.
///
/// Même règle que l'écran Succès, qui considère un succès débloqué dès que son
/// premier palier est franchi.
int countUnlockedGeneralAchievements(GeneralAchievementMetrics metrics) {
  var unlocked = 0;
  for (final id in GeneralAchievementIds.all) {
    final tiers = kGeneralAchievementTiers[id]!;
    if (metrics[id] >= tiers.first.targetValue) unlocked++;
  }
  return unlocked;
}
