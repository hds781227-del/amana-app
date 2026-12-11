import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../finance.dart';
import '../models.dart';
import '../orders.dart';
import '../staff/common.dart';
import '../theme.dart';
import '../ui.dart';
import 'admin_data.dart';
import 'admin_orders.dart';

/// Paiements declares par les agents, a valider ou refuser.
class PaymentsView extends StatefulWidget {
  final AdminData data;
  const PaymentsView({super.key, required this.data});

  @override
  State<PaymentsView> createState() => _PaymentsViewState();
}

class _PaymentsViewState extends State<PaymentsView> {
  bool _pendingOnly = true;

  @override
  Widget build(BuildContext context) {
    final list = [
      for (final p in widget.data.payments)
        if (!_pendingOnly || p['statut'] == 'declare') p
    ];
    const labels = {'declare': 'À valider', 'valide': 'Validé', 'rejete': 'Refusé'};
    return Column(children: [
      SwitchListTile(
          title: const Text('Seulement à valider'),
          value: _pendingOnly,
          onChanged: (v) => setState(() => _pendingOnly = v)),
      Expanded(
        child: list.isEmpty
            ? const Center(child: Text('Aucun paiement.'))
            : ListView(padding: const EdgeInsets.all(12), children: [
                for (final p in list)
                  Card(
                    child: ListTile(
                      title: Text(
                          '${p['numero']} · ${money((p['montant'] as num).toInt())}'),
                      subtitle: Text(
                          '${p['clientNom'] ?? ''} · ${L(context, paymentModes[p['mode']] ?? paymentModes['autre']!)}\n'
                          'Déclaré par ${p['declarePar']} (équipe ${p['equipe']}) · ${formatDateTime(context, p['creeLe'])}\n'
                          '${labels[p['statut']] ?? p['statut']}'),
                      isThreeLine: true,
                      onTap: () {
                        final o = widget.data.orders
                            .where((d) => d.id == p['commandeId'])
                            .firstOrNull;
                        if (o != null) {
                          Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) =>
                                  OrderAdminScreen(doc: o, data: widget.data)));
                        }
                      },
                      trailing: p['statut'] != 'declare'
                          ? null
                          : Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(
                                  tooltip: 'Refuser',
                                  icon: const Icon(Icons.close, color: Colors.red),
                                  onPressed: () => OrderService.validatePayment(
                                      p.reference, false)),
                              IconButton(
                                  tooltip: 'Valider',
                                  icon: const Icon(Icons.check,
                                      color: Color(0xFF2E7D4F)),
                                  onPressed: () => OrderService.validatePayment(
                                      p.reference, true)),
                            ]),
                    ),
                  ),
              ]),
      ),
    ]);
  }
}

/// Depenses directes : liste filtree, total par nature, ajout.
class ExpensesView extends StatefulWidget {
  final AdminData data;
  const ExpensesView({super.key, required this.data});

  @override
  State<ExpensesView> createState() => _ExpensesViewState();
}

class _ExpensesViewState extends State<ExpensesView> {
  final f = Filters();

  @override
  Widget build(BuildContext context) {
    final list = [
      for (final e in widget.data.expenses)
        if (f.inPeriod(asDate(e['date'])) &&
            (f.team == null || e['equipe'] == f.team))
          e
    ];
    final byKind = <String, int>{};
    var total = 0;
    for (final e in list) {
      final v = (e['montant'] as num?)?.toInt() ?? 0;
      total += v;
      byKind['${e['nature']}'] = (byKind['${e['nature']}'] ?? 0) + v;
    }
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final e = await askExpense(context);
          if (e == null) return;
          await OrderService.addExpense(
              date: e.date,
              kind: e.kind,
              amount: e.amount,
              orderId: e.orderId,
              team: f.team ?? '',
              agent: 'Direction',
              note: e.note);
        },
        icon: const Icon(Icons.add),
        label: const Text('Dépense'),
      ),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        FilterBar(f: f, showCategory: false, onChanged: () => setState(() {})),
        StatTile('Total dépenses', money(total)),
        for (final e in byKind.entries)
          ListTile(
              dense: true,
              title: Text(L(context, expenseKinds[e.key] ?? expenseKinds['autre']!)),
              trailing: Text(money(e.value))),
        const Divider(),
        for (final e in list)
          Card(
            child: ListTile(
              title: Text(
                  '${L(context, expenseKinds[e['nature']] ?? expenseKinds['autre']!)} · ${money((e['montant'] as num).toInt())}'),
              subtitle: Text('${formatDay(context, e['date'])} · '
                  '${e['agentNom'] ?? ''}${'${e['equipe'] ?? ''}'.isEmpty ? '' : ' (équipe ${e['equipe']})'}'
                  '${e['commandeId'] == null ? '' : ' · ${e['commandeId']}'}'
                  '${'${e['observation'] ?? ''}'.isEmpty ? '' : '\n${e['observation']}'}'),
            ),
          ),
        const SizedBox(height: 80),
      ]),
    );
  }
}

/// Commissions : 6 % par agent et par prestation AMANA NADIF terminee,
/// plus 500 FCFA de pause une fois par agent et par jour travaille.
class CommissionsView extends StatefulWidget {
  final AdminData data;
  const CommissionsView({super.key, required this.data});

  @override
  State<CommissionsView> createState() => _CommissionsViewState();
}

class _CommissionsViewState extends State<CommissionsView> {
  final f = Filters();

  @override
  Widget build(BuildContext context) {
    final orders = [
      for (final o in widget.data.orderMaps)
        if (o['categorie'] == 'nadif' &&
            f.inPeriod(asDate(o['termineeLe']) ?? asDate(o['dateIntervention'])) &&
            (f.team == null || o['equipe'] == f.team))
          o
    ];
    final pay = nadifPay(orders).values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final missing = orders
        .where((o) =>
            o['statut'] == 'terminee' &&
            ((o['agentsIntervenants'] as List?) ?? const []).isEmpty)
        .length;
    var total = 0;
    for (final a in pay) {
      total += a.total;
    }
    return ListView(padding: const EdgeInsets.all(12), children: [
      FilterBar(f: f, showCategory: false, onChanged: () => setState(() {})),
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text(
            'Uniquement AMANA NADIF : $nadifCommissionPercent % du montant de chaque prestation terminée '
            'pour chaque agent ayant participé, + $dailyBreakAllowance FCFA de pause une seule fois par agent et par jour. '
            'Jamais pour l\'auto, le GPS ou les autres services.',
            style: TextStyle(color: AppColors.muted)),
      ),
      if (missing > 0)
        Card(
          color: const Color(0xFFFFF3E0),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
                '$missing prestation(s) NADIF terminée(s) sans agent indiqué : '
                'ouvrez-les pour ajouter les agents intervenants.'),
          ),
        ),
      StatTile('Total à verser', money(total), color: AppColors.orange),
      for (final a in pay)
        Card(
          child: ListTile(
            title: Text('${a.name}${a.team.isEmpty ? '' : ' · équipe ${a.team}'}'),
            subtitle: Text(
                '${a.prestations} prestation(s) · commission ${money(a.commission)}\n'
                '${a.days.length} jour(s) × $dailyBreakAllowance = ${money(a.breaks)}'),
            isThreeLine: true,
            trailing: Text(money(a.total),
                style: const TextStyle(
                    fontWeight: FontWeight.w700, color: AppColors.navy)),
          ),
        ),
      if (pay.isEmpty)
        const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Aucune prestation NADIF terminée.'))),
    ]);
  }
}

