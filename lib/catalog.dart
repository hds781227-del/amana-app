// Catalogue officiel AMANA NADIF (FCFA).
// Source : cahier des charges du 10/12/2026 et decisions de la direction
// du 11/12/2026. Ne pas modifier un prix sans validation de la direction.

class Label {
  final String fr;
  final String ar;
  const Label(this.fr, this.ar);
}

/// Les quatre categories internes de l'appli.
enum Category { nadif, auto, gps, autres }

const categoryCodes = {
  Category.nadif: 'nadif',
  Category.auto: 'auto',
  Category.gps: 'gps',
  Category.autres: 'autres',
};

const categoryLabels = {
  Category.nadif: Label('AMANA NADIF', 'أمانة نظيف'),
  Category.auto: Label('AMANA AUTO DETAILING', 'أمانة لتنظيف السيارات'),
  Category.gps: Label('AMANA SÉCURITÉ', 'أمانة للأمن'),
  Category.autres: Label('AUTRES SERVICES', 'خدمات أخرى'),
};

// ---------------------------------------------------------------- NADIF

class UnitService {
  final String id;
  final Label name;
  final int price;
  const UnitService(this.id, this.name, this.price);
}

/// Salons (canapes), comptes en pieces ; matelas par taille.
/// [price] null = prix pas encore fixe par la direction (sur devis).
/// [detail] = composition indiquee par la direction (information).
class SizeOption {
  final String id;
  final Label name;
  final int? price;
  final Label? detail;
  const SizeOption(this.id, this.name, this.price, [this.detail]);
}

const sofaSizes = [
  SizeOption(
    'canape3',
    Label('Nettoyage salon 3 pièces', 'تنظيف صالون 3 قطع'),
    20000,
  ),
  SizeOption(
    'canape4',
    Label('Nettoyage salon 4 pièces', 'تنظيف صالون 4 قطع'),
    25000,
    Label('2 grands + 2 petits', 'قطعتان كبيرتان + قطعتان صغيرتان'),
  ),
  SizeOption(
    'canape5',
    Label('Nettoyage salon 5 pièces', 'تنظيف صالون 5 قطع'),
    30000,
    Label('2 grands + 3 petits', 'قطعتان كبيرتان + 3 صغيرة'),
  ),
  SizeOption(
    'canape6',
    Label('Nettoyage salon 6 pièces', 'تنظيف صالون 6 قطع'),
    35000,
    Label('3 grands + 3 petits', '3 كبيرة + 3 صغيرة'),
  ),
  SizeOption(
    'canape7',
    Label('Nettoyage salon 7 pièces', 'تنظيف صالون 7 قطع'),
    40000, // fixe par la direction le 16/12 (remarque 51)
  ),
];

const mattressSizes = [
  SizeOption(
    'matelas1',
    Label('Nettoyage matelas 1 place', 'تنظيف مرتبة شخص واحد'),
    7500,
  ),
  SizeOption(
    'matelas15',
    Label('Nettoyage matelas 1,5 place', 'تنظيف مرتبة شخص ونصف'),
    10000,
  ),
  SizeOption(
    'matelas2',
    Label('Nettoyage matelas 2 places', 'تنظيف مرتبة شخصين'),
    15000,
  ),
  SizeOption(
    'matelas3',
    Label('Nettoyage matelas 3 places', 'تنظيف مرتبة 3 أشخاص'),
    20000,
  ),
];

const diningService = UnitService(
  'salle',
  Label('Nettoyage salle à manger', 'تنظيف طاولة الطعام'),
  15000,
);

/// Toutes les prestations NADIF a prix fixe (pour les controles).
List<UnitService> get nadifUnitServices => [
  for (final o in [...sofaSizes, ...mattressSizes])
    if (o.price != null) UnitService(o.id, o.name, o.price!),
  diningService,
];

class AreaService {
  final String id;
  final Label name;
  final int pricePerM2;
  const AreaService(this.id, this.name, this.pricePerM2);
}

const rugServices = [
  AreaService(
    'tapisLeger',
    Label('Nettoyage tapis léger', 'تنظيف سجاد خفيف'),
    1000,
  ),
  AreaService(
    'moquetteLourde',
    Label('Nettoyage tapis moquette lourde', 'تنظيف موكيت ثقيل'),
    1500,
  ),
];

