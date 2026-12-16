import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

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

/// Le client a-t-il une commande qui merite d'etre suivie appli fermee ?
bool clientHasActive(Iterable<Map<String, dynamic>> orders) =>
    orders.any((o) => activeStatuses.contains(o['statut']));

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
  final Map<String, (Object?, Object?)> _last = {};
  int _id = 300000;

  void start() {
    _sub = FirebaseFirestore.instance
        .collection('commandes')
        .where('clientId', isEqualTo: uid)
        .snapshots()
        .listen(_onSnap, onError: (_) {});
  }

  void _onSnap(QuerySnapshot<Map<String, dynamic>> snap) {
    final first = _last.isEmpty;
    for (final doc in snap.docs) {
      final d = doc.data();
      final before = _last[doc.id];
      _last[doc.id] = (d['statut'], d['heurePassage']);
      if (first || before == null) continue;
      final m = clientMessage(before.$1, before.$2, d, ar);
      if (m != null) _show(m.title, m.body);
    }
    if (!clientHasActive(snap.docs.map((d) => d.data()))) onIdle();
  }

  Future<void> _show(String title, String body) async {
    try {
      await plugin.show(
        id: _id++,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'commandes',
            'Commandes',
            channelDescription: 'Commandes, missions et statuts',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (_) {}
  }

  void stop() => _sub?.cancel();
}
