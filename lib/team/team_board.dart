import '../finance.dart';
import '../models.dart';

/// Repartition des commandes pour l'espace equipe. Fonction pure (testee) :
/// elle ne doit jamais planter, meme si un champ manque dans une commande
/// (bug du 14/12 : ecran gris des qu'une mission etait en cours).
class TeamBoard {
  final List<Map<String, dynamic>> pool;
  final List<Map<String, dynamic>> active;
  final List<Map<String, dynamic>> all;
  TeamBoard._(this.pool, this.active, this.all);

  factory TeamBoard.of({
    required String team,
    required Iterable<Map<String, dynamic>> poolOrders,
    required Iterable<Map<String, dynamic>> teamOrders,
  }) {
    final pool = [
      for (final o in poolOrders)
        if (o['equipe'] == null &&
            claimableStatuses.contains(o['statut']) &&
            teamHandles(team, o['categorie']))
          o
    ];
    final all = teamOrders.toList();
    final active = [
      for (final o in all)
        if (activeStatuses.contains(o['statut'])) o
    ]..sort((a, b) => _rank(a).compareTo(_rank(b)));
    return TeamBoard._(pool, active, all);
  }

  /// Mission en cours d'abord (sur le terrain), puis acceptees, puis
  /// affectees en attente d'acceptation.
  static int _rank(Map<String, dynamic> o) => switch (o['statut']) {
        'en_cours' => 0,
        'arrivee' => 1,
        'en_route' => 2,
        'acceptee' => 3,
        _ => 4,
      };

  /// Missions terminees ou annulees dans la periode (date de fin, sinon
  /// date prevue, sinon date de creation).
  List<Map<String, dynamic>> past(bool Function(DateTime?) inPeriod) => [
        for (final o in all.reversed)
          if (!activeStatuses.contains(o['statut']) &&
              inPeriod(asDate(o['termineeLe']) ??
                  asDate(o['dateIntervention']) ??
                  asDate(o['creeLe'])))
            o
      ];
}

/// Gains d'une journee : par agent (commission 6 % NADIF + pause 500 FCFA).
class DayPay {
  final String day; // AAAA-MM-JJ
  final Map<String, AgentPay> agents;
  DayPay(this.day, this.agents);
  int get total => agents.values.fold(0, (s, a) => s + a.total);
}

/// Commissions jour par jour (le plus recent d'abord) pour les missions
/// AMANA NADIF terminees de l'equipe dans la periode.
List<DayPay> payByDay(Iterable<Map<String, dynamic>> orders,
    bool Function(DateTime?) inPeriod) {
  final byDay = <String, List<Map<String, dynamic>>>{};
  for (final o in orders) {
    final d = asDate(o['termineeLe']) ?? asDate(o['dateIntervention']);
    if (d == null || !inPeriod(d)) continue;
    byDay.putIfAbsent(dayKey(d), () => []).add(o);
  }
  final out = [
    for (final e in byDay.entries)
      if (nadifPay(e.value).isNotEmpty) DayPay(e.key, nadifPay(e.value))
  ]..sort((a, b) => b.day.compareTo(a.day));
  return out;
}
