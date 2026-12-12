import 'package:material_ui/material_ui.dart';

import '../finance.dart';
import '../models.dart';
import '../orders.dart';
import '../staff/common.dart';
import '../theme.dart';
import '../ui.dart';
import 'admin_data.dart';

class OrdersAdminView extends StatefulWidget {
  final AdminData data;
  const OrdersAdminView({super.key, required this.data});

  @override
  State<OrdersAdminView> createState() => _OrdersAdminViewState();
}

class _OrdersAdminViewState extends State<OrdersAdminView> {
  String _q = '';
  String? _status;
  bool _quotesOnly = false;

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final list = [
      for (final d in widget.data.orders)
        if ((_status == null || d['statut'] == _status) &&
            (!_quotesOnly || d['surDevis'] == true) &&
            (q.isEmpty ||
                [d['numero'], d['nom'], d['telephone'], d['quartier'], d['service']]
                    .any((v) => '${v ?? ''}'.toLowerCase().contains(q))))
          d
    ];
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: TextField(
          decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'N°, client, téléphone, quartier, service'),
          onChanged: (v) => setState(() => _q = v),
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(children: [
          FilterChip(
              label: const Text('Devis'),
              selected: _quotesOnly,
              onSelected: (v) => setState(() => _quotesOnly = v)),
          const SizedBox(width: 6),
          ChoiceChip(
              label: const Text('Tous'),
              selected: _status == null,
              onSelected: (_) => setState(() => _status = null)),
          for (final s in orderStatuses)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 6),
              child: ChoiceChip(
                  label: Text(statusText(context, s)),
                  selected: _status == s,
                  onSelected: (_) => setState(() => _status = s)),
            ),
        ]),
      ),
      Expanded(
        child: list.isEmpty
            ? const Center(child: Text('Aucune commande.'))
            : ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: list.length,
                itemBuilder: (context, i) => OrderTile(
                    doc: list[i], data: widget.data, showTeam: true),
              ),
      ),
    ]);
  }
}

class OrderTile extends StatelessWidget {
  final Doc doc;
  final AdminData data;
  final bool showTeam;
  const OrderTile(
      {super.key, required this.doc, required this.data, this.showTeam = false});

  @override
  Widget build(BuildContext context) {
    final d = doc;
    final amount = d['surDevis'] == true
        ? (d['montantDevis'] == null ? 'Sur devis' : money(billable(d.data())))
        : money(billable(d.data()));
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text('${d['numero']} · ${d['nom'] ?? ''}',
            style: const TextStyle(
                fontWeight: FontWeight.w700, color: AppColors.navy)),
        subtitle: Text('${categoryName(d['categorie'])} · ${d['service']}\n'
            '${formatDateTime(context, d['dateIntervention'])} · ${d['quartier'] ?? ''}'
            '${showTeam && d['equipe'] != null ? ' · Équipe ${d['equipe']}' : ''}'
            ' · $amount'),
        isThreeLine: true,
        trailing: StatusChip(d['statut']),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => OrderAdminScreen(doc: d, data: data))),
      ),
    );
  }
}

class OrderAdminScreen extends StatefulWidget {
  final Doc doc;
  final AdminData data;
  const OrderAdminScreen({super.key, required this.doc, required this.data});

  @override
  State<OrderAdminScreen> createState() => _OrderAdminScreenState();
}

class _OrderAdminScreenState extends State<OrderAdminScreen> {
  bool _busy = false;

  Future<void> _do(Map<String, dynamic> changes, String action) async {
    setState(() => _busy = true);
    try {
      await OrderService.adminUpdate(widget.doc.reference, changes, action);
    } catch (e) {
      if (mounted) snack(context, '$e', error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<bool> _confirmConflicts(String team, DateTime? when) async {
    if (when == null) return true;
    final c = bookingConflicts(
        orders: widget.data.orderMaps,
        team: team,
        when: when,
        exceptId: widget.doc.id);
    if (c.isEmpty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Équipe déjà occupée'),
        content: Text(
            "L'équipe $team a déjà ${c.length} intervention(s) à moins de 2 h :\n"
            '${c.map((o) => '• ${o['numero']} – ${formatDateTime(context, o['dateIntervention'])}').join('\n')}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Affecter quand même')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _assign(Map<String, dynamic> o) async {
    final team = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Affecter à une équipe'),
        children: [
          for (final t in teams)
            SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, t),
                child: Text('Équipe $t')),
        ],
      ),
    );
    if (team == null) return;
    if (!await _confirmConflicts(team, asDate(o['dateIntervention']))) return;
    final reassign = o['equipe'] != null;
    await _do({
      'equipe': team,
      'statut': 'affectee',
      'agentNom': null,
      'affecteeLe': DateTime.now(),
    }, reassign ? 'Réaffectée à l\'équipe $team' : 'Affectée à l\'équipe $team');
  }

  Future<void> _changeDate(Map<String, dynamic> o) async {
    final cur = asDate(o['dateIntervention']) ?? DateTime.now();
    final d = await showDatePicker(
        context: context,
        initialDate: cur,
        firstDate: DateTime(2025),
        lastDate: DateTime.now().add(const Duration(days: 365)));
    if (d == null || !mounted) return;
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(cur));
    if (t == null) return;
    final when = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    if (o['equipe'] != null &&
        !await _confirmConflicts('${o['equipe']}', when)) {
      return;
    }
    await _do({'dateIntervention': when}, 'Date modifiée');
  }

