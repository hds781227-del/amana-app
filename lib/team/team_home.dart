import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_state.dart';
import '../catalog.dart';
import '../finance.dart';
import '../l10n.dart';
import '../models.dart';
import '../orders.dart';
import '../staff/common.dart';
import '../theme.dart';
import '../ui.dart';

/// Espace equipe : un compte partage par equipe (A, B, C, D).
/// L'equipe ne voit que ses propres missions (controle aussi dans les
/// regles Firestore).
class TeamHomeScreen extends StatefulWidget {
  const TeamHomeScreen({super.key});

  @override
  State<TeamHomeScreen> createState() => _TeamHomeScreenState();
}

class _TeamHomeScreenState extends State<TeamHomeScreen> {
  static const _agentKey = 'agentNom';
  String? _agent;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance()
        .then((p) => setState(() => _agent = p.getString(_agentKey)));
  }

  Future<String?> _chooseAgent(String team) async {
    final members = await teamMembers(team).first;
    if (!mounted) return null;
    final r = await pickNames(context,
        members: members,
        title: pick(context, 'Qui utilise le téléphone ?', 'من يستخدم الهاتف؟'),
        initial: [if (_agent != null) _agent!]);
    if (r == null || r.isEmpty) return null;
    final p = await SharedPreferences.getInstance();
    await p.setString(_agentKey, r.first);
    setState(() => _agent = r.first);
    return r.first;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final team = state.team ?? '?';
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${pick(context, 'Équipe', 'الفريق')} $team'),
          actions: [
            IconButton(
              tooltip: pick(context, 'Dépense', 'مصروف'),
              icon: const Icon(Icons.receipt_long),
              onPressed: () async {
                final agent = _agent ?? await _chooseAgent(team);
                if (agent == null || !context.mounted) return;
                final e = await askExpense(context);
                if (e == null) return;
                await OrderService.addExpense(
                    date: e.date,
                    kind: e.kind,
                    amount: e.amount,
                    orderId: e.orderId,
                    team: team,
                    agent: agent,
                    note: e.note);
                if (context.mounted) {
                  snack(context,
                      pick(context, 'Dépense enregistrée', 'تم تسجيل المصروف'));
                }
              },
            ),
            IconButton(
              tooltip: tr(context, 'signOut'),
              icon: const Icon(Icons.logout),
              onPressed: () => state.signOut(),
            ),
          ],
          bottom: TabBar(tabs: [
            Tab(text: pick(context, 'Missions', 'المهام')),
            Tab(text: pick(context, 'Terminées', 'المنتهية')),
          ]),
        ),
        body: Column(children: [
          Material(
            color: AppColors.background,
            child: ListTile(
              leading: const Icon(Icons.person, color: AppColors.navy),
              title: Text(_agent ??
                  pick(context, 'Choisir votre nom', 'اختر اسمك')),
              subtitle: Text(pick(context, 'Agent sur ce téléphone',
                  'العامل على هذا الهاتف')),
              trailing: const Icon(Icons.edit),
              onTap: () => _chooseAgent(team),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Doc>>(
              stream: OrderService.forTeam(team),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(child: Text('${snap.error}'));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final all = snap.data!;
                final active = [
                  for (final d in all)
                    if (activeStatuses.contains(d['statut'])) d
                ];
                final done = [
                  for (final d in all.reversed)
                    if (!activeStatuses.contains(d['statut'])) d
                ];
                return TabBarView(children: [
                  _list(context, active, team),
                  _list(context, done, team),
                ]);
              },
            ),
          ),
        ]),
      ),
    );
  }

  Widget _list(BuildContext context, List<Doc> docs, String team) {
    if (docs.isEmpty) {
      return Center(child: Text(pick(context, 'Aucune mission.', 'لا توجد مهام.')));
    }
    return ListView(padding: const EdgeInsets.all(12), children: [
      for (final d in docs)
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            title: Text('${d['service']}',
                style: const TextStyle(
                    fontWeight: FontWeight.w700, color: AppColors.navy)),
            subtitle: Text('${d['numero']}\n'
                '${formatDateTime(context, d['dateIntervention'])} · ${d['quartier'] ?? ''}'),
            isThreeLine: true,
            trailing: StatusChip(d['statut']),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => MissionScreen(
                    doc: d,
                    team: team,
                    agent: () => _agent,
                    chooseAgent: () => _chooseAgent(team)))),
          ),
        ),
    ]);
  }
}