int areaPrice(AreaService s, double m2) => (m2 * s.pricePerM2).round();

/// Surface d'un tapis a partir de la longueur et de la largeur (m),
/// arrondie a 2 decimales.
double rugArea(double length, double width) =>
    ((length * width) * 100).round() / 100;

/// Nettoyage professionnel des locaux (decision du 12/12) : 2 500 FCFA/m².
/// Montant estime ; un technicien verifie sur place et la direction
/// confirme le montant exact.
const premisesPricePerM2 = 2500;

class PremisesType {
  final String id;
  final Label name;

  /// Question complementaire (information pour le technicien).
  final Label? question;
  const PremisesType(this.id, this.name, [this.question]);
}

const premisesTypes = [
  PremisesType('bureau', Label('Bureau simple', 'مكتب بسيط')),
  PremisesType(
    'bureauDouche',
    Label('Bureau avec douche interne', 'مكتب مع حمام داخلي'),
  ),
  PremisesType(
    'grandBureau',
    Label('Grand bureau / open space', 'مكتب كبير / مساحة مفتوحة'),
  ),
  PremisesType(
    'restaurant',
    Label('Restaurant', 'مطعم'),
    Label('Le restaurant a-t-il des vitres ?', 'هل في المطعم واجهات زجاجية؟'),
  ),
  PremisesType(
    'conference',
    Label('Salle de conférence / réunion', 'قاعة مؤتمرات / اجتماعات'),
    Label(
      'Y a-t-il des chaises en mousse ou des canapés ?',
      'هل توجد كراسي إسفنجية أو كنب؟',
    ),
  ),
  PremisesType('chambre', Label('Chambre', 'غرفة نوم')),
  PremisesType('salon', Label('Salon (pièce)', 'صالون (غرفة)')),
  PremisesType('boutique', Label('Boutique / commerce', 'متجر / محل')),
  PremisesType('appartement', Label('Appartement', 'شقة')),
];

int premisesPrice(double m2) => (m2 * premisesPricePerM2).round();

// ----------------------------------------------------------------- AUTO

const vehicleCategories = [
  Label('Berline', 'سيدان'),
  Label('Pick-up', 'بيك أب'),
  Label('SUV moyen', 'SUV متوسط'),
  Label('SUV grand', 'SUV كبير'),
];

class AutoService {
  final String id;
  final Label name;
  final Label? description;

  /// Un prix par categorie de vehicule, dans l'ordre de [vehicleCategories].
  final List<int> prices;
  const AutoService(this.id, this.name, this.prices, [this.description]);
}

const autoServices = [
  AutoService(
    'simple',
    Label('Auto detailing simple', 'تنظيف بسيط'),
    [5000, 5000, 5000, 5000],
    Label(
      'Aspiration et dépoussiérage des surfaces intérieures.',
      'شفط وإزالة الغبار عن الأسطح الداخلية.',
    ),
  ),
  AutoService(
    'interieur',
    Label('Auto detailing intérieur', 'تنظيف داخلي'),
    [30000, 30000, 35000, 40000],
    Label(
      'Aspiration et nettoyage approfondi des sièges, tapis, tableau de bord et plafond.',
      'شفط وتنظيف عميق للمقاعد والدواسات ولوحة القيادة والسقف.',
    ),
  ),
  AutoService(
    'complet',
    Label('Auto detailing complet', 'تنظيف كامل'),
    [60000, 75000, 75000, 80000],
    Label(
      "Démontage des éléments de l'habitacle et nettoyage approfondi.",
      'فك عناصر المقصورة وتنظيف عميق.',
    ),
  ),
  AutoService('moteur', Label('Nettoyage moteur', 'تنظيف المحرك'), [
    10000,
    15000,
    15000,
    20000,
  ]),
  AutoService('plastComplete', Label('Plastification complète', 'تغليف كامل'), [
    50000,
    55000,
    60000,
    75000,
  ]),
  AutoService(
    'plastTapis',
    Label('Plastification des tapis', 'تغليف الدواسات'),
    [15000, 20000, 25000, 30000],
  ),
  AutoService(
    'plastSieges',
    Label('Plastification des sièges', 'تغليف المقاعد'),
    [35000, 40000, 45000, 50000],
  ),
  AutoService('polissage', Label('Polissage', 'تلميع الهيكل'), [
    60000,
    75000,
    75000,
    85000,
  ]),
  AutoService(
    'polissageCeramique',
    Label(
      'Polissage + traitement cire céramique',
      'تلميع + معالجة بشمع السيراميك',
    ),
    [110000, 125000, 125000, 135000],
  ),
  AutoService(
    'vitres',
    Label('Traitement des vitres', 'معالجة الزجاج'),
    [15000, 15000, 20000, 25000],
    Label(
      'Élimination des traces de calcaire et des dépôts minéraux.',
      'إزالة آثار الكلس والترسبات المعدنية.',
    ),
  ),
  AutoService('phares', Label('Rénovation des phares', 'تجديد المصابيح'), [
    15000,
    15000,
    20000,
    20000,
  ]),
];

