import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'catalog.dart';
import 'location.dart';

/// Resultat d'un envoi.
/// [sent] : le serveur a confirme. [queued] : enregistre sur le telephone,
/// Firestore l'enverra automatiquement des que la connexion revient.
enum SendStatus { sent, queued }

/// Statuts possibles d'une commande ou d'un devis, dans l'ordre.
const orderStatuses = ['nouvelle', 'confirmee', 'en_route', 'terminee', 'annulee'];

/// Enregistre les commandes et demandes de devis dans Firestore.
/// Collections : `commandes` et `devis` (lecture reservee aux administrateurs).
class OrderService {
  static final _db = FirebaseFirestore.instance;

  /// Sur un reseau lent, la confirmation peut tarder : on n'affiche pas
  /// d'erreur, la commande reste en file d'attente et part toute seule.
  static const _ackWait = Duration(seconds: 45);

  static Map<String, dynamic>? _position(ClientLocation? loc) => loc == null
      ? null
      : {
          'lat': loc.latitude,
          'lng': loc.longitude,
          'itineraire': loc.mapsUrl,
        };

  static Future<SendStatus> _write(
      String collection, Map<String, dynamic> data) async {
    final write = _db.collection(collection).doc().set(data);
    try {
      await write.timeout(_ackWait);
      return SendStatus.sent;
    } on TimeoutException {
      return SendStatus.queued;
    }
  }

  static Future<SendStatus> sendOrder({
    required String service,
    required List<OrderLine> lines,
    required DateTime date,
    required String name,
    required String phone,
    required String landmark,
    required String payment,
    required ClientLocation? location,
    required String langue,
  }) {
    return _write('commandes', {
      'service': service,
      'nom': name,
      'telephone': phone,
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
    });
  }

  static Future<SendStatus> sendQuoteRequest({
    required String type,
    required String name,
    required String phone,
    required String description,
    required ClientLocation? location,
    required String langue,
  }) {
    return _write('devis', {
      'type': type,
      'nom': name,
      'telephone': phone,
      'description': description,
      'position': _position(location),
      'langue': langue,
      'statut': 'nouvelle',
      'creeLe': FieldValue.serverTimestamp(),
    });
  }

  /// Flux temps reel pour l'espace administrateur, plus recent en premier.
  static Stream<QuerySnapshot<Map<String, dynamic>>> watch(String collection) =>
      _db
          .collection(collection)
          .orderBy('creeLe', descending: true)
          .limit(200)
          .snapshots();

  static Future<void> setStatus(DocumentReference ref, String statut) =>
      ref.update({'statut': statut, 'majLe': FieldValue.serverTimestamp()});
}
