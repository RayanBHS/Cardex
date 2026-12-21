import 'package:cardex/core/services/general_achievements.dart';
import 'package:flutter_test/flutter_test.dart';

GeneralAchievementMetrics metrics({
  int captures = 0,
  int countries = 0,
  int continents = 0,
  int trinity = 0,
  int italian = 0,
  int eco = 0,
  int offroad = 0,
  int speed = 0,
  int loyalty = 0,
  int night = 0,
  int rarity = 0,
  int precision = 0,
}) =>
    GeneralAchievementMetrics(
      totalCaptures: captures,
      distinctCountries: countries,
      distinctContinents: continents,
      trinityCount: trinity,
      italianDreamCount: italian,
      electricCount: eco,
      offroadCount: offroad,
      sportsCount: speed,
      maxBrandCaptures: loyalty,
      nightCount: night,
      rareCount: rarity,
      precisionCount: precision,
    );

void main() {
  test('chaque succes a des paliers, strictement croissants', () {
    for (final id in GeneralAchievementIds.all) {
      final tiers = kGeneralAchievementTiers[id];
      expect(tiers, isNotNull, reason: '$id doit avoir des paliers');
      expect(tiers!, isNotEmpty);
      for (var i = 1; i < tiers.length; i++) {
        expect(tiers[i].targetValue, greaterThan(tiers[i - 1].targetValue),
            reason: 'paliers de $id dans le desordre');
      }
    }
  });

  test('chaque identifiant expose bien sa metrique', () {
    // Un identifiant absent de l'operateur [] renverrait 0 en silence, donc un
    // succes qui ne se debloque jamais.
    for (final id in GeneralAchievementIds.all) {
      final tiers = kGeneralAchievementTiers[id]!;
      final atteint = <String, int>{id: tiers.last.targetValue};
      final m = GeneralAchievementMetrics(
        totalCaptures: atteint[GeneralAchievementIds.captures] ?? 0,
        distinctCountries: atteint[GeneralAchievementIds.countries] ?? 0,
        distinctContinents: atteint[GeneralAchievementIds.continents] ?? 0,
        trinityCount: atteint[GeneralAchievementIds.trinity] ?? 0,
        italianDreamCount: atteint[GeneralAchievementIds.italianDream] ?? 0,
        electricCount: atteint[GeneralAchievementIds.eco] ?? 0,
        offroadCount: atteint[GeneralAchievementIds.offroad] ?? 0,
        sportsCount: atteint[GeneralAchievementIds.speed] ?? 0,
        maxBrandCaptures: atteint[GeneralAchievementIds.loyalty] ?? 0,
        nightCount: atteint[GeneralAchievementIds.night] ?? 0,
        rareCount: atteint[GeneralAchievementIds.rarity] ?? 0,
        precisionCount: atteint[GeneralAchievementIds.precision] ?? 0,
      );
      expect(m[id], tiers.last.targetValue,
          reason: 'la metrique de $id n est pas cablee');
      expect(countUnlockedGeneralAchievements(m), 1,
          reason: '$id seul devrait compter pour 1');
    }
  });

  group('countUnlockedGeneralAchievements', () {
    test('vaut zero sur une collection vide', () {
      expect(countUnlockedGeneralAchievements(metrics()), 0);
    });

    test('une seule capture debloque le succes de capture', () {
      expect(countUnlockedGeneralAchievements(metrics(captures: 1)), 1);
    });

    test('applique le premier palier, pas une valeur en dur', () {
      // La Sainte Trinite exige 3, le Reve Italien 2, la Fidelite 3 : des
      // seuils que l'ecran Marques recopiait auparavant a la main.
      expect(countUnlockedGeneralAchievements(metrics(trinity: 2)), 0);
      expect(countUnlockedGeneralAchievements(metrics(trinity: 3)), 1);
      expect(countUnlockedGeneralAchievements(metrics(italian: 1)), 0);
      expect(countUnlockedGeneralAchievements(metrics(italian: 2)), 1);
      expect(countUnlockedGeneralAchievements(metrics(loyalty: 2)), 0);
      expect(countUnlockedGeneralAchievements(metrics(loyalty: 3)), 1);
      expect(countUnlockedGeneralAchievements(metrics(countries: 1)), 0);
      expect(countUnlockedGeneralAchievements(metrics(countries: 2)), 1);
    });

    test('additionne les succes independamment', () {
      final m = metrics(
        captures: 40,
        countries: 5,
        continents: 3,
        trinity: 3,
        italian: 2,
        eco: 4,
        offroad: 1,
        speed: 6,
        loyalty: 6,
        night: 3,
        rarity: 1,
        precision: 5,
      );
      expect(countUnlockedGeneralAchievements(m), GeneralAchievementIds.all.length);
    });

    test('ne compte jamais plus d une fois par succes', () {
      // Meme au dernier palier, un succes vaut 1 : c'est la regle qu'applique
      // l'ecran Succes (currentLevel > 0).
      expect(countUnlockedGeneralAchievements(metrics(captures: 999)), 1);
    });
  });
}
