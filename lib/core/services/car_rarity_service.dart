import 'package:flutter/material.dart';
import '../models/car_specs.dart';
import '../database/brands_database.dart';
import '../repositories/collection_repository.dart';

enum CarRarityTier {
  legendary, // 🟡 Légendaire (Hypercars, Supercars, Classiques vintage rares > 150k€)
  epic,      // 🟣 Épique (Sportives / Prestige 300-500 ch)
  rare,      // 🔵 Rare (Berlines / Coupés premium 180-300 ch)
  common,    // 🟢 Commun (Mobiles du quotidien < 180 ch)
}

class CarRarityInfo {
  final CarRarityTier tier;
  final String label;
  final int overallRating; // 0-99 (OVR FUT)
  final String countryCode; // Code ISO 2 lettres pour le drapeau (ex: 'DE', 'IT', 'FR')
  final String countryFlag; // Drapeaux du pays constructeur (ex: 🇩🇪, 🇮🇹, 🇫🇷)
  final LinearGradient borderGradient;
  final LinearGradient bgGradient;
  /// Fond sombre teinté de la couleur de rareté — utilisé comme fond de carte collector
  final LinearGradient cardBgGradient;
  final Color badgeColor;
  final Color textColor;
  final String badgeIcon;

  // 6 Stats FUT Automobile sur 999 (générées par l'API)
  final int vitScore; // Vitesse Max sur 999
  final int accScore; // Accélération sur 999
  final int puiScore; // Puissance sur 999
  final int cylScore; // Cylindrée/Moteur sur 999
  final int valScore; // Valeur/Prix sur 999
  final int autScore; // Autonomie sur 999

  const CarRarityInfo({
    required this.tier,
    required this.label,
    required this.overallRating,
    required this.countryCode,
    required this.countryFlag,
    required this.borderGradient,
    required this.bgGradient,
    required this.cardBgGradient,
    required this.badgeColor,
    required this.textColor,
    required this.badgeIcon,
    required this.vitScore,
    required this.accScore,
    required this.puiScore,
    required this.cylScore,
    required this.valScore,
    required this.autScore,
  });
}

class CarRarityService {
  /// Obtient le code ISO à 2 lettres pour l'affichage de l'icône de drapeau
  static String getCountryCode(String brand) {
    final b = brand.toLowerCase();

    // Allemagne
    if (b.contains('mercedes') || b.contains('bmw') || b.contains('audi') || 
        b.contains('porsche') || b.contains('volkswagen') || b.contains('vw') || 
        b.contains('opel') || b.contains('smart') || b.contains('maybach') || 
        b.contains('alpina') || b.contains('ruf')) {
      return 'DE';
    }
    // Italie
    if (b.contains('ferrari') || b.contains('lamborghini') || b.contains('maserati') || 
        b.contains('alfa') || b.contains('fiat') || b.contains('pagani') || 
        b.contains('abarth') || b.contains('lancia')) {
      return 'IT';
    }
    // France
    if (b.contains('alpine') || b.contains('renault') || b.contains('peugeot') || 
        b.contains('citroën') || b.contains('citroen') || b.contains('bugatti') || b.contains('ds')) {
      return 'FR';
    }
    // Japon
    if (b.contains('toyota') || b.contains('nissan') || b.contains('honda') || 
        b.contains('mazda') || b.contains('subaru') || b.contains('lexus') || 
        b.contains('mitsubishi') || b.contains('suzuki') || b.contains('infiniti') || 
        b.contains('acura') || b.contains('daihatsu')) {
      return 'JP';
    }
    // USA
    if (b.contains('ford') || b.contains('chevrolet') || b.contains('dodge') || 
        b.contains('tesla') || b.contains('cadillac') || b.contains('corvette') || 
        b.contains('jeep') || b.contains('ram') || b.contains('gmc') || 
        b.contains('buick') || b.contains('lincoln') || b.contains('chrysler') || 
        b.contains('lucid') || b.contains('rivian') || b.contains('shelby') || 
        b.contains('hennessey') || b.contains('hummer') || b.contains('pontiac')) {
      return 'US';
    }
    // Royaume-Uni
    if (b.contains('aston') || b.contains('mclaren') || b.contains('bentley') || 
        b.contains('rolls') || b.contains('jaguar') || b.contains('land rover') || 
        b.contains('range rover') || b.contains('lotus') || b.contains('mini') || 
        b.contains('caterham') || b.contains('mg') || b.contains('vauxhall') || b.contains('morgan')) {
      return 'GB';
    }
    // Suède
    if (b.contains('volvo') || b.contains('saab') || b.contains('koenigsegg') || b.contains('polestar')) {
      return 'SE';
    }
    // Corée du Sud
    if (b.contains('hyundai') || b.contains('kia') || b.contains('genesis')) {
      return 'KR';
    }
    // Espagne
    if (b.contains('seat') || b.contains('cupra')) {
      return 'ES';
    }
    // République Tchèque
    if (b.contains('skoda') || b.contains('škoda')) {
      return 'CZ';
    }
    // Roumanie
    if (b.contains('dacia')) {
      return 'RO';
    }
    // Chine
    if (b.contains('byd') || b.contains('nio') || b.contains('xpeng') || 
        b.contains('geely') || b.contains('zeekr') || b.contains('lynk')) {
      return 'CN';
    }
    // Croatie
    if (b.contains('rimac')) {
      return 'HR';
    }
    // Autriche
    if (b.contains('ktm')) {
      return 'AT';
    }
    return 'FR';
  }

