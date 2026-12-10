import 'package:cloud_firestore/cloud_firestore.dart';

import 'catalog.dart';
import 'location.dart';

/// Enregistre les commandes et demandes de devis dans Firestore.
/// Collections : `commandes` et `devis` (lecture reservee a l'administration).
class OrderService {
  static final _db = FirebaseFirestore.instance;
  static const _timeout = Duration(seconds: 20);

  static Map<String, dynamic>? _position(ClientLocation? loc) => loc == null
      ? null
      : {
          'lat': loc.latitude,
          'lng': loc.longitude,
          'itineraire': loc.mapsUrl,
        };

  static Future<void> sendOrder({
    required String service,
    required List<OrderLine> lines,
    required DateTime date,
    required String landmark,
    required String payment,
    required ClientLocation? location,
    required String langue,
  }) {
    return _db.collection('commandes').add({
      'service': service,
      'lignes': [
        for (final l in lines)
          {'libelle': l.label, 'quantite': l.quantity, 'prixUnitaire': l.unitPrice}
      ],
      'total': lines.fold<int>(0, (s, l) => s + l.total),
      'dateIntervention': Timestamp.fromDate(date),
      'repere': landmark,
      'paiement': payment,
      'position': _position(location),
      'langue': langue,
      'statut': 'nouvelle',
      'creeLe': FieldValue.serverTimestamp(),
    }).timeout(_timeout);
  }

  static Future<void> sendQuoteRequest({
    required String type,
    required String name,
    required String phone,
    required String description,
    required ClientLocation? location,
    required String langue,
  }) {
    return _db.collection('devis').add({
      'type': type,
      'nom': name,
      'telephone': phone,
      'description': description,
      'position': _position(location),
      'langue': langue,
      'statut': 'nouvelle',
      'creeLe': FieldValue.serverTimestamp(),
    }).timeout(_timeout);
  }
}