  Future<void> _setStatus() async {
    final s = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Changer le statut'),
        children: [
          for (final st in orderStatuses)
            SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, st),
                child: Text(statusText(context, st))),
        ],
      ),
    );
    if (s == null) return;
    await _do({
      'statut': s,
      if (s == 'terminee') 'termineeLe': DateTime.now(),
    }, 'Statut changé par la direction : $s');
  }

  Future<void> _setQuote(Map<String, dynamic> o) async {
    final c = TextEditingController(
        text: o['montantDevis'] == null ? '' : '${o['montantDevis']}');
    final v = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Montant du devis'),
        content: TextField(
            controller: c,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(suffixText: 'FCFA')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, parseAmount(c.text)),
              child: const Text('Enregistrer')),
        ],
      ),
    );
    if (v == null) return;
    final paid = (o['montantPaye'] as num?)?.toInt() ?? 0;
    await _do({
      'montantDevis': v,
      'statutPaiement': paymentStatusFor(v, paid),
    }, 'Devis fixé : $v FCFA');
  }

  Future<void> _setAgents(Map<String, dynamic> o) async {
    final members = await teamMembers('${o['equipe'] ?? 'A'}').first;
    if (!mounted) return;
    final r = await pickNames(context,
        members: members,
        multiple: true,
        initial: [
          for (final a in (o['agentsIntervenants'] as List? ?? const [])) '$a'
        ],
        title: 'Agents intervenants');
    if (r == null) return;
    await _do({'agentsIntervenants': r}, 'Agents intervenants : ${r.join(', ')}');
  }

  Future<void> _recordPayment(Map<String, dynamic> o) async {
    final due = billable(o) - ((o['montantPaye'] as num?)?.toInt() ?? 0);
    final r = await askPayment(context, due);
    if (r == null) return;
    setState(() => _busy = true);
    try {
      final ref = await OrderService.declarePayment(
          order: o,
          orderId: widget.doc.id,
          amount: r.$1,
          mode: r.$2,
          by: 'Direction',
          team: '${o['equipe'] ?? ''}');
      await OrderService.validatePayment(ref, true);
    } catch (e) {
      if (mounted) snack(context, '$e', error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: widget.doc.reference.snapshots(),
      builder: (context, snap) {
        final o = snap.data?.data() ?? widget.doc.data();
        final due = billable(o);
        final paid = (o['montantPaye'] as num?)?.toInt() ?? 0;
        final pending = widget.data.payments
            .where((p) =>
                p['commandeId'] == widget.doc.id && p['statut'] == 'declare')
            .toList();
        final agents = (o['agentsIntervenants'] as List? ?? const []).join(', ');
        Widget action(IconData i, String t, VoidCallback f) => OutlinedButton.icon(
            onPressed: _busy ? null : f, icon: Icon(i), label: Text(t));
        return Scaffold(
          appBar: AppBar(title: Text('${o['numero']}')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              Expanded(
                  child: Text('${categoryName(o['categorie'])}\n${o['service']}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, color: AppColors.navy))),
              StatusChip(o['statut']),
            ]),
            const SizedBox(height: 6),
            infoRow('Créée le', formatDateTime(context, o['creeLe'])),
            infoRow(
                'Origine',
                o['source'] == 'telephone'
                    ? 'Appel téléphonique (saisie direction)'
                    : 'Appli client'),
            if (o['quartierDetecte'] != null &&
                o['quartierDetecte'] != o['quartier'])
              Card(
                color: const Color(0xFFFFF3E0),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(
                      '⚠ Quartier déclaré : ${o['quartier']} · téléphone détecté à : ${o['quartierDetecte']}. '
                      '${o['lieu'] == 'autre' ? 'Le client indique que la prestation a lieu à une autre adresse.' : 'Le client a confirmé être sur place.'}'),
                ),
              ),
            infoRow('Intervention', formatDateTime(context, o['dateIntervention'])),
            infoRow('Équipe', '${o['equipe'] ?? '—'}'),
            infoRow('Acceptée par', '${o['agentNom'] ?? '—'}'),
            if (o['categorie'] == 'nadif')
              infoRow('Agents (commission)', agents.isEmpty ? '—' : agents),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              action(Icons.group_add,
                  o['equipe'] == null ? 'Affecter' : 'Réaffecter',
                  () => _assign(o)),
              action(Icons.event, 'Changer la date', () => _changeDate(o)),
              action(Icons.flag, 'Statut', _setStatus),
              if (o['surDevis'] == true)
                action(Icons.request_quote, 'Montant du devis',
                    () => _setQuote(o)),
              if (o['categorie'] == 'nadif')
                action(Icons.badge, 'Agents intervenants', () => _setAgents(o)),
            ]),
            ClientCard(o),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: o['surDevis'] == true
                    ? infoRow('Devis',
                        o['montantDevis'] == null ? 'À fixer' : money(due))
                    : PricingTable.fromOrder(o),
              ),
            ),
            detailsCard(context, o),
            sectionTitle('Paiement'),
            infoRow('Mode choisi',
                L(context, paymentModes[o['paiementMode']] ?? paymentModes['autre']!)),
            infoRow(
                'Statut',
                L(context,
                    paymentStatusLabels[o['statutPaiement']] ??
                        paymentStatusLabels['non_paye']!)),
            infoRow('Payé (validé)', money(paid)),
            infoRow('Reste', money((due - paid).clamp(0, 1 << 31))),
            for (final p in pending)
              Card(
                color: AppColors.background,
                child: ListTile(
                  title: Text('Déclaré : ${money((p['montant'] as num).toInt())} '
                      '(${L(context, paymentModes[p['mode']] ?? paymentModes['autre']!)})'),
                  subtitle: Text('Par ${p['declarePar']} · équipe ${p['equipe']}'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                        icon: const Icon(Icons.close, color: Colors.red),
                        onPressed: () =>
                            OrderService.validatePayment(p.reference, false)),
                    IconButton(
                        icon: const Icon(Icons.check, color: Color(0xFF2E7D4F)),
                        onPressed: () =>
                            OrderService.validatePayment(p.reference, true)),
                  ]),
                ),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: action(Icons.payments, 'Enregistrer un paiement',
                  () => _recordPayment(o)),
            ),
            if ('${o['observations'] ?? ''}'.isNotEmpty) ...[
              sectionTitle('Observations'),
              Text('${o['observations']}'),
            ],
            PhotosSection(ref: widget.doc.reference),
            JournalSection(widget.doc.reference),
          ]),
        );
      },
    );
  }
}

