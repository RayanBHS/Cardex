/// Représente les spécifications d'une motorisation spécifique d'un modèle.
class CarEngineVariant {
  final String name;           // Ex: "CLA 200", "CLA 250", "CLA 45 AMG"
  final String description;    // Court paragraphe de présentation
  final String? releaseYear;   // Ex: "2019" ou "2019 - 2024"
  final String? launchPrice;   // Ex: "31 900 €" ou null si inconnu
  final String? topSpeed;      // Ex: "250 km/h" ou null
  final String? zeroToHundred; // Ex: "4.0 s" ou null
  final String? fuelType;      // Ex: "Essence", "Diesel", "Hybride", "Électrique"
  final String? power;         // Ex: "200 ch"
  final String? weight;        // Ex: "1 450 kg" ou null
  final String? displacement;  // Ex: "2.0 l" — uniquement thermique/hybride
  final String? range;         // Ex: "580 km" — uniquement électrique/PHEV
  final String? rarity;        // Ex: "Légendaire", "Épique", "Rare", "Commun"
  final int? overallRating;    // Ex: 88 (Note OVR 0-99)

  // 6 Stats FUT Automobile sur 999 générées par l'API
  final int? futVit; // Vitesse sur 999 (ex: 315)
  final int? futAcc; // Accélération sur 999 (ex: 850)
  final int? futPui; // Puissance sur 999 (ex: 639)
  final int? futCyl; // Cylindrée/Moteur sur 999 (ex: 750)
  final int? futVal; // Valeur sur 999 (ex: 890)
  final int? futAut; // Autonomie sur 999 (ex: 720)

  const CarEngineVariant({
    required this.name,
    required this.description,
    this.releaseYear,
    this.launchPrice,
    this.topSpeed,
    this.zeroToHundred,
    this.fuelType,
    this.power,
    this.weight,
    this.displacement,
    this.range,
    this.rarity,
    this.overallRating,
    this.futVit,
    this.futAcc,
    this.futPui,
    this.futCyl,
    this.futVal,
    this.futAut,
  });

  factory CarEngineVariant.fromJson(Map<String, dynamic> json) {
    int? parsedRating;
    final rawRating = json['overall_rating'] ?? json['ovr'] ?? json['rating'];
    if (rawRating != null) {
      if (rawRating is num) {
        parsedRating = rawRating.toInt();
      } else {
        parsedRating = int.tryParse(rawRating.toString());
      }
    }

    int? parseInt(dynamic val) {
      if (val == null) return null;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString().replaceAll(RegExp(r'[^\d]'), ''));
    }

    return CarEngineVariant(
      name: (json['name'] as String? ?? '').trim(),
      description: (json['description'] as String? ?? '').trim(),
      releaseYear: (json['release_year'] as String?)?.trim() ??
          (json['production_years'] as String?)?.trim() ??
          (json['year'] as String?)?.trim(),
      launchPrice: (json['launch_price'] as String?)?.trim(),
      topSpeed: (json['top_speed'] as String?)?.trim(),
      zeroToHundred: (json['zero_to_hundred'] as String?)?.trim(),
      fuelType: (json['fuel_type'] as String?)?.trim(),
      power: (json['power'] as String?)?.trim(),
      weight: (json['weight'] as String?)?.trim(),
      displacement: (json['displacement'] as String?)?.trim(),
      range: (json['range'] as String?)?.trim(),
      rarity: (json['rarity'] as String?)?.trim(),
      overallRating: parsedRating,
      futVit: parseInt(json['fut_vit'] ?? json['vit']),
      futAcc: parseInt(json['fut_acc'] ?? json['acc']),
      futPui: parseInt(json['fut_pui'] ?? json['pui']),
      futCyl: parseInt(json['fut_cyl'] ?? json['cyl']),
      futVal: parseInt(json['fut_val'] ?? json['val']),
      futAut: parseInt(json['fut_aut'] ?? json['aut']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'description': description,
      'release_year': releaseYear,
      'launch_price': launchPrice,
      'top_speed': topSpeed,
      'zero_to_hundred': zeroToHundred,
      'fuel_type': fuelType,
      'power': power,
      'weight': weight,
      'displacement': displacement,
      'range': range,
      'rarity': rarity,
      'overall_rating': overallRating,
      'fut_vit': futVit,
      'fut_acc': futAcc,
      'fut_pui': futPui,
      'fut_cyl': futCyl,
      'fut_val': futVal,
      'fut_aut': futAut,
    };
  }
}

/// Ensemble des spécifications d'un modèle de voiture,
/// potentiellement avec plusieurs motorisations.
class CarSpecs {
  final String brand;
  final String model;
  final List<CarEngineVariant> variants;
  final String? provider;

  const CarSpecs({
    required this.brand,
    required this.model,
    required this.variants,
    this.provider,
  });
}
