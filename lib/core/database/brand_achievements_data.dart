/// Définition statique de tous les succès spécifiques aux marques automobiles.
///
/// Chaque succès est lié à un modèle précis d'une marque. Il est débloqué
/// lorsque l'IA détecte ce modèle sur une photo capturée par l'utilisateur.
library;

/// Rareté d'un succès de marque.
enum AchievementRarity {
  common,    // Modèles courants, faciles à trouver
  rare,      // Modèles notables, demandent un peu de chance
  epic,      // Modèles sportifs ou exclusifs
  legendary, // Voitures mythiques, extrêmement rares
}

/// Définition d'un succès de marque.
class BrandAchievementDef {
  final String id;
  final String brandName;
  final String targetModel;   // mot-clé à matcher dans CarModel.model (case-insensitive, contains)
  final String title;
  final String description;
  final String emoji;
  final AchievementRarity rarity;
  final List<String>? modelKeywords; // optionnel : liste de mots-clés (débloqué si l'un d'eux correspond)
  final bool? matchYearRange; // optionnel : si vrai, on essaie de détecter une année dans la plage
  final int? minYear;
  final int? maxYear;

  const BrandAchievementDef({
    required this.id,
    required this.brandName,
    required this.targetModel,
    required this.title,
    required this.description,
    required this.emoji,
    required this.rarity,
    this.modelKeywords,
    this.matchYearRange,
    this.minYear,
    this.maxYear,
  });
}

