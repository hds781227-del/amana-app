import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'alarm.dart';
import 'app_state.dart';
import 'background.dart';
import 'client_watch.dart';
import 'models.dart';

/// Notifications gratuites (forfait Firebase Spark) : l'appli ecoute les
/// commandes en temps reel et affiche une notification sur le telephone
/// quand quelque chose change.
/// Nouvelles commandes (equipes, direction) : sonnerie continue geree par
/// [OrderAlarm], dans un service Android permanent (appli fermee aussi,
/// decision du 14/12). Sur iPhone : seulement appli ouverte.
class Notifier {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static StreamSubscription? _sub;
  static StreamSubscription? _paySub;
  static int _id = 0;
  static bool _ready = false;
  static OrderAlarm? _alarm;
  static String? _key;
  static final Map<String, (Object?, Object?)> _last = {};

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
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await OrderAlarm.createChannel(_plugin);
      _ready = true;
    } catch (_) {}
  }

  static Future<void> _show(String title, String body) async {
    if (!_ready) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'commandes',
        'Commandes',
        channelDescription: 'Commandes, missions et statuts',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    try {
      await _plugin.show(
        id: _id++,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (_) {}
  }

  static String _status(Object? s, bool ar) {
    final l = statusLabels[s];
    return l == null ? '$s' : (ar ? l.ar : l.fr);
  }

  /// Demarre l'ecoute adaptee au profil connecte.
  static void start(AppState state) {
    _state = state;
    final key = '${state.role}|${state.team}|${state.uid}|${state.lang}';
    if (key == _key) return;
    _key = key;
    stop();
    final db = FirebaseFirestore.instance;
    final uid = state.uid;
    final ar = state.lang == 'ar';
    Query<Map<String, dynamic>>? q;
    switch (state.role) {
      case Role.direction:
        _clientService = false;
        _ring(state, 'direction', null, ar);
        q = db
            .collection('commandes')
            .orderBy('creeLe', descending: true)
            .limit(100);
        _paySub = db
            .collection('paiements')
            .where('statut', isEqualTo: 'declare')
            .snapshots()
            .skip(1)
            .listen((snap) {
              for (final c in snap.docChanges) {
                if (c.type == DocumentChangeType.added) {
                  final d = c.doc.data()!;
                  _show(
                    ar ? 'دفعة مُصرَّح بها' : 'Paiement déclaré',
                    '${d['numero']} · ${d['montant']} FCFA · ${d['declarePar'] ?? ''}',
                  );
                }
              }
            }, onError: (_) {});
      case Role.team:
        _clientService = false;
        if (state.team != null) {
          _ring(state, 'team', state.team, ar);
          q = db.collection('commandes').where('equipe', isEqualTo: state.team);
        }
      case Role.client:
        if (uid != null) {
          q = db.collection('commandes').where('clientId', isEqualTo: uid);
        }
      default:
        BackgroundWatch.stop();
        q = null;
    }
    if (q == null) return;
    final role = state.role;
    _last.clear();
    _sub = q.snapshots().listen((snap) {
      final first = _last.isEmpty;
      if (role == Role.client) _followClient(snap, ar);
      for (final c in snap.docChanges) {
        final d = c.doc.data();
        if (d == null) continue;
        final id = c.doc.id;
        final before = _last[id];
        _last[id] = (d['statut'], d['heurePassage']);
        if (first || c.type != DocumentChangeType.modified || before == null) {
          continue;
        }
        final num = d['numero'] ?? id;
        final st = _status(d['statut'], ar);
        if (role == Role.client) {
          // Appli fermee : c'est le service Android qui previent (1.6.0).
          if (_clientService) continue;
          final m = clientMessage(before.$1, before.$2, d, ar);
          if (m != null) _show(m.title, m.body);
        } else if (before.$1 != d['statut']) {
          _show('$num', st);
        }
      }
    }, onError: (_) {});
  }

  /// Sonnerie des nouvelles commandes : service Android permanent si
  /// possible, sinon dans l'appli ouverte.
  static void _ring(AppState state, String role, String? team, bool ar) {
    BackgroundWatch.start(role: role, team: team, ar: ar).then((ok) {
      if (ok || _key == null) return;
      _alarm = OrderAlarm(_plugin, role: role, team: team, ar: ar)..start();
    });
  }

  /// Client : le service Android tourne tant qu'une commande est en cours,
  /// pour prevenir le client meme appli fermee (1.6.0).
  static bool _clientService = false;
  static void _followClient(QuerySnapshot<Map<String, dynamic>> snap, bool ar) {
    final active = clientHasActive(snap.docs.map((d) => d.data()));
    if (active && !_clientService) {
      _clientService = true;
      BackgroundWatch.start(role: 'client', ar: ar).then((ok) {
        if (!ok) _clientService = false;
      });
    } else if (!active && _clientService) {
      _clientService = false;
      BackgroundWatch.stop();
    }
  }

  static AppState? _state;

  /// Relance l'ecoute (bouton « Relancer » de la verification sonnerie).
  static void restart() {
    final st = _state;
    if (st == null) return;
    _key = null;
    start(st);
  }

  /// Essai de la sonnerie (1.7.0, remarque 45).
  static Future<void> testRing(bool ar) async {
    await init();
    await OrderAlarm.ring(
      _plugin,
      499999,
      ar ? 'تجربة الرنين' : 'Essai de la sonnerie AMANA',
      ar
          ? 'هكذا يرن الهاتف عند وصول طلب جديد.'
          : 'C\'est ainsi que le téléphone sonnera à chaque nouvelle commande.',
    );
    Future.delayed(
      const Duration(seconds: 20),
      () => _plugin.cancel(id: 499999),
    );
  }

  static void stop() {
    _alarm?.stop();
    _alarm = null;
    _sub?.cancel();
    _paySub?.cancel();
    _sub = null;
    _paySub = null;
  }
}