/// Reduction AMANA AUTO DETAILING selon le nombre de prestations
/// d'une meme commande (decision de la direction du 11/12/2026).
/// Bareme du 12/12 : la reduction commence a 3 prestations.
int autoDiscountPercent(int count) {
  if (count >= 5) return 15;
  if (count == 4) return 10;
  if (count == 3) return 6;
  return 0;
}

/// Montant de la reduction, arrondi au franc.
int discountAmount(int subtotal, int percent) =>
    (subtotal * percent / 100).round();

// ------------------------------------------------------------------ GPS

class GpsService {
  final String id;
  final Label name;
  final int price;
  final Label unit;

  /// Vrai si le service donne droit a la localisation en temps reel
  /// (forfait data mensuel a la charge du client).
  final bool needsDataPlan;
  const GpsService(
    this.id,
    this.name,
    this.price, {
    this.unit = const Label('', ''),
    this.needsDataPlan = false,
  });
}

/// Liste GPS et liste « caméra et diagnostic », comme demande le 12/12.
/// AMANA SECURITE : installation de GPS. Camera et diagnostic sont
/// proposes dans AUTRES SERVICES (decision du 12/12).
/// Ordre d'affichage voulu par la direction (16/12, remarque 54).
const gpsTrackerIds = ['gpsMoto', 'gpsAuto', 'gpsCamion'];

/// Le client a deja son GPS : installation et configuration (remarque 65),
/// sur devis tant que la direction n'a pas fixe le prix.
const gpsOwnInstall = Label(
  'Vous avez déjà votre GPS ? Installation et configuration',
  'لديك جهاز GPS؟ التركيب والإعداد',
);
const otherBuiltInIds = ['camera', 'diagnostic'];

const gpsServices = [
  GpsService(
    'gpsAuto',
    Label('GPS automobile', 'GPS للسيارة'),
    100000,
    needsDataPlan: true,
  ),
  GpsService(
    'gpsMoto',
    Label('GPS moto', 'GPS للدراجة النارية'),
    50000,
    needsDataPlan: true,
  ),
  GpsService(
    'camera',
    Label(
      'Installation de caméra de surveillance (SIM et accès à distance)',
      'تركيب كاميرا مراقبة (شريحة ووصول عن بعد)',
    ),
    75000,
    unit: Label('par caméra', 'لكل كاميرا'),
  ),
  GpsService(
    'gpsCamion',
    Label(
      'GPS avec capteur de carburant (camions / poids lourds)',
      'GPS مع حساس الوقود (للشاحنات والمركبات الثقيلة)',
    ),
    300000,
    needsDataPlan: true,
  ),
  GpsService(
    'diagnostic',
    Label('Diagnostic électronique automobile', 'تشخيص إلكتروني للسيارة'),
    25000,
  ),
];

/// Forfait data mensuel paye par le client apres l'installation d'un GPS.
/// Information seulement : il n'entre jamais dans le montant de la commande.
const gpsMonthlyDataPlan = 2000;

// ---------------------------------------------------- COMMANDE / CALCULS