class MissionScreen extends StatefulWidget {
  final Doc doc;
  final String team;
  final String? Function() agent;
  final Future<String?> Function() chooseAgent;
  const MissionScreen(
      {super.key,
      required this.doc,
      required this.team,
      required this.agent,
      required this.chooseAgent});

  @override
  State<MissionScreen> createState() => _MissionScreenState();
}

class _MissionScreenState extends State<MissionScreen> {
  final _obs = TextEditingController();
  bool _busy = false;
  bool _obsLoaded = false;

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  Future<String?> _agent() async => widget.agent() ?? await widget.chooseAgent();

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) snack(context, '$e', error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _accept() => _run(() async {
        final agent = await _agent();
        if (agent == null) return;
        final ok = await OrderService.accept(
            widget.doc.reference, widget.team, agent);
        if (!mounted) return;
        snack(
            context,
            ok
                ? pick(context, 'Mission acceptée', 'تم قبول المهمة')
                : pick(context, 'Mission déjà prise ou indisponible.',
                    'المهمة مأخوذة أو غير متاحة.'),
            error: !ok);
      });

  Future<void> _next(Map<String, dynamic> o, String status) => _run(() async {
        final agent = await _agent();
        if (agent == null || !mounted) return;
        List<String>? agents;
        if (status == 'terminee') {
          final members = await teamMembers(widget.team).first;
          if (!mounted) return;
          agents = await pickNames(context,
              members: members,
              multiple: true,
              initial: [
                ...((o['agentsIntervenants'] as List?) ?? const [])
                    .map((e) => '$e'),
                if (o['agentNom'] != null) '${o['agentNom']}',
              ],
              title: o['categorie'] == 'nadif'
                  ? pick(context, 'Agents ayant fait la prestation',
                      'العمال الذين قاموا بالخدمة')
                  : pick(context, 'Agents présents', 'العمال الحاضرون'));
          if (agents == null) return;
        }
        await OrderService.teamStatus(widget.doc.reference,
            status: status,
            by: agent,
            agents: agents,
            observations: _obs.text.trim());
      });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: widget.doc.reference.snapshots(),
      builder: (_, snap) {
        final o = snap.data?.data() ?? widget.doc.data();
        if (!_obsLoaded) {
          _obs.text = '${o['observations'] ?? ''}';
          _obsLoaded = true;
        }
        final st = '${o['statut']}';
        final mine = o['equipe'] == widget.team;
        final i = teamStatusFlow.indexOf(st);
        final next = st == 'acceptee'
            ? teamStatusFlow.first
            : (i >= 0 && i < teamStatusFlow.length - 1)
                ? teamStatusFlow[i + 1]
                : null;
        final due = billable(o);
        final paid = (o['montantPaye'] as num?)?.toInt() ?? 0;
        final working = st != 'affectee' && activeStatuses.contains(st);
        return Scaffold(
          appBar: AppBar(title: Text('${o['numero']}')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              Expanded(
                  child: Text('${o['service']}',
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy))),
              StatusChip(st),
            ]),
            const SizedBox(height: 6),
            infoRow(tr(context, 'date'),
                formatDateTime(context, o['dateIntervention'])),
            if (o['agentNom'] != null)
              infoRow(pick(context, 'Acceptée par', 'قبلها'), '${o['agentNom']}'),
            ClientCard(o),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: o['surDevis'] == true
                    ? infoRow(
                        pick(context, 'Devis', 'عرض السعر'),
                        o['montantDevis'] == null
                            ? pick(context, 'À fixer par la direction',
                                'تحدده الإدارة')
                            : formatPrice(due))
                    : PricingTable.fromOrder(o),
              ),
            ),
            detailsCard(context, o),
            if (o['categorie'] == categoryCodes[Category.gps] &&
                (o['details'] as Map?)?['forfaitDataMensuelClient'] != null)
              Card(
                color: AppColors.background,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(pick(
                      context,
                      'Forfait data payé par le client : ${formatPrice(gpsMonthlyDataPlan)} / mois (hors prix d\'installation).',
                      'باقة البيانات يدفعها العميل: ${formatPrice(gpsMonthlyDataPlan)} شهريًا (خارج سعر التركيب).')),
                ),
              ),
            const SizedBox(height: 12),
            if (mine && st == 'affectee')
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.orange,
                    minimumSize: const Size.fromHeight(50)),
                onPressed: _busy ? null : _accept,
                icon: const Icon(Icons.check_circle),
                label: Text(pick(context, 'Accepter la mission', 'قبول المهمة')),
              ),
            if (mine && next != null)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor: next == 'terminee'
                        ? const Color(0xFF2E7D4F)
                        : AppColors.navy,
                    minimumSize: const Size.fromHeight(50)),
                onPressed: _busy ? null : () => _next(o, next),
                icon: const Icon(Icons.arrow_forward),
                label: Text(statusText(context, next)),
              ),
            if (mine && working) ...[
              sectionTitle(pick(context, 'Observations', 'ملاحظات')),
              TextField(
                controller: _obs,
                maxLines: 3,
                decoration: InputDecoration(
                    hintText: pick(context, 'Remarques sur la prestation',
                        'ملاحظات حول الخدمة')),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                            final a = await _agent();
                            if (a == null) return;
                            await OrderService.saveObservations(
                                widget.doc.reference, _obs.text.trim(), a);
                          }),
                  child: Text(pick(context, 'Enregistrer', 'حفظ')),
                ),
              ),
            ],
            PhotosSection(
                ref: widget.doc.reference,
                by: widget.agent(),
                canAdd: mine && st != 'affectee' && st != 'annulee'),
            sectionTitle(tr(context, 'payment')),
            infoRow(
                pick(context, 'Statut', 'الحالة'),
                L(
                    context,
                    paymentStatusLabels[o['statutPaiement']] ??
                        paymentStatusLabels['non_paye']!)),
            infoRow(pick(context, 'Payé (validé)', 'مدفوع (مؤكد)'),
                formatPrice(paid)),
            infoRow(pick(context, 'Reste', 'المتبقي'),
                formatPrice((due - paid).clamp(0, 1 << 31))),
            if (mine && st != 'affectee' && st != 'annulee')
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                          final a = await _agent();
                          if (a == null || !mounted) return;
                          final r = await askPayment(context, due - paid);
                          if (r == null) return;
                          await OrderService.declarePayment(
                              order: o,
                              orderId: widget.doc.id,
                              amount: r.$1,
                              mode: r.$2,
                              by: a,
                              team: widget.team);
                          if (mounted) {
                            snack(
                                context,
                                pick(context,
                                    'Paiement déclaré. La direction doit le valider.',
                                    'تم التصريح بالدفع. يجب أن تؤكده الإدارة.'));
                          }
                        }),
                icon: const Icon(Icons.payments),
                label: Text(pick(context, 'Déclarer un paiement reçu',
                    'التصريح بدفعة مستلمة')),
              ),
            if (mine && working)
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                          final a = await _agent();
                          if (a == null || !mounted) return;
                          final e =
                              await askExpense(context, orderId: widget.doc.id);
                          if (e == null) return;
                          await OrderService.addExpense(
                              date: e.date,
                              kind: e.kind,
                              amount: e.amount,
                              orderId: e.orderId,
                              team: widget.team,
                              agent: a,
                              note: e.note);
                        }),
                icon: const Icon(Icons.receipt_long),
                label: Text(pick(context, 'Ajouter une dépense', 'إضافة مصروف')),
              ),
            JournalSection(widget.doc.reference),
          ]),
        );
      },
    );
  }
}