/// Base de données statique de tous les succès de marque.
/// Clé = nom de la marque (case-sensitive, doit correspondre à BrandInfo.name).
const Map<String, List<BrandAchievementDef>> kBrandAchievements = {

  // ══════════════════════════════════════════════════════════════════════
  // BMW
  // ══════════════════════════════════════════════════════════════════════
  // ══════════════════════════════════════════════════════════════════════
  // BMW
  // ══════════════════════════════════════════════════════════════════════
  'BMW': [
    BrandAchievementDef(
      id: 'bmw_m3', brandName: 'BMW', targetModel: 'M3',
      title: "L'Icône M", description: 'Photographiez une BMW M3',
      emoji: '🏁', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'bmw_i8', brandName: 'BMW', targetModel: 'i8',
      title: 'Vision du Futur', description: 'Photographiez une BMW i8',
      emoji: '🔮', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'bmw_dtm_legend', brandName: 'BMW', targetModel: '',
      title: 'Légende du DTM', description: 'Photographiez une BMW sportive classique (M1, E30, M3 CSL ou 2002 Turbo)',
      emoji: '🏆', rarity: AchievementRarity.epic,
      modelKeywords: ['M1', 'E30', 'CSL', '2002 Turbo'],
    ),
    BrandAchievementDef(
      id: 'bmw_electric_era', brandName: 'BMW', targetModel: '',
      title: 'L\'Ère Électrique', description: 'Photographiez une BMW 100% électrique moderne (iX, i4, i7, iX3)',
      emoji: '⚡', rarity: AchievementRarity.common,
      modelKeywords: ['iX', 'i4', 'i7', 'iX3'],
    ),
    BrandAchievementDef(
      id: 'bmw_vintage_90s', brandName: 'BMW', targetModel: '',
      title: 'Génération Années 90', description: 'Photographiez une BMW des années 1990 à 1999',
      emoji: '📼', rarity: AchievementRarity.rare,
      matchYearRange: true, minYear: 1990, maxYear: 1999,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // MERCEDES-BENZ
  // ══════════════════════════════════════════════════════════════════════
  'Mercedes-Benz': [
    BrandAchievementDef(
      id: 'mercedes_amg_gt', brandName: 'Mercedes-Benz', targetModel: 'AMG GT',
      title: "L'Étoile de Feu", description: 'Photographiez une Mercedes-AMG GT',
      emoji: '🔥', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'mercedes_classe_g', brandName: 'Mercedes-Benz', targetModel: 'Classe G',
      title: 'Le Commandant', description: 'Photographiez un Classe G (tout-terrain légendaire)',
      emoji: '🪖', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'mercedes_silver_arrows', brandName: 'Mercedes-Benz', targetModel: '',
      title: 'Flèche d\'Argent', description: 'Photographiez une Mercedes de course ou hypercar (SLS, SLR, CLK GTR, One)',
      emoji: '🥈', rarity: AchievementRarity.legendary,
      modelKeywords: ['SLS', 'SLR', 'CLK GTR', 'One'],
    ),
    BrandAchievementDef(
      id: 'mercedes_vintage', brandName: 'Mercedes-Benz', targetModel: '',
      title: 'Légende Classique', description: 'Photographiez une Mercedes d\'avant 1985 (ex: 300 SL, W123...)',
      emoji: '🏛️', rarity: AchievementRarity.epic,
      matchYearRange: true, minYear: 1900, maxYear: 1985,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // AUDI
  // ══════════════════════════════════════════════════════════════════════
  'Audi': [
    BrandAchievementDef(
      id: 'audi_rs6', brandName: 'Audi', targetModel: 'RS6',
      title: 'Avant Garde', description: 'Photographiez un break surpuissant Audi RS6',
      emoji: '🚀', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'audi_r8', brandName: 'Audi', targetModel: 'R8',
      title: 'Le Dernier Supercar', description: 'Photographiez le supercar de la marque : l\'Audi R8',
      emoji: '💎', rarity: AchievementRarity.legendary,
    ),
    BrandAchievementDef(
      id: 'audi_quattro_rally', brandName: 'Audi', targetModel: '',
      title: 'Légende du Groupe B', description: 'Photographiez une Audi Quattro historique (Quattro, Sport Quattro)',
      emoji: '🌲', rarity: AchievementRarity.epic,
      modelKeywords: ['Quattro', 'Sport Quattro'],
    ),
    BrandAchievementDef(
      id: 'audi_lemans_legacy', brandName: 'Audi', targetModel: '',
      title: 'Reine de l\'Endurance', description: 'Photographiez un modèle e-tron GT ou lié à l\'endurance',
      emoji: '🔋', rarity: AchievementRarity.rare,
      modelKeywords: ['e-tron GT', 'R18', 'LMP1'],
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // PORSCHE
  // ══════════════════════════════════════════════════════════════════════
  'Porsche': [
    BrandAchievementDef(
      id: 'porsche_911', brandName: 'Porsche', targetModel: '911',
      title: "L'Éternelle 911", description: 'Photographiez une mythique Porsche 911',
      emoji: '🏆', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'porsche_taycan', brandName: 'Porsche', targetModel: 'Taycan',
      title: 'Le Futur est Porsche', description: 'Photographiez une Porsche Taycan électrique',
      emoji: '⚡', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'porsche_vintage_classic', brandName: 'Porsche', targetModel: '',
      title: 'Esprit Vintage', description: 'Photographiez une Porsche classique d\'avant 1980 (356, 914, 917 ou Carrera RS)',
      emoji: '🎨', rarity: AchievementRarity.legendary,
      modelKeywords: ['356', '914', '917', 'Carrera RS 1973'],
    ),
    BrandAchievementDef(
      id: 'porsche_modern_gt', brandName: 'Porsche', targetModel: '',
      title: 'Arme de Piste', description: 'Photographiez une Porsche GT2, GT3 ou GT4',
      emoji: '🏁', rarity: AchievementRarity.epic,
      modelKeywords: ['GT2', 'GT3', 'GT4'],
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // FERRARI
  // ══════════════════════════════════════════════════════════════════════
  'Ferrari': [
    BrandAchievementDef(
      id: 'ferrari_f40', brandName: 'Ferrari', targetModel: 'F40',
      title: 'Le Graal Absolu', description: 'Photographiez une légendaire Ferrari F40',
      emoji: '👑', rarity: AchievementRarity.legendary,
    ),
    BrandAchievementDef(
      id: 'ferrari_cinema', brandName: 'Ferrari', targetModel: '',
      title: 'Star de Cinéma', description: 'Photographiez une Testarossa ou une 308 (Magnum / Miami Vice)',
      emoji: '🎬', rarity: AchievementRarity.epic,
      modelKeywords: ['Testarossa', '308 GTS', '512 TR'],
    ),
    BrandAchievementDef(
      id: 'ferrari_classic_era', brandName: 'Ferrari', targetModel: '',
      title: 'Cavallino Historique', description: 'Photographiez une Ferrari ancienne d\'avant 1990 (Dino, 250, 328...)',
      emoji: '🏛️', rarity: AchievementRarity.legendary,
      matchYearRange: true, minYear: 1950, maxYear: 1990,
    ),
    BrandAchievementDef(
      id: 'ferrari_v12_power', brandName: 'Ferrari', targetModel: '',
      title: 'Symphonie en V12', description: 'Photographiez une Ferrari à moteur V12 (812, LaFerrari, Enzo, 599, F12)',
      emoji: '🎼', rarity: AchievementRarity.legendary,
      modelKeywords: ['812', 'LaFerrari', 'Enzo', '599', 'F12'],
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // LAMBORGHINI
  // ══════════════════════════════════════════════════════════════════════
  'Lamborghini': [
    BrandAchievementDef(
      id: 'lambo_aventador', brandName: 'Lamborghini', targetModel: 'Aventador',
      title: 'Le Taureau Furieux', description: 'Photographiez une Lamborghini Aventador',
      emoji: '🐂', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'lambo_huracan', brandName: 'Lamborghini', targetModel: 'Huracán',
      title: 'Tempête Jaune', description: 'Photographiez une Lamborghini Huracán',
      emoji: '🌪️', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'lambo_urus', brandName: 'Lamborghini', targetModel: 'Urus',
      title: 'Super SUV', description: 'Photographiez un Lamborghini Urus',
      emoji: '🦬', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'lambo_revuelto', brandName: 'Lamborghini', targetModel: 'Revuelto',
      title: 'Nouveau Monde', description: 'Photographiez une Lamborghini Revuelto',
      emoji: '🌍', rarity: AchievementRarity.legendary,
    ),
    BrandAchievementDef(
      id: 'lambo_countach', brandName: 'Lamborghini', targetModel: 'Countach',
      title: 'Nostalgie Pure', description: 'Photographiez une Lamborghini Countach',
      emoji: '📼', rarity: AchievementRarity.legendary,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // TOYOTA
  // ══════════════════════════════════════════════════════════════════════
  'Toyota': [
    BrandAchievementDef(
      id: 'toyota_supra', brandName: 'Toyota', targetModel: 'Supra',
      title: 'Le Retour du Samouraï', description: 'Photographiez une Toyota Supra',
      emoji: '⛩️', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'toyota_vintage_classic', brandName: 'Toyota', targetModel: '',
      title: 'Ancêtre Nippon', description: 'Photographiez une Toyota d\'avant 1990 (Celica, MR2 AE86)',
      emoji: '🇯🇵', rarity: AchievementRarity.epic,
      modelKeywords: ['AE86', 'Celica', 'MR2'],
    ),
    BrandAchievementDef(
      id: 'toyota_rally_champs', brandName: 'Toyota', targetModel: '',
      title: 'Championne du WRC', description: 'Photographiez une Celica GT-Four ou une GR Yaris',
      emoji: '🏆', rarity: AchievementRarity.epic,
      modelKeywords: ['Celica GT-Four', 'GR Yaris', 'Yaris WRC'],
    ),
    BrandAchievementDef(
      id: 'toyota_gr_yaris', brandName: 'Toyota', targetModel: 'GR Yaris',
      title: 'Pocket Rocket', description: 'Photographiez une Toyota GR Yaris',
      emoji: '🚀', rarity: AchievementRarity.epic,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // VOLKSWAGEN
  // ══════════════════════════════════════════════════════════════════════
  'Volkswagen': [
    BrandAchievementDef(
      id: 'vw_golf_gti', brandName: 'Volkswagen', targetModel: 'Golf GTI',
      title: 'La Référence', description: 'Photographiez une Volkswagen Golf GTI',
      emoji: '🏅', rarity: AchievementRarity.common,
    ),
    BrandAchievementDef(
      id: 'vw_golf_r', brandName: 'Volkswagen', targetModel: 'Golf R',
      title: 'Le Loup', description: 'Photographiez une Volkswagen Golf R',
      emoji: '🐺', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'vw_id4', brandName: 'Volkswagen', targetModel: 'ID.4',
      title: 'Volks Électrique', description: 'Photographiez une Volkswagen ID.4',
      emoji: '🔌', rarity: AchievementRarity.common,
    ),
    BrandAchievementDef(
      id: 'vw_touareg', brandName: 'Volkswagen', targetModel: 'Touareg',
      title: 'Le Voyageur', description: 'Photographiez un Volkswagen Touareg',
      emoji: '🧭', rarity: AchievementRarity.common,
    ),
  ],

  // RENAULT
  // ══════════════════════════════════════════════════════════════════════
  'Renault': [
    BrandAchievementDef(
      id: 'renault_megane_rs', brandName: 'Renault', targetModel: 'Mégane RS',
      title: 'La Française Sportive', description: 'Photographiez une sportive de renom : la Renault Mégane RS',
      emoji: '🇫🇷', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'renault_alpine_a110', brandName: 'Renault', targetModel: 'A110',
      title: 'Made in Dieppe', description: 'Photographiez la célèbre berlinette Alpine A110',
      emoji: '🏔️', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'renault_populaires', brandName: 'Renault', targetModel: '',
      title: 'Les Petites Populaires', description: 'Photographiez une citadine Renault (Clio, Twingo, Zoe, Renault 5)',
      emoji: '🚗', rarity: AchievementRarity.common,
      modelKeywords: ['Clio', 'Twingo', 'Zoe', 'Renault 5', 'R5'],
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // PEUGEOT
  // ══════════════════════════════════════════════════════════════════════
  'Peugeot': [
    BrandAchievementDef(
      id: 'peugeot_cinema', brandName: 'Peugeot', targetModel: '',
      title: 'Légende du Cinéma Français', description: 'Photographiez une Peugeot 406 ou 407 (les voitures emblématiques de TAXI)',
      emoji: '🎬', rarity: AchievementRarity.epic,
      modelKeywords: ['406', '407'],
    ),
    BrandAchievementDef(
      id: 'peugeot_golden_age', brandName: 'Peugeot', targetModel: '',
      title: 'Âge d\'Or des Années 80/90', description: 'Photographiez un modèle historique populaire (205, 405, 306, 106)',
      emoji: '🦁', rarity: AchievementRarity.rare,
      modelKeywords: ['205', '405', '306', '106'],
    ),
    BrandAchievementDef(
      id: 'peugeot_electric', brandName: 'Peugeot', targetModel: '',
      title: 'Rugissement Électrique', description: 'Photographiez une Peugeot électrique moderne (e-208, e-2008, e-3008)',
      emoji: '⚡', rarity: AchievementRarity.common,
      modelKeywords: ['e-208', 'e-2008', 'e-3008', 'e-308'],
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // TESLA
  // ══════════════════════════════════════════════════════════════════════
  'Tesla': [
    BrandAchievementDef(
      id: 'tesla_model_s', brandName: 'Tesla', targetModel: 'Model S',
      title: 'Le Pionnier', description: 'Photographiez une Tesla Model S',
      emoji: '🔋', rarity: AchievementRarity.common,
    ),
    BrandAchievementDef(
      id: 'tesla_model_3', brandName: 'Tesla', targetModel: 'Model 3',
      title: 'La Révolution', description: 'Photographiez une Tesla Model 3',
      emoji: '⚡', rarity: AchievementRarity.common,
    ),
    BrandAchievementDef(
      id: 'tesla_model_x', brandName: 'Tesla', targetModel: 'Model X',
      title: "L'Aigle Électrique", description: 'Photographiez une Tesla Model X',
      emoji: '🦅', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'tesla_cybertruck', brandName: 'Tesla', targetModel: 'Cybertruck',
      title: 'Science-Fiction', description: 'Photographiez un Tesla Cybertruck',
      emoji: '🤖', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'tesla_roadster', brandName: 'Tesla', targetModel: 'Roadster',
      title: 'Le Premier Éclair', description: 'Photographiez un Tesla Roadster',
      emoji: '🌩️', rarity: AchievementRarity.legendary,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // FORD
  // ══════════════════════════════════════════════════════════════════════
  'Ford': [
    BrandAchievementDef(
      id: 'ford_gt', brandName: 'Ford', targetModel: 'GT',
      title: 'Le Mans Legend', description: 'Photographiez une légendaire Ford GT / GT40',
      emoji: '🏁', rarity: AchievementRarity.legendary,
    ),
    BrandAchievementDef(
      id: 'ford_hollywood_star', brandName: 'Ford', targetModel: '',
      title: 'Star d\'Hollywood', description: 'Photographiez une Mustang classique ou une Gran Torino',
      emoji: '🎬', rarity: AchievementRarity.epic,
      modelKeywords: ['Gran Torino', 'Mustang 1965', 'Mustang 1967', 'Mustang 1968', 'Mustang Eleanor'],
    ),
    BrandAchievementDef(
      id: 'ford_rally_legends', brandName: 'Ford', targetModel: '',
      title: 'Légende des Rallyes', description: 'Photographiez une Ford sportive (Escort RS, Focus RS, Cosworth)',
      emoji: '🌲', rarity: AchievementRarity.epic,
      modelKeywords: ['Cosworth', 'Focus RS', 'Escort RS', 'Escort Cosworth'],
    ),
    BrandAchievementDef(
      id: 'ford_f150', brandName: 'Ford', targetModel: 'F-150',
      title: 'Le Titan Américain', description: 'Photographiez un pick-up Ford F-150',
      emoji: '🦅', rarity: AchievementRarity.common,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // NISSAN
  // ══════════════════════════════════════════════════════════════════════
  'Nissan': [
    BrandAchievementDef(
      id: 'nissan_gtr', brandName: 'Nissan', targetModel: 'GT-R',
      title: 'Godzilla', description: 'Photographiez une Nissan GT-R',
      emoji: '🦖', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'nissan_z', brandName: 'Nissan', targetModel: '370Z',
      title: 'Le Z Éternel', description: 'Photographiez une Nissan 370Z ou Z',
      emoji: '💤', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'nissan_skyline', brandName: 'Nissan', targetModel: 'Skyline',
      title: 'Légende JDM', description: 'Photographiez une Nissan Skyline',
      emoji: '🌆', rarity: AchievementRarity.legendary,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // HONDA
  // ══════════════════════════════════════════════════════════════════════
  'Honda': [
    BrandAchievementDef(
      id: 'honda_civic_type_r', brandName: 'Honda', targetModel: 'Civic Type R',
      title: 'La Fureur Rouge', description: 'Photographiez une Honda Civic Type R',
      emoji: '🔴', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'honda_nsx', brandName: 'Honda', targetModel: 'NSX',
      title: 'Le Supercar Japonais', description: 'Photographiez une Honda NSX',
      emoji: '🏎️', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'honda_s2000', brandName: 'Honda', targetModel: 'S2000',
      title: 'Roadster Parfait', description: 'Photographiez une Honda S2000',
      emoji: '🌸', rarity: AchievementRarity.epic,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // BUGATTI
  // ══════════════════════════════════════════════════════════════════════
  'Bugatti': [
    BrandAchievementDef(
      id: 'bugatti_chiron', brandName: 'Bugatti', targetModel: 'Chiron',
      title: 'Roi de la Vitesse', description: 'Photographiez une Bugatti Chiron',
      emoji: '👑', rarity: AchievementRarity.legendary,
    ),
    BrandAchievementDef(
      id: 'bugatti_veyron', brandName: 'Bugatti', targetModel: 'Veyron',
      title: 'Le Mythe Vivant', description: 'Photographiez une Bugatti Veyron',
      emoji: '🏛️', rarity: AchievementRarity.legendary,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // PAGANI
  // ══════════════════════════════════════════════════════════════════════
  'Pagani': [
    BrandAchievementDef(
      id: 'pagani_huayra', brandName: 'Pagani', targetModel: 'Huayra',
      title: "L'Art Roulant", description: 'Photographiez une Pagani Huayra',
      emoji: '🎭', rarity: AchievementRarity.legendary,
    ),
    BrandAchievementDef(
      id: 'pagani_zonda', brandName: 'Pagani', targetModel: 'Zonda',
      title: 'Symphonie Mécanique', description: 'Photographiez une Pagani Zonda',
      emoji: '🎼', rarity: AchievementRarity.legendary,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // KOENIGSEGG
  // ══════════════════════════════════════════════════════════════════════
  'Koenigsegg': [
    BrandAchievementDef(
      id: 'koenigsegg_jesko', brandName: 'Koenigsegg', targetModel: 'Jesko',
      title: "L'Absolu Suédois", description: 'Photographiez une Koenigsegg Jesko',
      emoji: '🇸🇪', rarity: AchievementRarity.legendary,
    ),
    BrandAchievementDef(
      id: 'koenigsegg_agera', brandName: 'Koenigsegg', targetModel: 'Agera',
      title: 'Ghost Nordique', description: 'Photographiez une Koenigsegg Agera',
      emoji: '👻', rarity: AchievementRarity.legendary,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // MCLAREN
  // ══════════════════════════════════════════════════════════════════════
  'McLaren': [
    BrandAchievementDef(
      id: 'mclaren_p1', brandName: 'McLaren', targetModel: 'P1',
      title: 'La Trinité Ultime', description: 'Photographiez une McLaren P1',
      emoji: '🔱', rarity: AchievementRarity.legendary,
    ),
    BrandAchievementDef(
      id: 'mclaren_720s', brandName: 'McLaren', targetModel: '720S',
      title: 'Super Série', description: 'Photographiez une McLaren 720S',
      emoji: '🏎️', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'mclaren_senna', brandName: 'McLaren', targetModel: 'Senna',
      title: "L'Héritage du Maître", description: 'Photographiez une McLaren Senna',
      emoji: '🌟', rarity: AchievementRarity.legendary,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // ROLLS-ROYCE
  // ══════════════════════════════════════════════════════════════════════
  'Rolls-Royce': [
    BrandAchievementDef(
      id: 'rr_phantom', brandName: 'Rolls-Royce', targetModel: 'Phantom',
      title: 'Le Palais Roulant', description: 'Photographiez une Rolls-Royce Phantom',
      emoji: '🏰', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'rr_ghost', brandName: 'Rolls-Royce', targetModel: 'Ghost',
      title: 'Silence Absolu', description: 'Photographiez une Rolls-Royce Ghost',
      emoji: '🤫', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'rr_cullinan', brandName: 'Rolls-Royce', targetModel: 'Cullinan',
      title: 'Sommet du Luxe', description: 'Photographiez un Rolls-Royce Cullinan',
      emoji: '💎', rarity: AchievementRarity.rare,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // BENTLEY
  // ══════════════════════════════════════════════════════════════════════
  'Bentley': [
    BrandAchievementDef(
      id: 'bentley_continental_gt', brandName: 'Bentley', targetModel: 'Continental GT',
      title: 'Grand Tourisme Ultime', description: 'Photographiez une Bentley Continental GT',
      emoji: '🎖️', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'bentley_bentayga', brandName: 'Bentley', targetModel: 'Bentayga',
      title: 'Le SUV des Rois', description: 'Photographiez un Bentley Bentayga',
      emoji: '🫅', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'bentley_flying_spur', brandName: 'Bentley', targetModel: 'Flying Spur',
      title: "Gentleman's Express", description: 'Photographiez une Bentley Flying Spur',
      emoji: '🎓', rarity: AchievementRarity.rare,
    ),
  ],

  // ASTON MARTIN
  // ══════════════════════════════════════════════════════════════════════
  'Aston Martin': [
    BrandAchievementDef(
      id: 'am_bond_agent', brandName: 'Aston Martin', targetModel: '',
      title: 'Au Service de Sa Majesté', description: 'Photographiez la célèbre DB5 de James Bond ou une DBS',
      emoji: '🕵️', rarity: AchievementRarity.legendary,
      modelKeywords: ['DB5', 'DBS', 'V12 Vanquish', 'DB9'],
    ),
    BrandAchievementDef(
      id: 'am_valkyrie', brandName: 'Aston Martin', targetModel: 'Valkyrie',
      title: 'Hypercar Mythique', description: 'Photographiez une Aston Martin Valkyrie ou Vulcan',
      emoji: '⚔️', rarity: AchievementRarity.legendary,
      modelKeywords: ['Valkyrie', 'Vulcan', 'Valour'],
    ),
    BrandAchievementDef(
      id: 'am_vantage', brandName: 'Aston Martin', targetModel: 'Vantage',
      title: 'Le Missile Britannique', description: 'Photographiez un coupé Vantage ou DB11',
      emoji: '🎯', rarity: AchievementRarity.rare,
      modelKeywords: ['Vantage', 'DB11', 'DB12'],
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // MASERATI
  // ══════════════════════════════════════════════════════════════════════
  'Maserati': [
    BrandAchievementDef(
      id: 'maserati_mc20', brandName: 'Maserati', targetModel: 'MC20',
      title: 'Le Trident Renait', description: 'Photographiez une Maserati MC20',
      emoji: '🔱', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'maserati_ghibli', brandName: 'Maserati', targetModel: 'Ghibli',
      title: "Vent d'Italie", description: 'Photographiez une Maserati Ghibli',
      emoji: '💨', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'maserati_levante', brandName: 'Maserati', targetModel: 'Levante',
      title: 'Le SUV au Trident', description: 'Photographiez un Maserati Levante',
      emoji: '🌬️', rarity: AchievementRarity.common,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // JAGUAR
  // ══════════════════════════════════════════════════════════════════════
  'Jaguar': [
    BrandAchievementDef(
      id: 'jaguar_f_type', brandName: 'Jaguar', targetModel: 'F-Type',
      title: 'Le Félin', description: 'Photographiez une Jaguar F-Type',
      emoji: '🐆', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'jaguar_e_type', brandName: 'Jaguar', targetModel: 'E-Type',
      title: 'Beauté Éternelle', description: 'Photographiez une Jaguar E-Type',
      emoji: '🖼️', rarity: AchievementRarity.legendary,
    ),
    BrandAchievementDef(
      id: 'jaguar_i_pace', brandName: 'Jaguar', targetModel: 'I-Pace',
      title: 'Le Félin Électrique', description: 'Photographiez une Jaguar I-Pace',
      emoji: '⚡', rarity: AchievementRarity.rare,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // CHEVROLET
  // ══════════════════════════════════════════════════════════════════════
  'Chevrolet': [
    BrandAchievementDef(
      id: 'chevy_corvette', brandName: 'Chevrolet', targetModel: 'Corvette',
      title: 'American Dream', description: 'Photographiez une Chevrolet Corvette',
      emoji: '🇺🇸', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'chevy_camaro', brandName: 'Chevrolet', targetModel: 'Camaro',
      title: 'Muscle & Glory', description: 'Photographiez une Chevrolet Camaro',
      emoji: '💪', rarity: AchievementRarity.rare,
    ),
  ],

  // DODGE
  // ══════════════════════════════════════════════════════════════════════
  'Dodge': [
    BrandAchievementDef(
      id: 'dodge_challenger', brandName: 'Dodge', targetModel: 'Challenger',
      title: 'Le Dernier Muscle Car', description: 'Photographiez une Dodge Challenger',
      emoji: '🦾', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'dodge_viper', brandName: 'Dodge', targetModel: 'Viper',
      title: 'Venin Américain', description: 'Photographiez la surpuissante Dodge Viper V10',
      emoji: '🐍', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'dodge_fast_furious', brandName: 'Dodge', targetModel: '',
      title: 'Star de Fast & Furious', description: 'Photographiez une Dodge Charger classique des années 60/70',
      emoji: '🎬', rarity: AchievementRarity.legendary,
      modelKeywords: ['Charger 1968', 'Charger 1969', 'Charger 1970', 'Charger R/T'],
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // SUBARU
  // ══════════════════════════════════════════════════════════════════════
  'Subaru': [
    BrandAchievementDef(
      id: 'subaru_wrx_sti', brandName: 'Subaru', targetModel: 'WRX',
      title: 'Rally Legend', description: 'Photographiez une Subaru WRX STI',
      emoji: '🌧️', rarity: AchievementRarity.rare,
    ),
    BrandAchievementDef(
      id: 'subaru_brz', brandName: 'Subaru', targetModel: 'BRZ',
      title: 'Le Boxer Pur', description: 'Photographiez une Subaru BRZ',
      emoji: '🥊', rarity: AchievementRarity.common,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // MAZDA
  // ══════════════════════════════════════════════════════════════════════
  'Mazda': [
    BrandAchievementDef(
      id: 'mazda_mx5', brandName: 'Mazda', targetModel: 'MX-5',
      title: 'Le Sourire de la Route', description: 'Photographiez une Mazda MX-5',
      emoji: '😊', rarity: AchievementRarity.common,
    ),
    BrandAchievementDef(
      id: 'mazda_rx7', brandName: 'Mazda', targetModel: 'RX-7',
      title: 'Rotary Spirit', description: 'Photographiez une Mazda RX-7',
      emoji: '🌀', rarity: AchievementRarity.legendary,
    ),
    BrandAchievementDef(
      id: 'mazda_rx8', brandName: 'Mazda', targetModel: 'RX-8',
      title: "L'Héritage Wankel", description: 'Photographiez une Mazda RX-8',
      emoji: '🔄', rarity: AchievementRarity.epic,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // HYUNDAI
  // ══════════════════════════════════════════════════════════════════════
  'Hyundai': [
    BrandAchievementDef(
      id: 'hyundai_ioniq5', brandName: 'Hyundai', targetModel: 'Ioniq 5',
      title: 'Design Rétrofutur', description: 'Photographiez une Hyundai Ioniq 5',
      emoji: '🔲', rarity: AchievementRarity.common,
    ),
    BrandAchievementDef(
      id: 'hyundai_n_vision', brandName: 'Hyundai', targetModel: 'N Vision',
      title: 'Hyundai Sport', description: 'Photographiez une Hyundai N Vision 74',
      emoji: '🏎️', rarity: AchievementRarity.epic,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // ALFA ROMEO
  // ══════════════════════════════════════════════════════════════════════
  'Alfa Romeo': [
    BrandAchievementDef(
      id: 'alfa_giulia_qv', brandName: 'Alfa Romeo', targetModel: 'Giulia Quadrifoglio',
      title: 'Cœur de Course', description: 'Photographiez une Alfa Romeo Giulia Quadrifoglio',
      emoji: '🍀', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'alfa_4c', brandName: 'Alfa Romeo', targetModel: '4C',
      title: 'Le Diamant Italien', description: 'Photographiez une Alfa Romeo 4C',
      emoji: '💎', rarity: AchievementRarity.epic,
    ),
    BrandAchievementDef(
      id: 'alfa_tonale', brandName: 'Alfa Romeo', targetModel: 'Tonale',
      title: 'Renaissance', description: 'Photographiez une Alfa Romeo Tonale',
      emoji: '🌅', rarity: AchievementRarity.common,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // CITROËN
  // ══════════════════════════════════════════════════════════════════════
  'Citroën': [
    BrandAchievementDef(
      id: 'citroen_ds_presidential', brandName: 'Citroën', targetModel: '',
      title: 'Voiture Présidentielle', description: 'Photographiez une DS historique ou une SM',
      emoji: '👑', rarity: AchievementRarity.legendary,
      modelKeywords: ['DS 19', 'DS 21', 'DS 23', 'SM'],
    ),
    BrandAchievementDef(
      id: 'citroen_popular_rev', brandName: 'Citroën', targetModel: '',
      title: 'La Révolution Populaire', description: 'Photographiez un modèle historique populaire (2CV, Dyane, Méhari)',
      emoji: '🚜', rarity: AchievementRarity.epic,
      modelKeywords: ['2CV', '2 CV', 'Dyane', 'Méhari'],
    ),
    BrandAchievementDef(
      id: 'citroen_ami', brandName: 'Citroën', targetModel: 'Ami',
      title: 'La Mini Citadine', description: 'Photographiez la mini citadine électrique : la Citroën Ami',
      emoji: '🚗', rarity: AchievementRarity.common,
    ),
  ],

  // ══════════════════════════════════════════════════════════════════════
  // LEXUS
  // ══════════════════════════════════════════════════════════════════════
  'Lexus': [
    BrandAchievementDef(
      id: 'lexus_lfa', brandName: 'Lexus', targetModel: 'LFA',
      title: 'Le Supersonique', description: 'Photographiez une Lexus LFA',
      emoji: '🎵', rarity: AchievementRarity.legendary,
    ),
    BrandAchievementDef(
      id: 'lexus_lc', brandName: 'Lexus', targetModel: 'LC',
      title: 'Le Coupé Nippon', description: 'Photographiez une Lexus LC',
      emoji: '🗾', rarity: AchievementRarity.rare,
    ),
  ],
};

/// Nombre total de succès de marque définis.
int get kTotalBrandAchievements =>
    kBrandAchievements.values.fold<int>(0, (sum, list) => sum + list.length);
