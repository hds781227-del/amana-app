import 'catalog.dart';

/// Statuts d'intervention du cahier des charges, dans l'ordre.
const orderStatuses = [
  'nouvelle',
  'attente_affectation',
  'affectee',
  'acceptee',
  'en_route',
  'arrivee',
  'en_cours',
  'terminee',
  'absent',
  'annulee',
];

const statusLabels = {
  'nouvelle': Label('Nouvelle commande', 'طلب جديد'),
  'attente_affectation': Label("En attente d'affectation", 'بانتظار التعيين'),
  'affectee': Label('Affectée à une équipe', 'مُسندة إلى فريق'),
  'acceptee': Label('Acceptée', 'مقبولة'),
  'en_route': Label('En route', 'في الطريق'),
  'arrivee': Label('Arrivée chez le client', 'وصل إلى العميل'),
  'en_cours': Label('Prestation en cours', 'الخدمة جارية'),
  'terminee': Label('Terminée', 'منتهية'),
  'annulee': Label('Annulée', 'ملغاة'),
  // Client absent a l'arrivee de l'equipe : retour a la direction (14/12).
  'absent': Label('Client absent', 'العميل غائب'),
};

/// Missions qu'une equipe a prises et doit terminer avant d'en prendre une
/// autre (regle du 14/12 ; la direction peut toujours affecter en plus).
const busyStatuses = {'acceptee', 'en_route', 'arrivee', 'en_cours'};

/// Creneaux du planning quotidien (document de la direction, 14/12) :
/// 2 h par prestation, 30 min de deplacement, pause 12h30-13h00.
const daySlots = [
  ('08:00', '10:00'),
  ('10:30', '12:30'),
  ('13:00', '15:00'),
  ('15:30', '17:30'),
];

/// Creneaux de reserve "selon disponibilite" (prestations 5 et 6).
const reserveSlots = [('17:30', '19:30'), ('19:30', '21:30')];

/// Statuts que l'equipe peut donner elle-meme, dans l'ordre du terrain.
const teamStatusFlow = ['en_route', 'arrivee', 'en_cours', 'terminee'];

/// Commandes encore actives (pour le planning et les doubles reservations).
const activeStatuses = {
  'nouvelle',
  'attente_affectation',
  'affectee',
  'acceptee',
  'en_route',
  'arrivee',
  'en_cours',
};

/// Equipes NADIF A a D, et equipe AUTO (AMANA AUTO DETAILING, 12/12).
const teams = ['A', 'B', 'C', 'D', 'AUTO'];
const autoTeam = 'AUTO';

/// Commandes libres qu'une equipe peut prendre : l'equipe AUTO prend
/// seulement l'auto detailing, les equipes A a D tout le reste.
bool teamHandles(String team, Object? categorie) =>
    team == autoTeam ? categorie == 'auto' : categorie != 'auto';

/// Commandes qu'une equipe peut prendre elle-meme (commandes libres).
const claimableStatuses = {'nouvelle', 'attente_affectation'};

const paymentModes = {
  'especes': Label('Espèces', 'نقدًا'),
  'airtel': Label('Airtel Money', 'Airtel Money'),
  'moov': Label('Moov Money', 'Moov Money'),
  'autre': Label('Autre', 'أخرى'),
};

const paymentStatusLabels = {
  'non_paye': Label('Non payé', 'غير مدفوع'),
  'partiel': Label('Partiellement payé', 'مدفوع جزئيًا'),
  'paye': Label('Payé', 'مدفوع'),
};

String paymentStatusFor(int billable, int paid) {
  if (paid <= 0) return 'non_paye';
  if (paid < billable) return 'partiel';
  return 'paye';
}

const expenseKinds = {
  'omo': Label('Omo', 'أومو'),
  'detergent': Label('Détergent liquide', 'منظف سائل'),
  'produits': Label('Autres produits de nettoyage', 'منتجات تنظيف أخرى'),
  'carburant_moto': Label('Carburant des motos', 'وقود الدراجات'),
  'carburant_groupe': Label('Carburant du groupe électrogène', 'وقود المولد'),
  'autre': Label('Autre dépense', 'مصروف آخر'),
};

/// Contact de l'entreprise (indicatif +235).
/// Un numero par responsable, tous sur WhatsApp (remarque 55).
const companyPhones = ['+23560057978', '+23560058461', '+23561706035'];

/// Ville de lancement. Les quartiers portent un champ `ville` pour pouvoir
/// ajouter d'autres villes plus tard sans changer l'appli.
const defaultCity = "N'Djamena";

/// Numero lisible et unique de commande : AN-AAMMJJ-XXXX.
String makeOrderNumber(DateTime now, int random4) {
  String two(int v) => v.toString().padLeft(2, '0');
  final r = (random4 % 10000).toString().padLeft(4, '0');
  return 'AN-${two(now.year % 100)}${two(now.month)}${two(now.day)}-$r';
}
