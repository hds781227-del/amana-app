// Catalogue des services et tarifs ETS TAP-PAUL AMANA (FCFA).
// Source : guide des services et grille tarifaire du 10/12/2026.

class Label {
  final String fr;
  final String ar;
  const Label(this.fr, this.ar);
}

const vehicleCategories = [
  Label('Berline', 'سيدان'),
  Label('Pick-up', 'بيك أب'),
  Label('SUV moyen', 'SUV متوسط'),
  Label('SUV grand', 'SUV كبير'),
];

class AutoService {
  final Label name;
  final Label group;

  /// Un prix par categorie de vehicule, dans l'ordre de [vehicleCategories].
  final List<int> prices;
  const AutoService(this.name, this.group, this.prices);
}

const _interior = Label('Lavage intérieur', 'غسيل داخلي');
const _chassis = Label('Nettoyage châssis', 'تنظيف الهيكل');
const _engine = Label('Lavage moteur', 'غسيل المحرك');
const _exterior = Label('Lavage extérieur', 'غسيل خارجي');

const autoServices = [
  AutoService(Label('Intérieur simple', 'داخلي بسيط'), _interior,
      [30000, 30000, 30000, 40000]),
  AutoService(Label('Plastification complète', 'تغليف كامل'), _interior,
      [40000, 40000, 40000, 50000]),
  AutoService(Label('Plastification tapis', 'تغليف الدواسات'), _interior,
      [15000, 20000, 20000, 20000]),
  AutoService(Label('Plastification des sièges', 'تغليف المقاعد'), _interior,
      [25000, 25000, 25000, 30000]),
  AutoService(Label('Nettoyage simple', 'تنظيف بسيط'), _chassis,
      [15000, 20000, 20000, 25000]),
  AutoService(Label('Nettoyage + traitement antirouille', 'تنظيف + معالجة ضد الصدأ'),
      _chassis, [50000, 50000, 50000, 60000]),
  AutoService(Label('Nettoyage moteur', 'تنظيف المحرك'), _engine,
      [10000, 15000, 15000, 20000]),
  AutoService(Label('Nettoyage à la vapeur', 'تنظيف بالبخار'), _engine,
      [15000, 15000, 15000, 20000]),
  AutoService(Label('Lavage simple', 'غسيل بسيط'), _exterior,
      [5000, 5000, 5000, 5000]),
  AutoService(Label('Lavage complet', 'غسيل كامل'), _exterior,
      [60000, 75000, 75000, 80000]),
  AutoService(Label('Polissage + céramique', 'تلميع + سيراميك'), _exterior,
      [150000, 150000, 150000, 200000]),
  AutoService(Label('Polissage (Bonix)', 'تلميع (Bonix)'), _exterior,
      [60000, 75000, 75000, 85000]),
  AutoService(Label('Polissage vitre', 'تلميع الزجاج'), _exterior,
      [20000, 20000, 20000, 30000]),
  AutoService(Label('Polissage vitre + traitement', 'تلميع الزجاج + معالجة'),
      _exterior, [35000, 35000, 35000, 40000]),
  AutoService(Label('Rénovation des phares', 'تجديد المصابيح'), _exterior,
      [15000, 15000, 15000, 20000]),
];

class UnitService {
  final Label name;
  final int price;
  const UnitService(this.name, this.price);
}

/// Amana Nadif : canapes et mobilier, prix a l'unite.
const nadifServices = [
  UnitService(Label('Canapé 4 places', 'كنبة 4 مقاعد'), 25000),
  UnitService(Label('Canapé 5 places', 'كنبة 5 مقاعد'), 30000),
  UnitService(Label('Canapé 6 places', 'كنبة 6 مقاعد'), 35000),
  UnitService(Label('Matelas 1 place', 'مرتبة شخص واحد'), 10000),
  UnitService(Label('Matelas 2 places', 'مرتبة شخصين'), 15000),
  UnitService(Label('Salle à manger', 'طاولة الطعام'), 10000),
];

/// Tapis et moquettes : prix au metre carre.
const rugPricePerM2 = 1000;

int rugPrice(double lengthM, double widthM) =>
    (lengthM * widthM * rugPricePerM2).round();

/// Installation GPS (le client paie l'abonnement data lui-meme).
const gpsServices = [
  UnitService(Label('Installation GPS voiture', 'تركيب GPS للسيارة'), 100000),
  UnitService(Label('Installation GPS moto', 'تركيب GPS للدراجة النارية'), 50000),
];

/// Ligne d'une commande, prete a etre envoyee.
class OrderLine {
  final String label;
  final int quantity;
  final int unitPrice;
  const OrderLine(this.label, this.quantity, this.unitPrice);
  int get total => quantity * unitPrice;
}
