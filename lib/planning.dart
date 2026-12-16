import 'finance.dart';
import 'models.dart';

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

/// Une ligne du planning : creneau (ou hors creneau) et commande eventuelle.
class PlanRow {
  final String label; // "1", "2", ... ou "R"
  final String from;
  final String to;
  final Map<String, dynamic>? order;
  const PlanRow(this.label, this.from, this.to, this.order);
  String get hours =>
      '${from.replaceAll(':', 'h')} – ${to.replaceAll(':', 'h')}';
}

/// Planning d'une equipe pour un jour : les 4 creneaux, puis la reserve.
/// Chaque commande va dans le creneau qui contient son heure de passage ;
/// celles sans heure ou en double remplissent les creneaux libres, puis la
/// reserve.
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
  final list =
      [
        for (final o in orders)
          if ((o['equipe'] == team ||
                  ((o['equipesPrecedentes'] as List?) ?? const []).contains(
                    team,
                  )) &&
              sameDay(planDay(o)))
            o,
      ]..sort(
        (a, b) =>
            _minutes('${a['heurePassage'] ?? '99:99'}')
                .compareTo(_minutes('${b['heurePassage'] ?? '99:99'}')),
      );
  final slots = [...daySlots, ...reserveSlots];
  final placed = List<Map<String, dynamic>?>.filled(slots.length, null);
  final extra = <Map<String, dynamic>>[];
  for (final o in list) {
    final h = '${o['heurePassage'] ?? ''}';
    var i = -1;
    if (h.contains(':')) {
      final m = _minutes(h);
      i = slots.indexWhere(
        (s) => m >= _minutes(s.$1) - 30 && m < _minutes(s.$2),
      );
    }
    if (i >= 0 && placed[i] == null) {
      placed[i] = o;
    } else {
      extra.add(o);
    }
  }
  for (final o in extra) {
    final i = placed.indexOf(null);
    if (i >= 0) placed[i] = o;
  }
  final rows = <PlanRow>[
    for (var i = 0; i < slots.length; i++)
      PlanRow(
        i < daySlots.length ? '${i + 1}' : 'R',
        slots[i].$1,
        slots[i].$2,
        placed[i],
      ),
  ];
  // Au-dela de 6 : lignes supplementaires sans creneau.
  final shown = placed.whereType<Map<String, dynamic>>().toSet();
  for (final o in list) {
    if (!shown.contains(o)) {
      rows.add(PlanRow('R', '${o['heurePassage'] ?? '—'}', '', o));
    }
  }
  return rows;
}

/// Prochain creneau libre (heure de debut) pour une equipe aujourd'hui.
String? nextFreeSlot(
  Iterable<Map<String, dynamic>> teamOrders,
  String team,
  DateTime now,
) {
  final taken = {
    for (final r in teamDayPlan(teamOrders, team, now))
      if (r.order != null && busyOrDone(r.order!)) r.from,
  };
  final nowMin = now.hour * 60 + now.minute;
  for (final s in [...daySlots, ...reserveSlots]) {
    if (_minutes(s.$1) + 30 >= nowMin && !taken.contains(s.$1)) return s.$1;
  }
  return null;
}

bool busyOrDone(Map<String, dynamic> o) =>
    o['statut'] != 'annulee' && o['statut'] != 'absent';
