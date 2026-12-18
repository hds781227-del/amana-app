import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'models.dart';

/// Sonnerie des nouvelles commandes (14/12) : equipes et direction.
/// Une notification "insistante" (le son se repete) par commande, tant
/// qu'aucune equipe ne l'a prise. Rappel toutes les 2 minutes. Elle
/// s'arrete toute seule des que la commande est prise ou affectee.
///
/// Utilisee dans le service Android permanent (appli fermee) et, sinon,
/// dans l'appli ouverte.
class OrderAlarm {
  final FlutterLocalNotificationsPlugin plugin;
  final String role; // 'team' ou 'direction'
  final String? team;
  final bool ar;
  OrderAlarm(this.plugin, {required this.role, this.team, this.ar = false});

  // v2 (1.7.2, remarque 73) : carillon doux toutes les 3 s. Android ne
  // permet pas de changer le son d'un canal : nouveau canal.
  static const channelId = 'alerte_commandes_v2';
  static const remindEvery = Duration(minutes: 2);

  /// Seules les commandes recentes sonnent (pas les vieux essais).
  static const maxAge = Duration(hours: 24);

  final Map<String, Map<String, dynamic>> _ringing = {};
  final List<StreamSubscription> _subs = [];
  Timer? _timer;
  List<Map<String, dynamic>> _pool = const [];
  List<Map<String, dynamic>> _assigned = const [];

  static int idFor(String orderId) =>
      500000 + (orderId.hashCode & 0x7fffffff) % 400000;

  static Future<void> createChannel(FlutterLocalNotificationsPlugin p) async {
    final android = p
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    try {
      await android?.deleteNotificationChannel(
        channelId: 'alerte_commandes_v1',
      );
    } catch (_) {}
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelId,
        'Nouvelles commandes (sonnerie)',
        description: 'Sonne jusqu\'à ce qu\'une équipe prenne la commande',
        importance: Importance.max,
        playSound: true,
        sound: RawResourceAndroidNotificationSound('amana_carillon'),
        enableVibration: true,
      ),
    );
  }

  /// Commandes qui doivent sonner pour ce profil.
  static List<Map<String, dynamic>> pending({
    required String role,
    String? team,
    required Iterable<Map<String, dynamic>> pool,
    Iterable<Map<String, dynamic>> assigned = const [],
    DateTime? now,
  }) {
    final limit = (now ?? DateTime.now()).subtract(maxAge);
    bool recent(Map<String, dynamic> o) {
      final c = o['creeLe'];
      final d = c is Timestamp ? c.toDate() : (c is DateTime ? c : null);
      // Sans date (ecriture locale pas encore confirmee) : c'est nouveau.
      return d == null || d.isAfter(limit);
    }

    return [
      for (final o in pool)
        if (o['equipe'] == null &&
            claimableStatuses.contains(o['statut']) &&
            recent(o) &&
            (role == 'direction' ||
                (team != null && teamHandles(team, o['categorie']))))
          o,
      if (role == 'team')
        for (final o in assigned)
          if (o['equipe'] == team && o['statut'] == 'affectee' && recent(o)) o,
    ];
  }

  void start({bool ownTimer = true}) {
    stop();
    final db = FirebaseFirestore.instance;
    _subs.add(
      db
          .collection('commandes')
          .where('equipe', isNull: true)
          .snapshots()
          .listen((s) {
            _pool = [
              for (final d in s.docs) {...d.data(), 'id': d.id},
            ];
            _refresh();
          }, onError: (_) {}),
    );
    if (role == 'team' && team != null) {
      _subs.add(
        db
            .collection('commandes')
            .where('equipe', isEqualTo: team)
            .snapshots()
            .listen((s) {
              _assigned = [
                for (final d in s.docs) {...d.data(), 'id': d.id},
              ];
              _refresh();
            }, onError: (_) {}),
      );
    }
    if (ownTimer) _timer = Timer.periodic(remindEvery, (_) => remind());
  }

  void _refresh() {
    final now = pending(
      role: role,
      team: team,
      pool: _pool,
      assigned: _assigned,
    );
    final ids = {for (final o in now) '${o['id']}': o};
    for (final id in _ringing.keys.toList()) {
      if (!ids.containsKey(id)) {
        _ringing.remove(id);
        plugin.cancel(id: idFor(id)).ignore();
      }
    }
    for (final e in ids.entries) {
      if (!_ringing.containsKey(e.key)) {
        _ringing[e.key] = e.value;
        _show(e.key, e.value);
      }
    }
  }

  /// Fait sonner a nouveau les commandes toujours pas prises.
  void remind() {
    for (final e in _ringing.entries) {
      _show(e.key, e.value);
    }
  }

  Future<void> _show(String id, Map<String, dynamic> o) async {
    final assigned = o['statut'] == 'affectee';
    final title = assigned
        ? (ar
              ? 'مهمة جديدة لفريقك – اضغط للقبول'
              : 'Mission affectée à votre équipe : à accepter')
        : (ar ? 'طلب جديد – بانتظار فريق' : 'Nouvelle commande : à prendre');
    final body =
        '${o['service'] ?? ''} · ${o['quartier'] ?? ''} · ${o['nom'] ?? ''}'
            .trim();
    await ring(plugin, idFor(id), title, body);
  }

  /// Notification qui sonne (son AMANA repete jusqu'a ce qu'on regarde).
  static Future<void> ring(
    FlutterLocalNotificationsPlugin plugin,
    int id,
    String title,
    String body,
  ) async {
    try {
      await plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            'Nouvelles commandes (sonnerie)',
            channelDescription:
                'Sonne jusqu\'à ce qu\'une équipe prenne la commande',
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.message,
            playSound: true,
            sound: const RawResourceAndroidNotificationSound('amana_carillon'),
            // FLAG_INSISTENT : le son se repete jusqu'a ce qu'on regarde.
            additionalFlags: Int32List.fromList(const [4]),
            visibility: NotificationVisibility.public,
            ticker: title,
          ),
          iOS: const DarwinNotificationDetails(presentSound: true),
        ),
      );
    } catch (_) {}
  }

  void stop() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _timer?.cancel();
    _timer = null;
    for (final id in _ringing.keys) {
      plugin.cancel(id: idFor(id)).ignore();
    }
    _ringing.clear();
  }
}
