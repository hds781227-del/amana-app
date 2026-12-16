import 'finance.dart';

/// Jour du planning d'une commande : date souhaitee si elle existe, sinon
/// jour d'acceptation, sinon jour de creation.
DateTime? planDay(Map<String, dynamic> o) =>
    asDate(o['dateIntervention']) ??
    asDate(o['accepteeLe']) ??
    asDate(o['affecteeLe']) ??
    asDate(o['creeLe']);

/// Statut affiche dans le planning (vocabulaire du document de la direction).
String planStatus(Map<String, dynamic> o, {String? forTeam}) {
  if (forTeam != null &&
      o['equipe'] != forTeam &&
      ((o['equipesPrecedentes'] as List?) ?? const []).contains(forTeam)) {
    return 'Remplacé';
  }
  return switch (o['statut']) {
    'acceptee' => 'Confirmé',
    'en_route' || 'arrivee' || 'en_cours' => 'En cours',
    'terminee' => 'Terminé',
    'absent' => 'Absent',
    'annulee' => 'Annulé',
    _ => 'En attente',
  };
}

int _minutes(String hhmm) {
  final p = hhmm.split(':');
  return (int.tryParse(p[0]) ?? 0) * 60 +
      (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
}

/// Une ligne du planning : numero, heure de passage eventuelle, commande.
/// Plus de creneaux horaires (remarque 60, 16/12) : l'heure d'arrivee
/// vient du suivi en direct.
class PlanRow {
  final String label;
  final String from;
  final Map<String, dynamic> order;
  const PlanRow(this.label, this.from, this.order);
  String get hours => from.isEmpty ? '—' : from.replaceAll(':', 'h');
}

/// Planning d'une equipe pour un jour : ses commandes, dans l'ordre
/// (heure de passage si la direction l'a donnee, sinon ordre d'arrivee).
List<PlanRow> teamDayPlan(
  Iterable<Map<String, dynamic>> orders,
  String team,
  DateTime day,
) {
  bool sameDay(DateTime? d) =>
      d != null &&
      d.year == day.year &&
      d.month == day.month &&
      d.day == day.day;
  int created(Map<String, dynamic> o) =>
      asDate(o['creeLe'])?.millisecondsSinceEpoch ?? 0;
  final list =
      [
        for (final o in orders)
          if ((o['equipe'] == team ||
                  ((o['equipesPrecedentes'] as List?) ?? const []).contains(
                    team,
                  )) &&
              sameDay(planDay(o)))
            o,
      ]..sort((a, b) {
        final h = _minutes('${a['heurePassage'] ?? '99:99'}')
            .compareTo(_minutes('${b['heurePassage'] ?? '99:99'}'));
        return h != 0 ? h : created(a).compareTo(created(b));
      });
  return [
    for (var i = 0; i < list.length; i++)
      PlanRow('${i + 1}', '${list[i]['heurePassage'] ?? ''}', list[i]),
  ];
}
