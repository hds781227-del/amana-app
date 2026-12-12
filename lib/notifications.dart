import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'app_state.dart';
import 'catalog.dart';
import 'models.dart';

/// Notifications gratuites (forfait Firebase Spark) : l'appli ecoute les
/// commandes en temps reel et affiche une notification sur le telephone
/// quand quelque chose change. Elles arrivent tant que l'appli tourne
/// (ouverte ou en arriere-plan recent). Les notifications garanties appli
/// fermee demanderont le forfait Blaze (Cloud Functions).
class Notifier {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static StreamSubscription? _sub;
  static StreamSubscription? _paySub;
  static int _id = 0;
  static bool _ready = false;

  static Future<void> init() async {
    if (_ready) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    try {
      await _plugin.initialize(settings: settings);
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _ready = true;
    } catch (_) {}
  }

  static Future<void> _show(String title, String body) async {
    if (!_ready) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails('commandes', 'Commandes',
          channelDescription: 'Commandes, missions et statuts',
          importance: Importance.high,
          priority: Priority.high),
      iOS: DarwinNotificationDetails(),
    );
    try {
      await _plugin.show(
          id: _id++, title: title, body: body, notificationDetails: details);
    } catch (_) {}
  }

  static String _status(Object? s, bool ar) {
    final l = statusLabels[s];
    return l == null ? '$s' : (ar ? l.ar : l.fr);
  }

  /// Demarre l'ecoute adaptee au profil connecte.
  static void start(AppState state) {
    stop();
    final db = FirebaseFirestore.instance;
    final uid = state.uid;
    final ar = state.lang == 'ar';
    Query<Map<String, dynamic>>? q;
    switch (state.role) {
      case Role.direction:
        q = db.collection('commandes').orderBy('creeLe', descending: true).limit(100);
        _paySub = db
            .collection('paiements')
            .where('statut', isEqualTo: 'declare')
            .snapshots()
            .skip(1)
            .listen((snap) {
          for (final c in snap.docChanges) {
            if (c.type == DocumentChangeType.added) {
              final d = c.doc.data()!;
              _show(ar ? 'دفعة مُصرَّح بها' : 'Paiement déclaré',
                  '${d['numero']} · ${d['montant']} FCFA · ${d['declarePar'] ?? ''}');
            }
          }
        }, onError: (_) {});
      case Role.team:
        if (state.team != null) {
          q = db.collection('commandes').where('equipe', isEqualTo: state.team);
          // Commandes libres : toutes les equipes sont prevenues.
          _paySub = db
              .collection('commandes')
              .where('equipe', isNull: true)
              .snapshots()
              .skip(1)
              .listen((snap) {
            for (final c in snap.docChanges) {
              final d = c.doc.data();
              if (c.type == DocumentChangeType.added &&
                  d != null &&
                  teamHandles(state.team!, d['categorie'])) {
                _show(ar ? 'طلب جديد متاح' : 'Nouvelle commande libre',
                    '${d['numero']} · ${d['service'] ?? ''} · ${d['quartier'] ?? ''}');
              }
            }
          }, onError: (_) {});
        }
      case Role.client:
        if (uid != null) {
          q = db.collection('commandes').where('clientId', isEqualTo: uid);
        }
      default:
        q = null;
    }
    if (q == null) return;
    final role = state.role;
    _sub = q.snapshots().skip(1).listen((snap) {
      for (final c in snap.docChanges) {
        final d = c.doc.data();
        if (d == null) continue;
        final num = d['numero'] ?? c.doc.id;
        final st = _status(d['statut'], ar);
        if (c.type == DocumentChangeType.added) {
          if (role == Role.direction) {
            final cat = categoryLabels.entries
                .where((e) => categoryCodes[e.key] == d['categorie'])
                .map((e) => ar ? e.value.ar : e.value.fr)
                .firstOrNull;
            _show(
                d['surDevis'] == true
                    ? (ar ? 'طلب عرض سعر جديد' : 'Nouvelle demande de devis')
                    : (ar ? 'طلب جديد' : 'Nouvelle commande'),
                '$num · ${cat ?? ''} · ${d['nom'] ?? ''}');
          } else if (role == Role.team && d['prisLibre'] != true) {
            _show(ar ? 'مهمة جديدة' : 'Nouvelle mission affectée',
                '$num · ${d['service'] ?? ''} · ${d['quartier'] ?? ''}');
          }
        } else if (c.type == DocumentChangeType.modified) {
          _show('$num', st);
        }
      }
    }, onError: (_) {});
  }

  static void stop() {
    _sub?.cancel();
    _paySub?.cancel();
    _sub = null;
    _paySub = null;
  }
}
