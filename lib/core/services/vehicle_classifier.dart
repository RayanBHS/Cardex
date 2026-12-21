/// Classe une voiture (electrifiee, tout-terrain, sportive) d'apres sa marque
/// et son nom de modele, pour les succes generaux.
///
/// Les mots sont compares en entier, jamais comme fragments : l'ancienne
/// recherche par `contains` comptait une Chevrolet comme electrique (« ev »),
/// une Corsa comme sportive (« rs ») ou une Sportage comme sportive (« sport »).
/// Source unique pour l'ecran Succes et le compteur de la Collection.
class VehicleClassifier {
  VehicleClassifier._();

  /// Minuscules, accents retires, ponctuation remplacee par des espaces ;
  /// « e-tron », « id.3 » restent aussi lisibles d'un seul tenant.
  static String _norm(String s) {
    const accents = {'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'à': 'a', 'â': 'a', 'ä': 'a', 'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c'};
    final lower = s.toLowerCase().split('').map((c) => accents[c] ?? c).join();
    return ' ${lower.replaceAll(RegExp(r'[^a-z0-9\-\.]+'), ' ').trim()} ';
  }

  /// Vrai si l'un des [phrases] apparait comme mot (ou suite de mots) entier.
  static bool _has(String normalized, Iterable<String> phrases) {
    for (final p in phrases) {
      final re = RegExp('(?:^|[\\s])${RegExp.escape(p)}(?=[\\s]|\$)');
      if (re.hasMatch(normalized)) return true;
    }
    return false;
  }

  static const _electricBrands = {
    'tesla', 'byd', 'polestar', 'lucid', 'rivian', 'nio', 'xpeng', 'zeekr', 'fisker', 'aiways', 'leapmotor',
  };
  static const _electricWords = [
    'electric', 'electrique', 'hybrid', 'hybride', 'plug-in', 'phev', 'hev', 'ev', 'bev',
    'e-tron', 'etron', 'e-tech', 'recharge', 'e-hybrid', 'e-hybride',
    'eqa', 'eqb', 'eqc', 'eqe', 'eqs', 'eqv', 'eqt',
    'i3', 'i4', 'i5', 'i7', 'i8', 'ix', 'ix1', 'ix2', 'ix3',
    'id.3', 'id.4', 'id.5', 'id.7', 'id. buzz', 'id.buzz', 'id buzz',
    'zoe', 'leaf', 'ariya', 'ioniq', 'ioniq 5', 'ioniq 6', 'ev3', 'ev6', 'ev9',
    'e-208', 'e-2008', 'e-308', 'e-c4', 'e-golf', 'e-up', 'e-niro', 'e-soul', 'e-mehari',
    'taycan', 'macan electric', 'enyaq', 'elroq', 'born', 'mach-e', 'megane e-tech', 'spring',
    'prius', 'mirai', 'model s', 'model 3', 'model x', 'model y', 'cybertruck',
  ];

  static const _offroadBrands = {'jeep', 'land rover', 'hummer', 'ineos'};
  static const _offroadWords = [
    '4x4', 'off-road', 'offroad', 'defender', 'wrangler', 'gladiator', 'bronco', 'raptor', 'tremor',
    'land cruiser', 'fj cruiser', 'patrol', 'pajero', 'shogun', 'hilux', 'jimny', 'tacoma', '4runner',
    'grenadier', 'g-class', 'g-klasse', 'classe g', 'g 63', 'g63', 'g 500', 'g500', 'g-wagen',
    'rubicon', 'trailhawk', 'zr2', 'at4', 'trx', 'discovery', 'range rover',
  ];

  static const _sportsBrands = {
    'ferrari', 'lamborghini', 'aston martin', 'bugatti', 'mclaren', 'pagani', 'koenigsegg', 'lotus',
    'alpine', 'rimac', 'maserati',
  };
  static const _sportsWords = [
    'gt', 'gt2', 'gt3', 'gt4', 'gti', 'gtr', 'gt-r', 'gts', 'type r', 'rs', 'rs2', 'rs3', 'rs4', 'rs5', 'rs6', 'rs7', 'rs q8',
    'r8', 'm2', 'm3', 'm4', 'm5', 'm8', 'amg gt', 'sls', 'slr', 'svr', 'svj', 'stradale', 'superveloce', 'speciale',
    'v10', 'v12', 'corvette', 'viper', 'supra', 'nsx', '86', 'gr86', 'brz', 'mx-5', 'miata', 'cayman', 'boxster',
    '718', '911', 'scirocco', 'golf r', 'cupra', 'abarth', 'focus st', 'fiesta st', 'i30 n', 'i20 n', 'yaris gr', 'gr yaris',
    'z4', '370z', '350z', 'gt-r nismo', 'nismo', 'ss', 'zl1', 'shelby', 'hellcat', 'srt',
  ];

  /// Finitions qui reprennent un mot sportif sans en etre une.
  static const _sportsFalsePositives = ['amg line', 'm sport', 'rs line', 'gt line', 's line', 'r-line', 'r line'];

  static String _brand(String brand) => _norm(brand).trim();

  static bool isElectrified(String brand, String model) {
    if (_electricBrands.contains(_brand(brand))) return true;
    return _has(_norm(model), _electricWords);
  }

  static bool isOffroad(String brand, String model) {
    if (_offroadBrands.contains(_brand(brand))) return true;
    return _has(_norm(model), _offroadWords);
  }

  static bool isSports(String brand, String model) {
    final b = _brand(brand);
    final m = _norm(model);
    if (_sportsBrands.contains(b)) return true;
    // AMG complet (C 63 AMG, AMG GT...) : sportif ; « AMG Line » : finition.
    if (b == 'mercedes-amg' || b == 'mercedes amg') return true;
    if (_has(m, _sportsFalsePositives)) {
      final cleaned = _sportsFalsePositives.fold(m, (s, p) => s.replaceAll(' $p ', ' '));
      return _has(cleaned, _sportsWords) || _has(cleaned, ['amg']);
    }
    if (_has(m, ['amg'])) return true;
    if (b == 'porsche' && _has(m, ['turbo', 'turbo s'])) return true;
    return _has(m, _sportsWords);
  }
}
