import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../admin/admin_data.dart';
import '../app_state.dart';
import '../catalog.dart';
import '../connection.dart';
import '../finance.dart';
import '../l10n.dart';
import '../models.dart';
import '../orders.dart';
import '../staff/common.dart';
import '../theme.dart';
import '../ui.dart';

/// Espace equipe : un compte partage par equipe (A, B, C, D).
/// Voit les commandes libres (toutes les equipes) et ses propres missions.
/// Controle aussi dans les regles Firestore.
class TeamHomeScreen extends StatefulWidget {
  const TeamHomeScreen({super.key});

  @override
  State<TeamHomeScreen> createState() => _TeamHomeScreenState();
}

class _TeamHomeScreenState extends State<TeamHomeScreen> {
  static const _agentKey = 'agentNom';
  String? _agent;
  int _reload = 0;
  final _period = Filters()..period = 'jour';
  final _history = Filters()..period = 'mois';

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
        initial: [?_agent]);
    if (r == null || r.isEmpty) return null;
    final p = await SharedPreferences.getInstance();
    await p.setString(_agentKey, r.first);
    setState(() => _agent = r.first);
    return r.first;
  }

  void _openMission(Doc d, String team) => Navigator.of(context).push(
      MaterialPageRoute(
          builder: (_) => MissionScreen(
              doc: d,
              team: team,
              agent: () => _agent,
              chooseAgent: () => _chooseAgent(team))));

  Future<void> _claim(Doc d, String team) async {
    final agent = _agent ?? await _chooseAgent(team);
    if (agent == null || !mounted) return;
    final ok = await OrderService.claim(d.reference, team, agent);
    if (!mounted) return;
    snack(
        context,
        ok
            ? pick(context, 'Commande prise par votre équipe. Bonne route !',
                'تم أخذ الطلب لفريقك. طريق موفق!')
            : pick(context, 'Trop tard : une autre équipe a déjà pris cette commande.',
                'متأخر: فريق آخر أخذ هذا الطلب.'),
        error: !ok);
    if (ok) _openMission(d, team);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final team = state.team ?? '?';
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${pick(context, 'Équipe', 'الفريق')} $team'),
          actions: [
            RefreshButton(onRefreshed: () => setState(() => _reload++)),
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
          bottom: TabBar(isScrollable: true, tabs: [
            Tab(text: pick(context, 'Tableau de bord', 'لوحة القيادة')),
            Tab(text: pick(context, 'Disponibles', 'المتاحة')),
            Tab(text: pick(context, 'Mes missions', 'مهامي')),
            Tab(text: pick(context, 'Historique', 'السجل')),
          ]),
        ),
        body: Column(children: [
          const OfflineBanner(),
          Material(
            color: AppColors.background,
            child: ListTile(
              dense: true,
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
              key: ValueKey('pool$_reload'),
              stream: OrderService.pool(),
              builder: (context, poolSnap) => StreamBuilder<List<Doc>>(
                key: ValueKey('mine$_reload'),
                stream: OrderService.forTeam(team),
                builder: (context, snap) {
                  final err = snap.error ?? poolSnap.error;
                  if (err != null) return Center(child: Text('$err'));
                  if (!snap.hasData || !poolSnap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final pool = poolSnap.data!;
                  final all = snap.data!;
                  final active = [
                    for (final d in all)
                      if (activeStatuses.contains(d['statut'])) d
                  ];
                  final past = [
                    for (final d in all.reversed)
                      if (!activeStatuses.contains(d['statut']) &&
                          _history.inPeriod(asDate(d['termineeLe']) ??
                              asDate(d['dateIntervention'])))
                        d
                  ];
                  return TabBarView(children: [
                    _dashboard(context, team, all, pool, active),
                    _list(context, pool, team, free: true),
                    _list(context, active, team),
                    _historyTab(context, past, team),
                  ]);
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _dashboard(BuildContext context, String team, List<Doc> mine,
      List<Doc> pool, List<Doc> active) {
    final now = DateTime.now();
    final today = dayKey(now);
    final weekEnd = DateTime(now.year, now.month, now.day + 7);
    bool isToday(Doc d) {
      final t = asDate(d['dateIntervention']);
      return t != null && dayKey(t) == today;
    }

    bool thisWeek(Doc d) {
      final t = asDate(d['dateIntervention']);
      return t != null &&
          !t.isBefore(DateTime(now.year, now.month, now.day)) &&
          t.isBefore(weekEnd);
    }

    final inPeriod = [
      for (final d in mine)
        if (d['statut'] != 'annulee' &&
            _period.inPeriod(
                asDate(d['termineeLe']) ?? asDate(d['dateIntervention'])))
          d
    ];
    var ca = 0, done = 0, collected = 0;
    for (final d in inPeriod) {
      if (d['statut'] == 'terminee') {
        ca += billable(d.data());
        done++;
      }
      collected += (d['montantPaye'] as num?)?.toInt() ?? 0;
    }
    return ListView(padding: const EdgeInsets.all(12), children: [
      Wrap(children: [
        StatTile(pick(context, 'Mes missions du jour', 'مهام اليوم'),
            '${active.where(isToday).length}'),
        StatTile(pick(context, 'Libres aujourd\'hui', 'متاحة اليوم'),
            '${pool.where(isToday).length}',
            color: AppColors.orange),
        StatTile(pick(context, 'Prévues sur 7 jours', 'مخططة خلال 7 أيام'),
            '${active.where(thisWeek).length}'),
        StatTile(pick(context, 'Libres sur 7 jours', 'متاحة خلال 7 أيام'),
            '${pool.where(thisWeek).length}',
            color: AppColors.orange),
      ]),
      sectionTitle(pick(context, 'Chiffre d\'affaires de l\'équipe', 'رقم أعمال الفريق')),
      FilterBar(
          f: _period,
          showTeam: false,
          showCategory: false,
          onChanged: () => setState(() {})),
      StreamBuilder<List<Doc>>(
        key: ValueKey('pay$_reload'),
        stream: OrderService.teamPayments(team),
        builder: (context, pSnap) => StreamBuilder<List<Doc>>(
          key: ValueKey('dep$_reload'),
          stream: OrderService.teamExpenses(team),
          builder: (context, eSnap) {
            var pending = 0, expenses = 0;
            for (final p in pSnap.data ?? const <Doc>[]) {
              if (p['statut'] == 'declare' &&
                  _period.inPeriod(asDate(p['creeLe']))) {
                pending += (p['montant'] as num?)?.toInt() ?? 0;
              }
            }
            for (final e in eSnap.data ?? const <Doc>[]) {
              if (_period.inPeriod(asDate(e['date']))) {
                expenses += (e['montant'] as num?)?.toInt() ?? 0;
              }
            }
            return Wrap(children: [
              StatTile(pick(context, 'Missions terminées', 'مهام منتهية'), '$done'),
              StatTile(pick(context, 'Chiffre d\'affaires', 'رقم الأعمال'), money(ca)),
              StatTile(pick(context, 'Encaissé (validé)', 'محصّل (مؤكد)'),
                  money(collected),
                  color: const Color(0xFF2E7D4F)),
              StatTile(pick(context, 'Déclaré, à valider', 'مصرح به للتأكيد'),
                  money(pending),
                  color: AppColors.orange),
              StatTile(pick(context, 'Dépenses', 'المصاريف'), money(expenses)),
            ]);
          },
        ),
      ),
    ]);
  }

  Widget _historyTab(BuildContext context, List<Doc> past, String team) {
    var ca = 0;
    for (final d in past) {
      if (d['statut'] == 'terminee') ca += billable(d.data());
    }
    return ListView(padding: const EdgeInsets.all(12), children: [
      FilterBar(
          f: _history,
          showTeam: false,
          showCategory: false,
          onChanged: () => setState(() {})),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
            pick(context, '${past.length} commande(s) · ${money(ca)}',
                '${past.length} طلب · ${money(ca)}'),
            style: const TextStyle(
                fontWeight: FontWeight.w700, color: AppColors.navy)),
      ),
      for (final d in past) _tile(context, d, team),
      if (past.isEmpty)
        Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
                child: Text(pick(context, 'Aucune commande sur cette période.',
                    'لا توجد طلبات في هذه الفترة.')))),
    ]);
  }

  Widget _tile(BuildContext context, Doc d, String team, {bool free = false}) {
    final pos = d['position'] as Map<String, dynamic>?;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => _openMission(d, team),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text('${categoryName(d['categorie'])} · ${d['service']}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, color: AppColors.navy)),
                  ),
                  StatusChip(d['statut']),
                ]),
                const SizedBox(height: 4),
                Text('${d['numero']} · ${formatDateTime(context, d['dateIntervention'])}'),
                Text('${d['quartier'] ?? ''}'
                    '${'${d['repere'] ?? ''}'.isEmpty ? '' : ' · ${d['repere']}'}',
                    style: const TextStyle(color: AppColors.muted)),
                Text(
                    d['surDevis'] == true && d['montantDevis'] == null
                        ? tr(context, 'onQuote')
                        : money(billable(d.data())),
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, color: AppColors.orange)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  if (free)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.orange),
                      onPressed: () => _claim(d, team),
                      icon: const Icon(Icons.pan_tool_alt),
                      label: Text(pick(context, 'Je prends cette commande',
                          'آخذ هذا الطلب')),
                    ),
                  if (pos != null)
                    OutlinedButton.icon(
                      onPressed: () => openRoute(context, pos),
                      icon: const Icon(Icons.directions),
                      label: Text(pick(context, 'Itinéraire Maps', 'المسار')),
                    ),
                ]),
              ]),
        ),
      ),
    );
  }

  Widget _list(BuildContext context, List<Doc> docs, String team,
      {bool free = false}) {
    if (docs.isEmpty) {
      return Center(
          child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
            free
                ? pick(context, 'Aucune commande libre pour le moment.',
                    'لا توجد طلبات متاحة حاليًا.')
                : pick(context, 'Aucune mission en cours.', 'لا توجد مهام جارية.'),
            textAlign: TextAlign.center),
      ));
    }
    return ListView(padding: const EdgeInsets.all(12), children: [
      if (free)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
              pick(context,
                  'Commandes pas encore prises. La première équipe qui touche « Je prends » l\'obtient.',
                  'طلبات لم تؤخذ بعد. أول فريق يضغط "آخذ" يحصل عليها.'),
              style: const TextStyle(color: AppColors.muted)),
        ),
      for (final d in docs) _tile(context, d, team, free: free),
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

  Future<void> _claim() => _run(() async {
        final agent = await _agent();
        if (agent == null) return;
        final ok = await OrderService.claim(
            widget.doc.reference, widget.team, agent);
        if (!mounted) return;
        snack(
            context,
            ok
                ? pick(context, 'Commande prise par votre équipe', 'تم أخذ الطلب لفريقك')
                : pick(context, 'Trop tard : une autre équipe l\'a déjà prise.',
                    'متأخر: فريق آخر أخذه.'),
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
  Widget build(BuildContext _) {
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
            if (o['position'] != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      minimumSize: const Size.fromHeight(48)),
                  onPressed: () => openRoute(
                      context, o['position'] as Map<String, dynamic>),
                  icon: const Icon(Icons.directions),
                  label: Text(pick(context, 'Aller chez le client (Google Maps)',
                      'الذهاب إلى العميل (خرائط Google)')),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                    pick(context, 'Pas de position GPS : suivre l\'adresse et le repère, ou appeler le client.',
                        'لا يوجد موقع: اتبع العنوان والعلامة أو اتصل بالعميل.'),
                    style: const TextStyle(color: AppColors.orange)),
              ),
            if (o['equipe'] == null && claimableStatuses.contains(st))
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.orange,
                    minimumSize: const Size.fromHeight(50)),
                onPressed: _busy ? null : _claim,
                icon: const Icon(Icons.pan_tool_alt),
                label: Text(pick(context, 'Je prends cette commande', 'آخذ هذا الطلب')),
              ),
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
            if (mine)
              StreamBuilder<List<Doc>>(
                stream: OrderService.teamPayments(widget.team),
                builder: (_, pSnap) {
                  final mineP = [
                    for (final p in pSnap.data ?? const <Doc>[])
                      if (p['commandeId'] == widget.doc.id) p
                  ];
                  final pending = mineP
                      .where((p) => p['statut'] == 'declare')
                      .fold<int>(0, (a, p) => a + (p['montant'] as num).toInt());
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final p in mineP)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                                p['statut'] == 'valide'
                                    ? Icons.check_circle
                                    : p['statut'] == 'rejete'
                                        ? Icons.cancel
                                        : Icons.hourglass_top,
                                color: p['statut'] == 'valide'
                                    ? const Color(0xFF2E7D4F)
                                    : p['statut'] == 'rejete'
                                        ? Colors.red
                                        : AppColors.orange),
                            title: Text(
                                '${formatPrice((p['montant'] as num).toInt())} · ${L(context, paymentModes[p['mode']] ?? paymentModes['autre']!)}'),
                            subtitle: Text(p['statut'] == 'valide'
                                ? pick(context, 'Validé par la direction', 'أكدته الإدارة')
                                : p['statut'] == 'rejete'
                                    ? pick(context, 'Refusé par la direction', 'رفضته الإدارة')
                                    : pick(context,
                                        'Déclaré par ${p['declarePar']}, en attente de validation',
                                        'صرّح به ${p['declarePar']}، بانتظار التأكيد')),
                          ),
                        if (st != 'affectee' && st != 'annulee')
                          OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _run(() async {
                                      final a = await _agent();
                                      if (a == null || !mounted) return;
                                      final r = await askPayment(
                                          context, due - paid - pending,
                                          pending: pending);
                                      if (r == null) return;
                                      // Ecriture locale immediate : Firestore
                                      // l'envoie des que le reseau le permet.
                                      final sent = OrderService.declarePayment(
                                          order: o,
                                          orderId: widget.doc.id,
                                          amount: r.$1,
                                          mode: r.$2,
                                          by: a,
                                          team: widget.team);
                                      sent.catchError((Object e) {
                                        if (mounted) {
                                          snack(context, '$e', error: true);
                                        }
                                        return widget.doc.reference;
                                      });
                                      if (mounted) {
                                        snack(
                                            context,
                                            pick(context,
                                                'Paiement de ${formatPrice(r.$1)} déclaré. La direction doit le valider.',
                                                'تم التصريح بدفعة ${formatPrice(r.$1)}. يجب أن تؤكدها الإدارة.'));
                                      }
                                    }),
                            icon: const Icon(Icons.payments),
                            label: Text(pick(context, 'Encaisser : déclarer un paiement reçu',
                                'تحصيل: التصريح بدفعة مستلمة')),
                          ),
                      ]);
                },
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
