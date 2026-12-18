export 'safe_field.dart';

import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'catalog.dart';
import 'location.dart';
import 'models.dart';

/// Resultat d'un envoi.
/// [sent] : le serveur a confirme. [queued] : enregistre sur le telephone,
/// Firestore l'enverra automatiquement des que la connexion revient.
enum SendStatus { sent, queued }

/// Resultat de "Je prends cette commande" (message clair, remarque 34).
enum ClaimResult { ok, taken, busy, denied, offline, error }

/// Le paiement concerne une commande supprimee (1.6.0).
class OrderGone implements Exception {
  const OrderGone();
  @override
  String toString() =>
      'La commande de ce paiement a été supprimée : impossible de le valider. '
      'Refusez-le ou supprimez-le.';
}

class _Busy implements Exception {
  const _Busy();
}

/// Acces aux commandes, paiements, depenses et photos dans Firestore.
class OrderService {
  static final _db = FirebaseFirestore.instance;
  static CollectionReference<Map<String, dynamic>> get orders =>
      _db.collection('commandes');
  static const _ackWait = Duration(seconds: 45);
  static final _rand = Random();

  static Future<SendStatus> _await(Future<void> write) async {
    try {
      await write.timeout(_ackWait);
      return SendStatus.sent;
    } on TimeoutException {
      return SendStatus.queued;
    }
  }

  static Map<String, dynamic>? position(ClientLocation? loc) => loc == null
      ? null
      : {
          'lat': loc.latitude,
          'lng': loc.longitude,
          if (loc.accuracy != null) 'precision': loc.accuracy!.round(),
        };

  /// Ajoute une entree au journal de la commande (tracabilite).
  static void _log(
    WriteBatch b,
    DocumentReference ref,
    String action, {
    String? by,
    String? role,
    String? id,
  }) {
    b.set(ref.collection('journal').doc(id), {
      'action': action,
      'par': by ?? '',
      'role': role ?? '',
      'uid': FirebaseAuth.instance.currentUser?.uid,
      'le': FieldValue.serverTimestamp(),
    });
  }