/// Ligne d'une commande.
/// Lignes au plus par commande : le serveur verifie chaque prix et
/// Firebase limite le calcul des regles (1.7.1).
const maxOrderLines = 12;

class OrderLine {
  final String label;
  final int quantity;
  final int unitPrice;

  /// Code catalogue, verifie par le serveur (1.7.1) : voir [priceCodes],
  /// [areaRates] ou `svc_<id>` (autres services de la direction).
  final String code;

  /// Surface (m²) pour les prix au m².
  final double? m2;
  const OrderLine(
    this.label,
    this.quantity,
    this.unitPrice, {
    this.code = '',
    this.m2,
  });
  int get total => quantity * unitPrice;

  Map<String, dynamic> toMap() => {
    'libelle': label,
    'quantite': quantity,
    'prixUnitaire': unitPrice,
    'code': code,
    if (m2 != null) 'm2': m2,
  };
}

// ------------------------------------------------- OFFRES FIDELITE (71)

/// Offre fidelite auto detailing (18/12) : meme prix pour tous les
/// vehicules, 4 lavages simples (+ 1 moteur en Premium) sur 31 jours.
class LoyaltyOffer {
  final String type; // essentiel | premium
  final Label name;
  final Label content;
  final int price;
  final int usualPrice;
  final int washes;
  final int engine;
  const LoyaltyOffer(
    this.type,
    this.name,
    this.content,
    this.price,
    this.usualPrice, {
    this.washes = 4,
    this.engine = 0,
  });
  String get code => 'abo_$type';
}

const loyaltyOffers = [
  LoyaltyOffer(
    'essentiel',
    Label('Offre Essentiel', 'العرض الأساسي'),
    Label('4 lavages simples par mois', '4 غسلات بسيطة في الشهر'),
    15000,
    20000,
  ),
  LoyaltyOffer(
    'premium',
    Label('Offre Premium', 'العرض المميز'),
    Label(
      '4 lavages simples + 1 nettoyage moteur par mois',
      '4 غسلات بسيطة + تنظيف المحرك مرة في الشهر',
    ),
    25000,
    30000,
    engine: 1,
  ),
];

/// Duree d'une offre fidelite (verifiee aussi par le serveur).
const loyaltyDays = 31;

/// Code catalogue d'une prestation auto pour une categorie de vehicule.
String autoCode(String serviceId, int vehicle) => 'auto_${serviceId}_$vehicle';

/// Tous les prix fixes du catalogue, par code. Les regles Firestore ont la
/// meme table (un test verifie qu'elles sont identiques).
Map<String, int> get priceCodes => {
  for (final o in [...sofaSizes, ...mattressSizes])
    if (o.price != null) o.id: o.price!,
  diningService.id: diningService.price,
  for (final s in gpsServices) s.id: s.price,
  for (final s in autoServices)
    for (var v = 0; v < vehicleCategories.length; v++)
      autoCode(s.id, v): s.prices[v],
  for (final o in loyaltyOffers) o.code: o.price,
};

/// Prix au m² par code (tapis, moquettes, locaux).
Map<String, int> get areaRates => {
  for (final r in rugServices) r.id: r.pricePerM2,
  'locaux': premisesPricePerM2,
};

/// Montants d'une commande.
class Pricing {
  final int subtotal;
  final int discountPercent;
  final int discount;
  int get total => subtotal - discount;
  const Pricing(this.subtotal, this.discountPercent, this.discount);

  factory Pricing.of(Category cat, List<OrderLine> lines) {
    final sub = lines.fold<int>(0, (s, l) => s + l.total);
    final pct = cat == Category.auto ? autoDiscountPercent(lines.length) : 0;
    return Pricing(sub, pct, discountAmount(sub, pct));
  }
}

// ------------------------------------------------------ REMUNERATION

/// Commission de chaque agent AMANA NADIF sur une prestation : 6 %.
/// Ne s'applique a aucune autre categorie.
const nadifCommissionPercent = 6;

/// Pause journaliere : 500 FCFA par agent et par journee travaillee,
/// une seule fois par jour quel que soit le nombre de prestations.
const dailyBreakAllowance = 500;

int nadifCommission(int amount) =>
    (amount * nadifCommissionPercent / 100).round();