/// Planning par jour et par equipe.
class PlanningView extends StatefulWidget {
  final AdminData data;
  const PlanningView({super.key, required this.data});

  @override
  State<PlanningView> createState() => _PlanningViewState();
}

class _PlanningViewState extends State<PlanningView> {
  DateTime _day = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final key = dayKey(_day);
    final ofDay = [
      for (final d in widget.data.orders)
        if (asDate(d['dateIntervention']) != null &&
            dayKey(asDate(d['dateIntervention'])!) == key &&
            d['statut'] != 'annulee')
          d
    ]..sort((a, b) => asDate(a['dateIntervention'])!
        .compareTo(asDate(b['dateIntervention'])!));
    final ml = MaterialLocalizations.of(context);
    return ListView(padding: const EdgeInsets.all(12), children: [
      Row(children: [
        IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () =>
                setState(() => _day = _day.subtract(const Duration(days: 1)))),
        Expanded(
          child: TextButton(
            onPressed: () async {
              final d = await showDatePicker(
                  context: context,
                  initialDate: _day,
                  firstDate: DateTime(2025),
                  lastDate: DateTime.now().add(const Duration(days: 365)));
              if (d != null) setState(() => _day = d);
            },
            child: Text(ml.formatFullDate(_day),
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
        IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () =>
                setState(() => _day = _day.add(const Duration(days: 1)))),
      ]),
      for (final t in [...teams, null]) ...[
        sectionTitle(t == null ? 'Non affectées' : 'Équipe $t'),
        ...[
          for (final d in ofDay)
            if (d['equipe'] == t) OrderTile(doc: d, data: widget.data)
        ].let((l) => l.isEmpty
            ? [
                const Text('—', style: TextStyle(color: AppColors.muted))
              ]
            : l),
      ],
    ]);
  }
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
