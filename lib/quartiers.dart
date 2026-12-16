import 'package:cloud_firestore/cloud_firestore.dart';

import 'models.dart';

/// Quartiers de N'Djamena proposes au demarrage. Liste de depart a
/// verifier et completer par la direction dans l'espace administration.
const defaultQuartiers = [
  'Abena',
  'Ambassatna',
  'Amriguébé',
  'Amtoukoui',
  'Ardep-Djoumal',
  'Atrone',
  'Bololo',
  'Boutalbagar',
  'Chagoua',
  'Champ de Fil',
  'Dembé',
  'Diguel',
  'Dingangali',
  'Djambal-Bahr',
  'Farcha',
  'Gardolé',
  'Gassi',
  'Goudji',
  'Habbena',
  'Kabalaye',
  'Klemat',
  'Leclerc',
  'Milezi',
  'Moursal',
  "N'Djari",
  'Ngueli',
  'Paris-Congo',
  'Repos',
  'Ridina',
  'Sabangali',
  'Toukra',
  'Walia',
];

class QuartierService {
  static final _col = FirebaseFirestore.instance.collection('quartiers');

  /// Quartiers actifs d'une ville, tries par nom.
  static Stream<List<Map<String, dynamic>>> active([
    String ville = defaultCity,
  ]) => _col.where('ville', isEqualTo: ville).snapshots().map((s) {
    final list = [
      for (final d in s.docs)
        if (d.data()['actif'] != false) {...d.data(), 'id': d.id},
    ]..sort((a, b) => '${a['nom']}'.compareTo('${b['nom']}'));
    return list;
  });

  static Stream<List<Map<String, dynamic>>> all() => _col.snapshots().map(
    (s) => [
      for (final d in s.docs) {...d.data(), 'id': d.id},
    ]..sort((a, b) => '${a['nom']}'.compareTo('${b['nom']}')),
  );

  static Future<void> save({
    String? id,
    required String nom,
    String ville = defaultCity,
    bool actif = true,
  }) => (id == null ? _col.doc() : _col.doc(id)).set({
    'nom': nom.trim(),
    'ville': ville,
    'actif': actif,
  }, SetOptions(merge: true));

  /// Point GPS du quartier (centre), pour reconnaitre le quartier reel
  /// du client. null efface le point.
  static Future<void> setPosition(String id, double? lat, double? lng) =>
      _col.doc(id).update({
        'position': lat == null ? null : {'lat': lat, 'lng': lng},
      });

  static Future<void> setActive(String id, bool actif) =>
      _col.doc(id).update({'actif': actif});

  /// Ajoute la liste de depart (sans doublon de nom).
  static Future<int> importDefaults() async {
    final existing = (await _col.get()).docs
        .map((d) => '${d.data()['nom']}'.toLowerCase())
        .toSet();
    final batch = FirebaseFirestore.instance.batch();
    var n = 0;
    for (final q in defaultQuartiers) {
      if (existing.contains(q.toLowerCase())) continue;
      batch.set(_col.doc(), {'nom': q, 'ville': defaultCity, 'actif': true});
      n++;
    }
    await batch.commit();
    return n;
  }

  /// Le client signale un quartier absent de la liste.
  static Future<void> report(String nom, String uid) =>
      FirebaseFirestore.instance.collection('quartiersSignales').add({
        'nom': nom.trim(),
        'ville': defaultCity,
        'clientId': uid,
        'traite': false,
        'creeLe': FieldValue.serverTimestamp(),
      });
}
