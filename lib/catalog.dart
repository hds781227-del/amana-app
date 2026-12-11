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
  Category.gps: Label('AMANA SÉCURITÉ GPS', 'أمانة للأمن GPS'),
  Category.autres: Label('AUTRES SERVICES', 'خدمات أخرى'),
};

// ---------------------------------------------------------------- NADIF

class UnitService {
  final String id;
  final Label name;
  final int price;
  const UnitService(this.id, this.name, this.price);
}

const nadifUnitServices = [
  UnitService('canape4', Label('Canapé 4 places', 'كنبة 4 مقاعد'), 25000),
  UnitService('canape5', Label('Canapé 5 places', 'كنبة 5 مقاعد'), 30000),
  UnitService('canape6', Label('Canapé 6 places', 'كنبة 6 مقاعد'), 35000),
  UnitService('salle', Label('Salle à manger', 'طاولة الطعام'), 15000),
  UnitService('matelas1', Label('Matelas 1 place', 'مرتبة شخص واحد'), 7500),
  UnitService('matelas15', Label('Matelas 1,5 place', 'مرتبة شخص ونصف'), 10000),
  UnitService('matelas2', Label('Matelas 2 places', 'مرتبة شخصين'), 15000),
];

class AreaService {
  final String id;
  final Label name;
  final int pricePerM2;
  const AreaService(this.id, this.name, this.pricePerM2);
}

const rugServices = [
  AreaService('tapisLeger', Label('Tapis léger', 'سجاد خفيف'), 1000),
  AreaService('moquetteLourde', Label('Tapis moquette lourde', 'موكيت ثقيل'), 1500),
];

int areaPrice(AreaService s, double m2) => (m2 * s.pricePerM2).round();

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
  AutoService('simple', Label('Auto detailing simple', 'تنظيف بسيط'),
      [5000, 5000, 5000, 5000],
      Label('Aspiration et dépoussiérage des surfaces intérieures.',
          'شفط وإزالة الغبار عن الأسطح الداخلية.')),
  AutoService('interieur', Label('Auto detailing intérieur', 'تنظيف داخلي'),
      [30000, 30000, 35000, 40000],
      Label(
          'Aspiration et nettoyage approfondi des sièges, tapis, tableau de bord et plafond.',
          'شفط وتنظيف عميق للمقاعد والدواسات ولوحة القيادة والسقف.')),
  AutoService('complet', Label('Auto detailing complet', 'تنظيف كامل'),
      [60000, 75000, 75000, 80000],
      Label("Démontage des éléments de l'habitacle et nettoyage approfondi.",
          'فك عناصر المقصورة وتنظيف عميق.')),
  AutoService('moteur', Label('Nettoyage moteur', 'تنظيف المحرك'),
      [10000, 15000, 15000, 20000]),
  AutoService('plastComplete', Label('Plastification complète', 'تغليف كامل'),
      [50000, 55000, 60000, 75000]),
  AutoService('plastTapis', Label('Plastification des tapis', 'تغليف الدواسات'),
      [15000, 20000, 25000, 30000]),
  AutoService('plastSieges', Label('Plastification des sièges', 'تغليف المقاعد'),
      [35000, 40000, 45000, 50000]),
  AutoService('polissage', Label('Polissage', 'تلميع الهيكل'),
      [60000, 75000, 75000, 85000]),
  AutoService('polissageCeramique',
      Label('Polissage + traitement cire céramique', 'تلميع + معالجة بشمع السيراميك'),
      [110000, 125000, 125000, 135000]),
  AutoService('vitres', Label('Traitement des vitres', 'معالجة الزجاج'),
      [15000, 15000, 20000, 25000],
      Label('Élimination des traces de calcaire et des dépôts minéraux.',
          'إزالة آثار الكلس والترسبات المعدنية.')),
  AutoService('phares', Label('Rénovation des phares', 'تجديد المصابيح'),
      [15000, 15000, 20000, 20000]),
];

/// Reduction AMANA AUTO DETAILING selon le nombre de prestations
/// d'une meme commande (decision de la direction du 11/12/2026).
int autoDiscountPercent(int count) {
  if (count >= 4) return 15;
  if (count == 3) return 10;
  if (count == 2) return 6;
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
  const GpsService(this.id, this.name, this.price,
      {this.unit = const Label('', ''), this.needsDataPlan = false});
}

const gpsServices = [
  GpsService('gpsAuto', Label('GPS automobile', 'GPS للسيارة'), 100000,
      needsDataPlan: true),
  GpsService('gpsMoto', Label('GPS moto', 'GPS للدراجة النارية'), 50000,
      needsDataPlan: true),
  GpsService('camera',
      Label('Caméra de surveillance avec SIM et accès à distance',
          'كاميرا مراقبة مع شريحة ووصول عن بعد'),
      75000,
      unit: Label('par caméra', 'لكل كاميرا')),
  GpsService('gpsCamion',
      Label('GPS avec capteur de carburant pour camion',
          'GPS مع حساس وقود للشاحنة'),
      300000,
      needsDataPlan: true),
  GpsService('diagnostic',
      Label('AMANA DIAGNOSTIC – Diagnostic électronique automobile',
          'أمانة للتشخيص – تشخيص إلكتروني للسيارة'),
      25000),
];

/// Forfait data mensuel paye par le client apres l'installation d'un GPS.
/// Information seulement : il n'entre jamais dans le montant de la commande.
const gpsMonthlyDataPlan = 2000;

// ---------------------------------------------------- COMMANDE / CALCULS

/// Ligne d'une commande.
class OrderLine {
  final String label;
  final int quantity;
  final int unitPrice;
  const OrderLine(this.label, this.quantity, this.unitPrice);
  int get total => quantity * unitPrice;

  Map<String, dynamic> toMap() =>
      {'libelle': label, 'quantite': quantity, 'prixUnitaire': unitPrice};
}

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
