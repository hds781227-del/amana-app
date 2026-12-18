import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'finance.dart';
import 'models.dart';

/// Message a montrer au client quand sa commande change (null = rien).
/// Partage entre l'appli ouverte et le service Android (appli fermee).
({String title, String body})? clientMessage(
  Object? beforeStatus,
  Object? beforeHour,
  Map<String, dynamic> d,
  bool ar,
) {
  final st = d['statut'];
  final team = '${d['equipe'] ?? ''}';
  final h = '${d['heurePassage'] ?? ''}';
  final num = '${d['numero'] ?? ''}';
  if (beforeStatus != st && st == 'acceptee') {
    return (
      title: ar ? 'تم قبول طلبك ✔' : 'Votre commande est acceptée ✔',
      body: h.isEmpty
          ? (ar
                ? 'الفريق $team سيتصل بك لتحديد الموعد.'
                : 'L\'équipe $team vous appellera pour l\'heure de passage.')
          : (ar
                ? 'الفريق $team · المرور الساعة $h'
                : 'Équipe $team · passage prévu à $h'),
    );
  }
  if (beforeStatus != st && st == 'arrivee') {
    return (
      title: ar ? 'وصل فريقك 🚗' : 'Votre équipe est arrivée 🚗',
      body: ar
          ? 'الفريق $team ينتظرك في الخارج.'
          : 'L\'équipe $team vous attend dehors.',
    );
  }
  if (beforeStatus != st) {
    final l = statusLabels[st];
    return (title: num, body: l == null ? '$st' : (ar ? l.ar : l.fr));
  }
  if (beforeHour != d['heurePassage'] && h.isNotEmpty) {
    return (
      title: ar ? 'موعد المرور' : 'Heure de passage',
      body: ar ? 'سيمر الفريق الساعة $h' : 'L\'équipe passera à $h ($num)',
    );
  }
  return null;
}

/// Notification client ; l'arrivee de l'equipe a son propre son : 4 petits
/// bips ronds (remarque 67, choix D du 18/12).
NotificationDetails clientNotification({bool arrival = false}) => arrival
    ? const NotificationDetails(
        android: AndroidNotificationDetails(
          'arrivee_equipe_v1',
          'Arrivée de l\'équipe',
          channelDescription: 'Votre équipe est devant chez vous',
          importance: Importance.max,
          priority: Priority.max,
          playSound: true,
          sound: RawResourceAndroidNotificationSound('amana_arrivee'),
        ),
        iOS: DarwinNotificationDetails(sound: 'arrivee.wav'),
      )
    : const NotificationDetails(
        android: AndroidNotificationDetails(
          'commandes',
          'Commandes',
          channelDescription: 'Commandes, missions et statuts',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      );

/// Le client a-t-il une commande qui merite d'etre suivie appli fermee ?
/// Une commande sans nouvelle depuis 24 h ne compte plus : la
/// notification fixe ne reste pas pour toujours (analyse 62c).
bool clientHasActive(Iterable<Map<String, dynamic>> orders, [DateTime? now]) {
  final t = now ?? DateTime.now();
  return orders.any((o) {
    if (!activeStatuses.contains(o['statut'])) return false;
    final last = asDate(o['majLe']) ?? asDate(o['creeLe']);
    return last == null || t.difference(last) < const Duration(hours: 24);
  });
}

/// Suivi des commandes du client dans le service Android (1.6.0) : le
/// client est prevenu meme appli fermee quand une equipe accepte, donne
/// l'heure, arrive... Le service s'arrete tout seul quand plus aucune
/// commande n'est en cours ([onIdle]).
class ClientWatch {
  final FlutterLocalNotificationsPlugin plugin;
  final String uid;
  final bool ar;
  final void Function() onIdle;
  ClientWatch(
    this.plugin, {
    required this.uid,
    required this.ar,
    required this.onIdle,
  });

  StreamSubscription? _sub;
  Timer? _check;
  List<Map<String, dynamic>> _orders = const [];
  final Map<String, (Object?, Object?)> _last = {};
  int _id = 300000;

  void start() {
    _sub = FirebaseFirestore.instance
        .collection('commandes')
        .where('clientId', isEqualTo: uid)
        .snapshots()
        .listen(_onSnap, onError: (_) {});
    // Sans nouvelle depuis 24 h : on s'arrete aussi (analyse 62c).
    _check = Timer.periodic(const Duration(minutes: 30), (_) {
      if (_orders.isNotEmpty && !clientHasActive(_orders)) onIdle();
    });
  }

  void _onSnap(QuerySnapshot<Map<String, dynamic>> snap) {
    final first = _last.isEmpty;
    for (final doc in snap.docs) {
      final d = doc.data();
      final before = _last[doc.id];
      _last[doc.id] = (d['statut'], d['heurePassage']);
      if (first || before == null) continue;
      final m = clientMessage(before.$1, before.$2, d, ar);
      if (m != null) {
        _show(
          m.title,
          m.body,
          arrival: before.$1 != 'arrivee' && d['statut'] == 'arrivee',
        );
      }
    }
    _orders = [for (final d in snap.docs) d.data()];
    if (!clientHasActive(_orders)) onIdle();
  }

  Future<void> _show(String title, String body, {bool arrival = false}) async {
    try {
      await plugin.show(
        id: _id++,
        title: title,
        body: body,
        notificationDetails: clientNotification(arrival: arrival),
      );
    } catch (_) {}
  }

  void stop() {
    _sub?.cancel();
    _check?.cancel();
  }
}
