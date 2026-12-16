// Calculs de gestion : commissions, pauses, tableau de bord, planning.
// Fonctions pures, testees dans test/finance_test.dart.

import 'catalog.dart';
import 'models.dart';

/// Montant facturable d'une commande : total, ou montant du devis.
int billable(Map<String, dynamic> o) {
  if (o['surDevis'] == true) return (o['montantDevis'] as num?)?.toInt() ?? 0;
  return (o['total'] as num?)?.toInt() ?? 0;
}

DateTime? asDate(Object? v) {
  if (v is DateTime) return v;
  try {
    // Timestamp Firestore : toDate() sans importer cloud_firestore ici.
    return (v as dynamic)?.toDate() as DateTime?;
  } catch (_) {
    return null;
  }
}

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Normalise un nom d'agent pour eviter les doublons (casse, espaces).
String agentKey(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

class AgentPay {
  final String name;
  final String team;
  int prestations = 0;
  int commission = 0;
  final Set<String> days = {};
  AgentPay(this.name, this.team);
  int get breaks => days.length * dailyBreakAllowance;
  int get total => commission + breaks;
}

/// Commissions AMANA NADIF uniquement : 6 % du montant de chaque prestation
/// terminee pour chaque agent intervenant, plus 500 FCFA de pause une seule
/// fois par agent et par jour. Les autres categories sont ignorees.
Map<String, AgentPay> nadifPay(Iterable<Map<String, dynamic>> orders) {
  final out = <String, AgentPay>{};
  for (final o in orders) {
    if (o['categorie'] != 'nadif' || o['statut'] != 'terminee') continue;
    final day = asDate(o['termineeLe']) ?? asDate(o['dateIntervention']);
    if (day == null) continue;
    final amount = billable(o);
    final seen = <String>{};
    for (final raw in (o['agentsIntervenants'] as List? ?? const [])) {
      final name = raw.toString();
      final key = agentKey(name);
      if (key.isEmpty || !seen.add(key)) continue; // pas deux fois le meme
      final a = out.putIfAbsent(
        key,
        () => AgentPay(name.trim(), (o['equipe'] ?? '').toString()),
      );
      a.prestations++;
      a.commission += nadifCommission(amount);
      a.days.add(dayKey(day));
    }
  }
  return out;
}

class Summary {
  final Map<String, int> byStatus = {};
  int billed = 0; // montant facture (hors annulees)
  int collected = 0; // montant encaisse et valide
  int pendingPayments = 0; // paiements declares a valider
  int pendingPaymentsCount = 0;
  int discounts = 0;
  int commissions = 0;
  int breaks = 0;
  int expenses = 0;
  final Map<String, Map<String, int>> byTeam = {};
  int get balance => billed - collected;

  /// Montant restant apres les charges directes suivies (pas un benefice).
  int get remaining => billed - commissions - breaks - expenses;
  int count(String s) => byStatus[s] ?? 0;
}

Summary summarize({
  required Iterable<Map<String, dynamic>> orders,
  required Iterable<Map<String, dynamic>> payments,
  required Iterable<Map<String, dynamic>> expenses,
}) {
  final s = Summary();
  final list = orders.toList();
  for (final o in list) {
    final st = (o['statut'] ?? 'nouvelle').toString();
    s.byStatus[st] = (s.byStatus[st] ?? 0) + 1;
    final team = (o['equipe'] ?? '').toString();
    if (team.isNotEmpty) {
      final t = s.byTeam.putIfAbsent(
        team,
        () => {'missions': 0, 'terminee': 0, 'annulee': 0},
      );
      t['missions'] = t['missions']! + 1;
      if (st == 'terminee' || st == 'annulee') t[st] = t[st]! + 1;
    }
    if (st == 'annulee') continue;
    s.billed += billable(o);
    s.collected += (o['montantPaye'] as num?)?.toInt() ?? 0;
    s.discounts += (o['reduction'] as num?)?.toInt() ?? 0;
  }
  for (final p in payments) {
    if (p['statut'] == 'declare') {
      s.pendingPaymentsCount++;
      s.pendingPayments += (p['montant'] as num?)?.toInt() ?? 0;
    }
  }
  for (final a in nadifPay(list).values) {
    s.commissions += a.commission;
    s.breaks += a.breaks;
  }
  for (final e in expenses) {
    if (!expenseCounts(e)) continue;
    s.expenses += (e['montant'] as num?)?.toInt() ?? 0;
  }
  return s;
}

/// Duree reservee autour d'une intervention pour detecter les doubles
/// reservations d'une meme equipe.
const bookingWindow = Duration(hours: 2);

/// Commandes de la meme equipe deja prevues a moins de 2 h de [when].
List<Map<String, dynamic>> bookingConflicts({
  required Iterable<Map<String, dynamic>> orders,
  required String team,
  required DateTime when,
  String? exceptId,
}) {
  return [
    for (final o in orders)
      if (o['equipe'] == team &&
          o['id'] != exceptId &&
          activeStatuses.contains(o['statut']) &&
          _hasHour(asDate(o['dateIntervention'])) &&
          _hasHour(when) &&
          asDate(o['dateIntervention'])!.difference(when).abs() < bookingWindow)
        o,
  ];
}

/// Jour seul (00:00) : pas d'heure fixee, pas de conflit d'horaire.
bool _hasHour(DateTime? d) => d != null && (d.hour != 0 || d.minute != 0);

/// Bornes de periode pour les filtres du tableau de bord.
(DateTime, DateTime) periodBounds(
  String period,
  DateTime now, [
  DateTime? from,
  DateTime? to,
]) {
  final today = DateTime(now.year, now.month, now.day);
  switch (period) {
    case 'jour':
      return (today, today.add(const Duration(days: 1)));
    case 'semaine':
      final start = today.subtract(Duration(days: today.weekday - 1));
      return (start, start.add(const Duration(days: 7)));
    case 'mois':
      return (DateTime(now.year, now.month), DateTime(now.year, now.month + 1));
    case 'mois_passe':
      return (DateTime(now.year, now.month - 1), DateTime(now.year, now.month));
    case 'annee':
      return (DateTime(now.year), DateTime(now.year + 1));
    case 'annee_passee':
      return (DateTime(now.year - 1), DateTime(now.year));
    case 'semaine_a_venir':
      return (today, today.add(const Duration(days: 7)));
    default:
      final f = from ?? today;
      final t = to ?? today;
      return (
        DateTime(f.year, f.month, f.day),
        DateTime(t.year, t.month, t.day).add(const Duration(days: 1)),
      );
  }
}

/// Depense comptee dans les totaux : validee par la direction (les
/// anciennes, sans statut, comptent aussi).
bool expenseCounts(Map<String, dynamic> e) =>
    !const ['a_valider', 'rejete'].contains(e['statut']);