  /// Cree une commande (ou une demande de devis si [quote]).
  static Future<(SendStatus, String)> create({
    required Map<String, dynamic> client,
    required Category category,
    required String service,
    required List<OrderLine> lines,
    required bool quote,
    Map<String, dynamic> details = const {},
    DateTime? date,
    String? wishedDay,
    required String quartier,
    String? quartierId,
    required String address,
    required String landmark,
    required String payment,
    required ClientLocation? location,
    required String langue,
    bool byDirection = false,
    String? detectedQuartier,
    String place = 'ici',
    ClientLocation? clientPosition,
    Map<String, dynamic> extra = const {},
    DocumentReference<Map<String, dynamic>>? useLoyalty,
    bool loyaltyEngine = false,
  }) {
    final uid = byDirection
        ? 'telephone'
        : FirebaseAuth.instance.currentUser!.uid;
    final numero = makeOrderNumber(DateTime.now(), _rand.nextInt(10000));
    final pricing = Pricing.of(category, lines);
    final ref = orders.doc(numero);
    final b = _db.batch();
    b.set(ref, {
      'numero': numero,
      'clientId': uid,
      'nom': client['nom'],
      'telephone': client['telephone'],
      'ville': client['ville'] ?? defaultCity,
      'quartier': quartier,
      'quartierId': quartierId,
      'adresse': address,
      'repere': landmark,
      'position': position(location),
      'positionTelephone': position(clientPosition),
      'quartierDetecte': detectedQuartier,
      'lieu': place,
      'source': byDirection ? 'telephone' : 'appli',
      'categorie': categoryCodes[category],
      'service': service,
      'lignes': [for (final l in lines) l.toMap()],
      'sousTotal': pricing.subtotal,
      'reductionPct': pricing.discountPercent,
      'reduction': pricing.discount,
      'total': pricing.total,
      'surDevis': quote,
      'montantDevis': null,
      'details': details,
      'dateIntervention': date == null ? null : Timestamp.fromDate(date),
      'jourSouhaite': wishedDay,
      'heurePassage': null,
      'paiementMode': payment,
      'montantPaye': 0,
      'statutPaiement': 'non_paye',
      'statut': 'nouvelle',
      'equipe': null,
      'agentNom': null,
      'agentsIntervenants': <String>[],
      'observations': '',
      'langue': langue,
      'creeLe': FieldValue.serverTimestamp(),
      'majLe': FieldValue.serverTimestamp(),
      ...extra,
      if (useLoyalty != null) 'abonnementId': useLoyalty.id,
    });
    if (useLoyalty != null) {
      // Un lavage de l'offre fidelite est utilise (71) : compteur +1.
      b.update(useLoyalty, {
        'lavagesUtilises': FieldValue.increment(1),
        'moteurUtilise': FieldValue.increment(loyaltyEngine ? 1 : 0),
        'dernierLavage': numero,
      });
    }
    _log(
      b,
      ref,
      byDirection
          ? 'Commande saisie par la direction (appel téléphonique)'
          : quote
          ? 'Demande de devis créée'
          : 'Commande créée',
      by: byDirection ? 'Direction' : '${client['nom']}',
      role: byDirection ? 'direction' : 'client',
      // Le serveur verifie les prix des lignes sur cette entree (1.7.1).
      id: byDirection ? null : 'creation',
    );
    if (!byDirection) {
      // Frein anti-rafale : 30 s entre deux commandes (regles 1.7.1).
      b.set(_db.collection('clients').doc(uid), {
        'derniereCommande': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    return _await(b.commit()).then((s) => (s, numero));
  }

  // ----------------------------------------------------------- Lectures

  static Stream<List<Doc>> forClient(String uid) => orders
      .where('clientId', isEqualTo: uid)
      .snapshots()
      .map((s) => _sorted(s.docs));

  static Stream<List<Doc>> forTeam(String team) => orders
      .where('equipe', isEqualTo: team)
      .snapshots()
      .map((s) => _sorted(s.docs, byDate: true));

  /// Commandes libres : pas encore d'equipe, visibles par toutes les
  /// equipes. La premiere qui la prend l'obtient (voir [claim]).
  static Stream<List<Doc>> pool() => orders
      .where('equipe', isNull: true)
      .snapshots()
      .map(
        (s) => _sorted([
          for (final d in s.docs)
            if (claimableStatuses.contains(d.data()['statut'])) d,
        ], byDate: true),
      );

  static Stream<List<Doc>> all({int limit = 1000}) => orders
      .orderBy('creeLe', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs);

  static List<Doc> _sorted(List<Doc> docs, {bool byDate = false}) {
    int key(Doc d) {
      final v = d.data()[byDate ? 'dateIntervention' : 'creeLe'];
      return v is Timestamp ? v.millisecondsSinceEpoch : 1 << 62;
    }

    return [...docs]..sort(
      (a, b) => byDate ? key(a).compareTo(key(b)) : key(b).compareTo(key(a)),
    );
  }

  // --------------------------------------------------- Actions equipe

  /// Acceptation atomique : une seule personne peut prendre la mission.
  /// Echoue si la mission n'est plus au statut "affectee" pour l'equipe.
  static Future<bool> accept(
    DocumentReference<Map<String, dynamic>> ref,
    String team,
    String agent,
  ) async {
    try {
      await _db.runTransaction((tx) async {
        final snap = await tx.get(ref);
        final d = snap.data();
        if (d == null || d['statut'] != 'affectee' || d['equipe'] != team) {
          throw StateError('deja prise');
        }
        tx.update(ref, {
          'statut': 'acceptee',
          'agentNom': agent,
          'accepteeLe': FieldValue.serverTimestamp(),
          'majLe': FieldValue.serverTimestamp(),
        });
        tx.set(ref.collection('journal').doc(), {
          'action': 'Mission acceptée par $agent (équipe $team)',
          'par': agent,
          'role': 'equipe',
          'uid': FirebaseAuth.instance.currentUser?.uid,
          'le': FieldValue.serverTimestamp(),
        });
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Une equipe prend une commande libre. Transaction : si deux equipes
  /// touchent en meme temps, une seule l'obtient.
  static Future<ClaimResult> claim(
    DocumentReference<Map<String, dynamic>> ref,
    String team,
    String agent,
  ) async {
    try {
      await _db.runTransaction((tx) async {
        // Les deux lectures partent en meme temps (1.7.2, remarque 68 :
        // une seule attente reseau au lieu de deux).
        final occ = _db.collection('occupation').doc(team);
        final reads = await Future.wait([tx.get(ref), tx.get(occ)]);
        final d = reads[0].data();
        if (d == null ||
            d['equipe'] != null ||
            !claimableStatuses.contains(d['statut'])) {
          throw StateError('deja prise');
        }
        // Une mission a la fois (verifie aussi par le serveur, 1.6.0).
        final last = reads[1].data()?['mission'];
        if (last is String && last != ref.id) {
          Map<String, dynamic>? m;
          try {
            m = (await tx.get(orders.doc(last))).data();
          } on FirebaseException {
            m = null; // reaffectee a une autre equipe : plus la notre
          }
          if (m != null &&
              m['equipe'] == team &&
              busyStatuses.contains(m['statut'])) {
            throw const _Busy();
          }
        }
        tx.set(occ, {'mission': ref.id, 'le': FieldValue.serverTimestamp()});
        tx.update(ref, {
          'equipe': team,
          'statut': 'acceptee',
          'agentNom': agent,
          'prisLibre': true,
          'accepteeLe': FieldValue.serverTimestamp(),
          'majLe': FieldValue.serverTimestamp(),
        });
        // Trace visible par les autres equipes : "deja prise par l'equipe X"
        // (sans les coordonnees du client).
        tx.set(_db.collection('prises').doc(ref.id), {
          'numero': d['numero'] ?? ref.id,
          'service': d['service'] ?? '',
          'categorie': d['categorie'],
          'quartier': d['quartier'] ?? '',
          'equipe': team,
          'agentNom': agent,
          'le': FieldValue.serverTimestamp(),
        });
        tx.set(ref.collection('journal').doc(), {
          'action': 'Commande libre prise par $agent (équipe $team)',
          'par': agent,
          'role': 'equipe',
          'uid': FirebaseAuth.instance.currentUser?.uid,
          'le': FieldValue.serverTimestamp(),
        });
      });
      return ClaimResult.ok;
    } on _Busy {
      return ClaimResult.busy;
    } on StateError {
      return ClaimResult.taken;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        // Une autre equipe l'a prise entre-temps : la commande n'est plus
        // lisible par nous, mais sa trace "deja prise" l'est.
        try {
          final t = await _db.collection('prises').doc(ref.id).get();
          if (t.exists && t.data()?['equipe'] != team) return ClaimResult.taken;
        } catch (_) {}
      }
      return switch (e.code) {
        'permission-denied' => ClaimResult.denied,
        'unavailable' || 'deadline-exceeded' => ClaimResult.offline,
        // Conflit de transaction : une autre equipe a ete plus rapide.
        'aborted' || 'failed-precondition' => ClaimResult.taken,
        _ => ClaimResult.error,
      };
    } catch (_) {
      return ClaimResult.error;
    }
  }

  /// Changement de statut par l'equipe (en route, arrivee, en cours, terminee).
  static Future<void> teamStatus(
    DocumentReference<Map<String, dynamic>> ref, {
    required String status,
    required String by,
    List<String>? agents,
    String? observations,
  }) {
    final b = _db.batch();
    b.update(ref, {
      'statut': status,
      'majLe': FieldValue.serverTimestamp(),
      if (status == 'terminee') 'termineeLe': FieldValue.serverTimestamp(),
      'agentsIntervenants': ?agents,
      'observations': ?observations,
    });
    _log(b, ref, 'Statut : $status', by: by, role: 'equipe');
    return b.commit();
  }

  static Future<void> saveObservations(
    DocumentReference<Map<String, dynamic>> ref,
    String text,
    String by,
  ) {
    final b = _db.batch();
    b.update(ref, {
      'observations': text,
      'majLe': FieldValue.serverTimestamp(),
    });
    _log(b, ref, 'Observations mises à jour', by: by, role: 'equipe');
    return b.commit();
  }

  /// Photo facultative, compressee, stockee dans Firestore (forfait gratuit).
  static Future<void> addPhoto(
    DocumentReference<Map<String, dynamic>> ref, {
    required String kind,
    required String base64Jpeg,
    required String by,
  }) => ref.collection('photos').add({
    'type': kind,
    'data': base64Jpeg,
    'par': by,
    'equipe': null,
    'le': FieldValue.serverTimestamp(),
  });

  static Stream<QuerySnapshot<Map<String, dynamic>>> photos(
    DocumentReference ref,
  ) => ref.collection('photos').snapshots();

  static Stream<QuerySnapshot<Map<String, dynamic>>> journal(
    DocumentReference ref,
  ) => ref.collection('journal').orderBy('le').snapshots();

  // ------------------------------------------------------- Paiements

  static CollectionReference<Map<String, dynamic>> get payments =>
      _db.collection('paiements');

  /// L'agent declare un paiement recu. Il reste a valider par la direction.
  static Stream<List<Doc>> teamPayments(String team) =>
      payments.where('equipe', isEqualTo: team).snapshots().map((s) => s.docs);

  static Stream<List<Doc>> teamExpenses(String team) => _db
      .collection('depenses')
      .where('equipe', isEqualTo: team)
      .snapshots()
      .map((s) => s.docs);

  static Future<DocumentReference<Map<String, dynamic>>> declarePayment({
    required Map<String, dynamic> order,
    required String orderId,
    required int amount,
    required String mode,
    required String by,
    required String team,
  }) {
    return payments.add({
      'commandeId': orderId,
      'numero': order['numero'] ?? orderId,
      'clientNom': order['nom'],
      'montant': amount,
      'mode': mode,
      'declarePar': by,
      'equipe': team,
      'uid': FirebaseAuth.instance.currentUser?.uid,
      'statut': 'declare',
      'creeLe': FieldValue.serverTimestamp(),
    });
  }

  /// Validation par la direction : met a jour le montant paye et le statut.
  static Future<void> validatePayment(
    DocumentReference<Map<String, dynamic>> paymentRef,
    bool accept,
  ) {
    return _db.runTransaction((tx) async {
      final p = (await tx.get(paymentRef)).data();
      if (p == null || p['statut'] != 'declare') return;
      if (accept) {
        final oRef = orders.doc('${p['commandeId']}');
        final o = (await tx.get(oRef)).data();
        if (o == null) throw const OrderGone();
        final paid =
            ((o['montantPaye'] as num?)?.toInt() ?? 0) +
            (p['montant'] as num).toInt();
        final due = o['surDevis'] == true
            ? (o['montantDevis'] as num?)?.toInt() ?? 0
            : (o['total'] as num?)?.toInt() ?? 0;
        tx.update(oRef, {
          'montantPaye': paid,
          'statutPaiement': paymentStatusFor(due, paid),
          'paiementMode': p['mode'],
          'majLe': FieldValue.serverTimestamp(),
        });
        tx.set(oRef.collection('journal').doc(), {
          'action': 'Paiement validé : ${p['montant']} FCFA (${p['mode']})',
          'par': 'Direction',
          'role': 'direction',
          'uid': FirebaseAuth.instance.currentUser?.uid,
          'le': FieldValue.serverTimestamp(),
        });
      }
      tx.update(paymentRef, {
        'statut': accept ? 'valide' : 'rejete',
        'valideLe': FieldValue.serverTimestamp(),
      });
    });
  }

  // -------------------------------------------------------- Depenses

  static CollectionReference<Map<String, dynamic>> get expenses =>
      _db.collection('depenses');

  static Future<void> addExpense({
    required DateTime date,
    required String kind,
    required int amount,
    String? orderId,
    required String team,
    required String agent,
    String note = '',
    bool byDirection = false,
  }) => expenses.add({
    // Depense d'equipe : validee ensuite par la direction (1.7.1).
    'statut': byDirection ? 'valide' : 'a_valider',
    'date': Timestamp.fromDate(date),
    'nature': kind,
    'montant': amount,
    'commandeId': orderId,
    'equipe': team,
    'agentNom': agent,
    'observation': note,
    'uid': FirebaseAuth.instance.currentUser?.uid,
    'creeLe': FieldValue.serverTimestamp(),
  });

  /// Heure de passage annoncee au client (facultative), ex. "14:30".
  static Future<void> setArrivalTime(
    DocumentReference<Map<String, dynamic>> ref,
    String? time,
    String by,
  ) {
    final b = _db.batch();
    b.update(ref, {
      'heurePassage': time,
      'majLe': FieldValue.serverTimestamp(),
    });
    _log(
      b,
      ref,
      time == null ? 'Heure de passage retirée' : 'Heure de passage : $time',
      by: by,
      role: 'equipe',
    );
    return b.commit();
  }

  /// Commandes prises recemment (toutes equipes), sans donnees client.
  static Stream<List<Doc>> recentlyTaken() => _db
      .collection('prises')
      .where(
        'le',
        isGreaterThan: Timestamp.fromDate(
          DateTime.now().subtract(const Duration(hours: 24)),
        ),
      )
      .orderBy('le', descending: true)
      .snapshots()
      .map((s) => s.docs);

  // -------------------------------------------------- Actions direction

  /// Supprime une commande et son historique, ses photos et sa trace.
  static Future<void> deleteOrder(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    for (final sub in ['journal', 'photos']) {
      final docs = (await ref.collection(sub).get()).docs;
      for (var i = 0; i < docs.length; i += 400) {
        final b = _db.batch();
        for (final d in docs.skip(i).take(400)) {
          b.delete(d.reference);
        }
        await b.commit();
      }
    }
    final b = _db.batch();
    b.delete(_db.collection('prises').doc(ref.id));
    b.delete(_db.collection('suivi').doc(ref.id));
    b.delete(_db.collection('avis').doc(ref.id));
    b.delete(_db.collection('notes').doc(ref.id));
    b.delete(ref);
    await b.commit();
  }

  /// Efface toutes les donnees d'essai : commandes (avec historique et
  /// photos), paiements, depenses, traces et positions. Les comptes, les
  /// equipes, les quartiers et les services sont gardes.
  static Future<int> resetTestData({void Function(String)? progress}) async {
    var n = 0;
    final orderDocs = (await orders.get()).docs;
    for (final d in orderDocs) {
      await deleteOrder(d.reference);
      n++;
      progress?.call('Commandes : $n / ${orderDocs.length}');
    }
    for (final c in [
      'paiements',
      'depenses',
      'prises',
      'positionsEquipes',
      'occupation',
    ]) {
      progress?.call(c);
      final docs = (await _db.collection(c).get()).docs;
      for (var i = 0; i < docs.length; i += 400) {
        final b = _db.batch();
        for (final d in docs.skip(i).take(400)) {
          b.delete(d.reference);
        }
        await b.commit();
      }
      n += docs.length;
    }
    return n;
  }

  static Future<void> adminUpdate(
    DocumentReference<Map<String, dynamic>> ref,
    Map<String, dynamic> changes,
    String action,
  ) {
    final b = _db.batch();
    b.update(ref, {...changes, 'majLe': FieldValue.serverTimestamp()});
    _log(b, ref, action, by: 'Direction', role: 'direction');
    return b.commit();
  }
}

typedef Doc = QueryDocumentSnapshot<Map<String, dynamic>>;