  /// Obtient le symbole drapeau
  static String getCountryFlag(String brand) {
    final code = getCountryCode(brand);
    return getCountryFlagEmoji(code);
  }

  /// Évalue la rareté et calcule les 6 statistiques FUT (sur 999)
  static CarRarityInfo evaluate({
    required String brand,
    required String model,
    CarEngineVariant? variant,
  }) {
    final cleanBrand = normalizeBrand(brand).toLowerCase();
    final cleanModel = model.toLowerCase();

    final countryCode = getCountryCode(cleanBrand);
    final countryFlag = getCountryFlag(cleanBrand);

    // 1. Extraire ou calculer les valeurs brutes
    final powerHp = _extractNumber(variant?.power) ?? 150;
    final topSpeedKm = _extractNumber(variant?.topSpeed) ?? 190;
    final zeroHundredSec = _extractDouble(variant?.zeroToHundred) ?? 8.5;
    final priceEur = _extractPriceInEur(variant?.launchPrice) ?? 30000;
    final year = _extractYear(variant?.releaseYear) ?? 2020;

    // Marques d'exception
    final isPrestigeBrand = cleanBrand.contains('ferrari') ||
        cleanBrand.contains('lamborghini') ||
        cleanBrand.contains('bugatti') ||
        cleanBrand.contains('porsche') ||
        cleanBrand.contains('mclaren') ||
        cleanBrand.contains('aston martin') ||
        cleanBrand.contains('bentley') ||
        cleanBrand.contains('rolls-royce') ||
        cleanBrand.contains('maserati') ||
        cleanBrand.contains('pagani') ||
        cleanBrand.contains('koenigsegg');

    final isVintageLegend = year > 0 && year <= 1995;

    // 2. Déterminer la rareté (priorité absolue à la réponse IA si fournie)
    CarRarityTier tier;
    final explicitRarity = variant?.rarity?.toLowerCase() ?? '';

    if (explicitRarity.contains('légendaire') || explicitRarity.contains('legendary') || explicitRarity.contains('gold')) {
      tier = CarRarityTier.legendary;
    } else if (explicitRarity.contains('épique') || explicitRarity.contains('epic') || explicitRarity.contains('epique') || explicitRarity.contains('violet')) {
      tier = CarRarityTier.epic;
    } else if (explicitRarity.contains('rare') || explicitRarity.contains('blue') || explicitRarity.contains('bleu')) {
      tier = CarRarityTier.rare;
    } else if (explicitRarity.contains('commun') || explicitRarity.contains('common') || explicitRarity.contains('green') || explicitRarity.contains('vert')) {
      tier = CarRarityTier.common;
    } else {
      // Calcul automatique basé sur la puissance et le prix si l'IA n'a pas spécifié la rareté
      if (powerHp >= 500 || priceEur >= 150000 || (isPrestigeBrand && (powerHp >= 400 || isVintageLegend))) {
        tier = CarRarityTier.legendary;
      } else if (powerHp >= 300 || priceEur >= 70000 || cleanModel.contains('amg') || cleanModel.contains('rs') || cleanModel.contains(' m3') || cleanModel.contains(' m5')) {
        tier = CarRarityTier.epic;
      } else if (powerHp >= 180 || priceEur >= 40000 || isPrestigeBrand) {
        tier = CarRarityTier.rare;
      } else {
        tier = CarRarityTier.common;
      }
    }

    // 3. Calculer les 4 notes principales FUT + 2 secondaires (max 999) selon les formules requises
    
    // A. Vitesse = vitesse réelle × 2
    final vitScore = (topSpeedKm * 2).clamp(0, 999).round();

    // B. Puissance = (2100 * puissance réelle) / (puissance réelle + 2200)
    final puiScore = ((2100.0 * powerHp) / (powerHp + 2200.0)).clamp(0, 999).round();

    // C. Valeur : Si < 100 000 € : prix / 200 ; Sinon : (prix / 2500) + 460
    final double rawVal = priceEur < 100000
        ? (priceEur / 200.0)
        : ((priceEur / 2500.0) + 460.0);
    final valScore = rawVal.clamp(0, 999).round();

    // D. Accélération :
    //    > 20s = 50
    //    Entre 11s et 20s : 100 - 50 * ((x - 11) / 9)^2
    //    <= 11s : 100 + 899 * ((11 - x) / 9)^2
    final double x = zeroHundredSec;
    double accRaw;
    if (x > 20.0) {
      accRaw = 50.0;
    } else if (x >= 11.0) {
      final double ratio = (x - 11.0) / 9.0;
      accRaw = 100.0 - 50.0 * (ratio * ratio);
    } else {
      final double ratio = (11.0 - x) / 9.0;
      accRaw = 100.0 + 899.0 * (ratio * ratio);
    }
    final accScore = accRaw.clamp(0, 999).round();

    // E. Note Finale (OVR) : Moyenne des 4 notes divisée par 10 et arrondie à l'unité en dessous (floor)
    final double avg4 = (vitScore + puiScore + valScore + accScore) / 4.0;
    final int ovr = (avg4 / 10.0).floor().clamp(10, 99);

    // F. Autonomie : Autonomie réelle de la voiture
    final rangeRaw = _extractNumber(variant?.range);
    final autScore = (variant?.futAut ?? rangeRaw ?? 500).clamp(0, 999);

    // G. Cylindrée : comme maintenant
    final cylRaw = _extractDouble(variant?.displacement);
    final cylScore = variant?.futCyl ?? (cylRaw != null ? (cylRaw * 220).clamp(200, 999).round() : 650);

    // 4. Configurer les dégradés Pantone épiques selon la rareté
    switch (tier) {
      case CarRarityTier.legendary:
        return CarRarityInfo(
          tier: tier,
          label: 'LÉGENDAIRE',
          overallRating: ovr,
          countryCode: countryCode,
          countryFlag: countryFlag,
          borderGradient: const LinearGradient(
            colors: [Color(0xFFFFF7AD), Color(0xFFFFD700), Color(0xFFD4AF37), Color(0xFF9A7B1C)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          bgGradient: const LinearGradient(
            colors: [Color(0xFFF7E695), Color(0xFFE2C458), Color(0xFFC7A22E)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          // Pantone 7407 C Gold Obsidian
          cardBgGradient: const LinearGradient(
            colors: [Color(0xFF2C2002), Color(0xFF1B1300), Color(0xFF0F0A00)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          badgeColor: const Color(0xFF4A3B06),
          textColor: const Color(0xFF2C2203),
          badgeIcon: '👑',
          vitScore: vitScore,
          accScore: accScore,
          puiScore: puiScore,
          cylScore: cylScore,
          valScore: valScore,
          autScore: autScore,
        );

      case CarRarityTier.epic:
        return CarRarityInfo(
          tier: tier,
          label: 'ÉPIQUE',
          overallRating: ovr,
          countryCode: countryCode,
          countryFlag: countryFlag,
          borderGradient: const LinearGradient(
            colors: [Color(0xFFF065FF), Color(0xFFC084FC), Color(0xFF9333EA), Color(0xFF6B21A8)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          bgGradient: const LinearGradient(
            colors: [Color(0xFFE899FB), Color(0xFFA855F7), Color(0xFF7E22CE)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          // Pantone Ultra Violet 18-3838 & Pantone 2096 C
          cardBgGradient: const LinearGradient(
            colors: [Color(0xFF2B073D), Color(0xFF180326), Color(0xFF0D0017)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          badgeColor: const Color(0xFF3B0764),
          textColor: const Color(0xFF2E0947),
          badgeIcon: '⚡',
          vitScore: vitScore,
          accScore: accScore,
          puiScore: puiScore,
          cylScore: cylScore,
          valScore: valScore,
          autScore: autScore,
        );

      case CarRarityTier.rare:
        return CarRarityInfo(
          tier: tier,
          label: 'RARE',
          overallRating: ovr,
          countryCode: countryCode,
          countryFlag: countryFlag,
          borderGradient: const LinearGradient(
            colors: [Color(0xFF38BDF8), Color(0xFF0284C7), Color(0xFF0369A1), Color(0xFF075985)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          bgGradient: const LinearGradient(
            colors: [Color(0xFF7DD3FC), Color(0xFF0284C7), Color(0xFF075985)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          // Pantone Classic Blue 19-4052 & Sapphire
          cardBgGradient: const LinearGradient(
            colors: [Color(0xFF041930), Color(0xFF010E1C), Color(0xFF000710)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          badgeColor: const Color(0xFF0C4A6E),
          textColor: const Color(0xFF082F49),
          badgeIcon: '💎',
          vitScore: vitScore,
          accScore: accScore,
          puiScore: puiScore,
          cylScore: cylScore,
          valScore: valScore,
          autScore: autScore,
        );

      case CarRarityTier.common:
        return CarRarityInfo(
          tier: tier,
          label: 'COMMUN',
          overallRating: ovr,
          countryCode: countryCode,
          countryFlag: countryFlag,
          borderGradient: const LinearGradient(
            colors: [Color(0xFF34D399), Color(0xFF10B981), Color(0xFF047857), Color(0xFF064E3B)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          bgGradient: const LinearGradient(
            colors: [Color(0xFF6EE7B7), Color(0xFF10B981), Color(0xFF047857)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          // Pantone Emerald 17-5641 Slate
          cardBgGradient: const LinearGradient(
            colors: [Color(0xFF0D2416), Color(0xFF07140B), Color(0xFF030A05)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          badgeColor: const Color(0xFF064E3B),
          textColor: const Color(0xFF022C22),
          badgeIcon: '☘️',
          vitScore: vitScore,
          accScore: accScore,
          puiScore: puiScore,
          cylScore: cylScore,
          valScore: valScore,
          autScore: autScore,
        );
    }
  }

  static int? _extractNumber(String? text) {
    if (text == null) return null;
    final reg = RegExp(r'\d+');
    final match = reg.firstMatch(text.replaceAll(' ', ''));
    if (match != null) {
      return int.tryParse(match.group(0) ?? '');
    }
    return null;
  }

  static int? _extractPriceInEur(String? text) {
    if (text == null) return null;
    final clean = text.replaceAll(' ', '');
    final reg = RegExp(r'\d+');
    final match = reg.firstMatch(clean);
    if (match == null) return null;
    final val = double.tryParse(match.group(0) ?? '');
    if (val == null) return null;
    if (text.contains('\$')) return (val * 0.92).round();
    if (text.contains('£')) return (val * 1.17).round();
    if (text.contains('¥')) return (val * 0.006).round();
    return val.round();
  }

  static double? _extractDouble(String? text) {
    if (text == null) return null;
    final cleaned = text.replaceAll(',', '.');
    final reg = RegExp(r'\d+(\.\d+)?');
    final match = reg.firstMatch(cleaned);
    if (match != null) {
      return double.tryParse(match.group(0) ?? '');
    }
    return null;
  }

  static int? _extractYear(String? text) {
    if (text == null) return null;
    final reg = RegExp(r'\b(19\d\d|20\d\d)\b');
    final match = reg.firstMatch(text);
    if (match != null) {
      return int.tryParse(match.group(0) ?? '');
    }
    return null;
  }
}
