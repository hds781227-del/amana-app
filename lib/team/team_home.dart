import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ratings.dart';
import '../admin/admin_data.dart';
import '../alarm_check.dart';
import '../app_state.dart';
import '../catalog.dart';
import '../connection.dart';
import '../finance.dart';
import '../icons.dart';
import '../l10n.dart';
import '../models.dart';
import '../orders.dart';
import '../staff/common.dart';
import '../theme.dart';
import '../ui.dart';
import '../planning.dart';
import 'team_board.dart';
import 'team_tracker.dart';

/// Gros caracteres pour les equipes sur le terrain (lisibles de loin et au
/// soleil, demande du 14/12).
const _big = TextStyle(
  fontSize: 21,
  fontWeight: FontWeight.w800,
  color: AppColors.navy,
);
const _mid = TextStyle(
  fontSize: 17,
  fontWeight: FontWeight.w600,
  color: Color(0xFF1F2D3D),
);
const _green = Color(0xFF2E7D4F);

IconSpec _catIcon(Object? code) =>
    categoryIcons.entries
        .where((e) => categoryCodes[e.key] == code)
        .map((e) => e.value)
        .firstOrNull ??
    (Icons.cleaning_services, AppColors.navy);

/// Gros bouton pleine largeur.
Widget bigButton(
  String text,
  IconData icon,
  VoidCallback? onPressed, {
  Color color = AppColors.navy,
}) => Padding(
  padding: const EdgeInsets.only(top: 8),
  child: ElevatedButton.icon(
    style: ElevatedButton.styleFrom(
      backgroundColor: color,
      minimumSize: const Size.fromHeight(56),
      textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
    ),
    onPressed: onPressed,
    icon: Icon(icon, size: 26),
    label: Text(text),
  ),
);

/// Demande l'heure de passage (facultative). Renvoie "HH:MM", '' pour
/// "pas d'heure", ou null si annule.
Future<String?> askArrivalTime(
  BuildContext context, {
  String? current,
  String? suggested,
}) async {
  String h(String v) => v.replaceAll(':', ' h ');
  final choice = await showDialog<String>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text(
        pick(
          context,
          'Heure de passage chez le client',
          'موعد المرور عند العميل',
        ),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            pick(
              context,
              'Facultatif. Le client sera prévenu de l\'heure à laquelle vous passerez.',
              'اختياري. سيتم إبلاغ العميل بموعد مروركم.',
            ),
          ),
        ),
        for (var i = 0; i < daySlots.length + reserveSlots.length; i++)
          () {
            final slot = [...daySlots, ...reserveSlots][i];
            final reserve = i >= daySlots.length;
            final isSuggested = slot.$1 == suggested;
            return SimpleDialogOption(
              onPressed: () => Navigator.pop(c, slot.$1),
              child: Row(
                children: [
                  Icon(
                    isSuggested ? Icons.star : Icons.schedule,
                    color: isSuggested ? AppColors.orange : AppColors.navy,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      reserve
                          ? pick(
                              context,
                              'Réserve : ${h(slot.$1)}',
                              'احتياط: ${h(slot.$1)}',
                            )
                          : pick(
                              context,
                              'Créneau ${i + 1} : ${h(slot.$1)} – ${h(slot.$2)}',
                              'الفترة ${i + 1}: ${h(slot.$1)} – ${h(slot.$2)}',
                            ),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: isSuggested
                            ? FontWeight.w800
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (isSuggested)
                    Text(
                      pick(context, 'libre', 'متاح'),
                      style: const TextStyle(color: AppColors.orange),
                    ),
                ],
              ),
            );
          }(),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(c, 'pick'),
          child: Row(
            children: [
              const Icon(Icons.edit_calendar, color: AppColors.navy),
              const SizedBox(width: 10),
              Text(
                pick(context, 'Autre heure…', 'ساعة أخرى…'),
                style: const TextStyle(fontSize: 17),
              ),
            ],
          ),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(c, ''),
          child: Text(
            pick(context, 'Pas maintenant', 'ليس الآن'),
            style: const TextStyle(fontSize: 16, color: AppColors.muted),
          ),
        ),
      ],
    ),
  );
  if (choice != 'pick' || !context.mounted) return choice;
  final now = TimeOfDay.now();
  final t = await showTimePicker(
    context: context,
    initialTime: current != null && current.contains(':')
        ? TimeOfDay(
            hour: int.tryParse(current.split(':')[0]) ?? now.hour,
            minute: int.tryParse(current.split(':')[1]) ?? 0,
          )
        : TimeOfDay(hour: (now.hour + 1) % 24, minute: 0),
  );
  if (t == null) return null;
  return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

/// Message clair selon le resultat de "Je prends" (remarque 34).
String claimMessage(BuildContext context, ClaimResult r) => switch (r) {
  ClaimResult.ok => pick(
    context,
    'Commande prise par votre équipe. Bonne route !',
    'تم أخذ الطلب لفريقك. طريق موفق!',
  ),
  ClaimResult.taken => pick(
    context,
    'Trop tard : une autre équipe a déjà pris cette commande.',
    'متأخر: فريق آخر أخذ هذا الطلب.',
  ),
  ClaimResult.busy => pick(
    context,
    'Votre équipe a déjà une mission en cours. Terminez-la avant d\'en prendre une autre.',
    'لدى فريقك مهمة جارية. أنهها قبل أخذ مهمة أخرى.',
  ),
  ClaimResult.denied => pick(
    context,
    'Refusé par le serveur : la direction doit publier les dernières règles Firestore. Prévenez la direction.',
    'رفض الخادم: يجب على الإدارة نشر آخر قواعد Firestore.',
  ),
  ClaimResult.offline => pick(
    context,
    'Pas de connexion internet. Vérifiez les données mobiles puis réessayez.',
    'لا يوجد اتصال بالإنترنت. تحقق من البيانات ثم أعد المحاولة.',
  ),
  ClaimResult.error => pick(
    context,
    'Erreur inattendue, réessayez dans un instant.',
    'خطأ غير متوقع، أعد المحاولة بعد قليل.',
  ),
};

/// Espace equipe : un compte partage par equipe (A, B, C, D, AUTO).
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
  final _gains = Filters()..period = 'semaine';
  final _history = Filters()..period = 'mois';
  String? _team;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _agent = p.getString(_agentKey));
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final team = AppScope.of(context).team;
    if (team != null && team != _team) {
      _team = team;
      TeamTracker.start(team, () => _agent);
    }
  }

  @override
  void dispose() {
    TeamTracker.stop();
    super.dispose();
  }

  Future<String?> _chooseAgent(String team) async {
    final members = await teamMembers(team).first;
    if (!mounted) return null;
    final r = await pickNames(
      context,
      members: members,
      title: pick(context, 'Qui utilise le téléphone ?', 'من يستخدم الهاتف؟'),
      initial: [?_agent],
    );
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
        busy: () => _busy,
        teamOrders: () => _mine,
        chooseAgent: () => _chooseAgent(team),
      ),
    ),
  );

  /// Regle du 14/12 : une mission prise doit etre terminee avant d'en
  /// prendre une autre.
  List<Map<String, dynamic>> _mine = const [];
  bool get _busy => _mine.any((o) => busyStatuses.contains(o['statut']));

  Future<void> _claim(Doc d, String team) async {
    if (_busy) {
      snack(
        context,
        pick(
          context,
          'Terminez d\'abord votre mission en cours avant d\'en prendre une autre.',
          'أنهِ مهمتك الحالية أولًا قبل أخذ مهمة أخرى.',
        ),
        error: true,
      );
      return;
    }
    final agent = _agent ?? await _chooseAgent(team);
    if (agent == null || !mounted) return;
    final r = await OrderService.claim(d.reference, team, agent);
    if (!mounted) return;
    final ok = r == ClaimResult.ok;
    snack(context, claimMessage(context, r), error: !ok);
    if (!ok) return;
    final h = await askArrivalTime(
      context,
      suggested: nextFreeSlot(_mine, team, DateTime.now()),
    );
    if (h != null && h.isNotEmpty) {
      OrderService.setArrivalTime(d.reference, h, agent).ignore();
    }
    if (mounted) _openMission(d, team);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final team = state.team ?? '?';
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 64,
          title: Text(
            '${pick(context, 'Équipe', 'الفريق')} $team',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          actions: [
            RefreshButton(onRefreshed: () => setState(() => _reload++)),
            IconButton(
              tooltip: pick(context, 'Dépense', 'مصروف'),
              icon: const Icon(Icons.receipt_long, size: 28),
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
                  note: e.note,
                );
                if (context.mounted) {
                  snack(
                    context,
                    pick(context, 'Dépense enregistrée', 'تم تسجيل المصروف'),
                  );
                }
              },
            ),
            IconButton(
              tooltip: tr(context, 'signOut'),
              icon: const Icon(Icons.logout, size: 28),
              onPressed: () async {
                await TeamTracker.goOffline();
                await state.signOut();
              },
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: pick(context, 'Accueil', 'الرئيسية')),
              Tab(text: pick(context, 'Disponibles', 'المتاحة')),
              Tab(text: pick(context, 'Mes missions', 'مهامي')),
              Tab(text: pick(context, 'Mes gains', 'أرباحي')),
              Tab(text: pick(context, 'Historique', 'السجل')),
            ],
          ),
        ),
        body: Column(
          children: [
            const OfflineBanner(),
            const RulesCheckBanner(),
            Material(
              color: Colors.white,
              child: InkWell(
                onTap: () => _chooseAgent(team),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                  child: Row(
                    children: [
                      const Icon(Icons.person, color: AppColors.navy, size: 30),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _agent ??
                                  pick(
                                    context,
                                    'Touchez pour choisir votre nom',
                                    'اضغط لاختيار اسمك',
                                  ),
                              style: _big.copyWith(fontSize: 19),
                            ),
                            Text(
                              pick(
                                context,
                                'Agent sur ce téléphone · position partagée avec la direction',
                                'العامل على هذا الهاتف · الموقع مُشارك مع الإدارة',
                              ),
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.edit, color: AppColors.navy),
                    ],
                  ),
                ),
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
                    if (err != null && !snap.hasData) {
                      return _message(
                        pick(
                          context,
                          'Impossible de charger les commandes. Vérifiez la connexion puis touchez Actualiser.',
                          'تعذر تحميل الطلبات. تحقق من الاتصال ثم اضغط تحديث.',
                        ),
                        detail: '$err',
                      );
                    }
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final docs = {
                      for (final d in [...?poolSnap.data, ...snap.data!])
                        d.id: d,
                    };
                    final board = TeamBoard.of(
                      team: team,
                      poolOrders: [
                        for (final d in poolSnap.data ?? const <Doc>[])
                          AdminData.withId(d),
                      ],
                      teamOrders: [
                        for (final d in snap.data!) AdminData.withId(d),
                      ],
                    );
                    _mine = board.all;
                    List<Doc> back(List<Map<String, dynamic>> l) => [
                      for (final o in l)
                        if (docs[o['id']] != null) docs[o['id']]!,
                    ];
                    final pool = back(board.pool);
                    final active = back(board.active);
                    final past = back(board.past(_history.inPeriod));
                    return TabBarView(
                      children: [
                        _dashboard(context, team, board, pool, active),
                        _poolTab(context, pool, team),
                        _list(context, active, team),
                        _gainsTab(context, team, board.all),
                        _historyTab(context, past, team),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _message(String text, {String? detail}) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center, style: _mid),
          if (detail != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                detail,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _dashboard(
    BuildContext context,
    String team,
    TeamBoard board,
    List<Doc> pool,
    List<Doc> active,
  ) {
    final now = DateTime.now();
    final today = dayKey(now);
    bool isToday(Doc d) {
      final t = asDate(d.f('dateIntervention')) ?? asDate(d.f('creeLe'));
      return t != null && dayKey(t) == today;
    }

    final inPeriod = [
      for (final o in board.all)
        if (o['statut'] != 'annulee' &&
            _period.inPeriod(
              asDate(o['termineeLe']) ??
                  asDate(o['dateIntervention']) ??
                  asDate(o['creeLe']),
            ))
          o,
    ];
    var ca = 0, done = 0, collected = 0;
    for (final o in inPeriod) {
      if (o['statut'] == 'terminee') {
        ca += billable(o);
        done++;
      }
      collected += (o['montantPaye'] as num?)?.toInt() ?? 0;
    }
    final current = active.firstOrNull;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const TeamLocationCheck(),
        const AlarmCheckCard(),
        if (current != null) ...[
          Text(
            pick(context, 'Mission en cours', 'المهمة الجارية'),
            style: _big,
          ),
          const SizedBox(height: 6),
          _tile(context, current, team, highlight: true),
        ] else
          Card(
            color: const Color(0xFFE8F5E9),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                pool.isEmpty
                    ? pick(
                        context,
                        'Aucune mission en cours. Pas de nouvelle commande pour l\'instant.',
                        'لا توجد مهمة جارية ولا طلبات جديدة حاليًا.',
                      )
                    : pick(
                        context,
                        'Aucune mission en cours. ${pool.length} commande(s) disponible(s) : voir l\'onglet Disponibles.',
                        'لا توجد مهمة جارية. ${pool.length} طلب متاح: انظر تبويب المتاحة.',
                      ),
                style: _mid,
              ),
            ),
          ),
        sectionTitle(pick(context, 'Mon planning du jour', 'برنامجي اليوم')),
        DayPlanTable(rows: teamDayPlan(board.all, team, now), big: true),
        const SizedBox(height: 8),
        Wrap(
          children: [
            BigStat(
              pick(context, 'Disponibles', 'المتاحة'),
              '${pool.length}',
              icon: Icons.notifications_active,
              color: AppColors.orange,
            ),
            BigStat(
              pick(context, 'Mes missions', 'مهامي'),
              '${active.length}',
              icon: Icons.assignment,
            ),
            BigStat(
              pick(context, 'Reçues aujourd\'hui', 'وصلت اليوم'),
              '${[...pool, ...active].where(isToday).length}',
              icon: Icons.today,
            ),
          ],
        ),
        TeamStars(team: team),
        sectionTitle(
          pick(context, 'Chiffre d\'affaires de l\'équipe', 'رقم أعمال الفريق'),
        ),
        FilterBar(
          f: _period,
          showTeam: false,
          showCategory: false,
          onChanged: () => setState(() {}),
        ),
        StreamBuilder<List<Doc>>(
          key: ValueKey('pay$_reload'),
          stream: OrderService.teamPayments(team),
          builder: (context, pSnap) => StreamBuilder<List<Doc>>(
            key: ValueKey('dep$_reload'),
            stream: OrderService.teamExpenses(team),
            builder: (context, eSnap) {
              var pending = 0, expenses = 0;
              for (final p in pSnap.data ?? const <Doc>[]) {
                if (p.f('statut') == 'declare' &&
                    _period.inPeriod(asDate(p.f('creeLe')))) {
                  pending += (p.f('montant') as num?)?.toInt() ?? 0;
                }
              }
              for (final e in eSnap.data ?? const <Doc>[]) {
                if (_period.inPeriod(asDate(e.f('date'))) &&
                    e.f('statut') != 'rejete') {
                  expenses += (e.f('montant') as num?)?.toInt() ?? 0;
                }
              }
              return Wrap(
                children: [
                  BigStat(
                    pick(context, 'Terminées', 'منتهية'),
                    '$done',
                    icon: Icons.task_alt,
                    color: _green,
                  ),
                  BigStat(
                    pick(context, 'Chiffre d\'affaires', 'رقم الأعمال'),
                    money(ca),
                    icon: Icons.trending_up,
                  ),
                  BigStat(
                    pick(context, 'Encaissé (validé)', 'محصّل (مؤكد)'),
                    money(collected),
                    icon: Icons.payments,
                    color: _green,
                  ),
                  BigStat(
                    pick(context, 'À valider', 'للتأكيد'),
                    money(pending),
                    icon: Icons.hourglass_top,
                    color: AppColors.orange,
                  ),
                  BigStat(
                    pick(context, 'Dépenses', 'المصاريف'),
                    money(expenses),
                    icon: Icons.receipt_long,
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _gainsTab(
    BuildContext context,
    String team,
    List<Map<String, dynamic>> all,
  ) {
    if (team == autoTeam) {
      final done = all
          .where(
            (o) =>
                o['statut'] == 'terminee' &&
                _gains.inPeriod(
                  asDate(o['termineeLe']) ?? asDate(o['dateIntervention']),
                ),
          )
          .length;
      return ListView(
        padding: const EdgeInsets.all(12),
        children: [
          FilterBar(
            f: _gains,
            showTeam: false,
            showCategory: false,
            onChanged: () => setState(() {}),
          ),
          BigStat(
            pick(context, 'Prestations terminées', 'خدمات منتهية'),
            '$done',
            icon: Icons.task_alt,
            color: _green,
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              pick(
                context,
                'La commission de 6 % concerne uniquement les agents AMANA NADIF.',
                'عمولة 6٪ تخص عمال أمانة نظيف فقط.',
              ),
              style: _mid,
            ),
          ),
        ],
      );
    }
    final days = payByDay(all, _gains.inPeriod);
    final totals = <String, AgentPay>{};
    for (final d in days) {
      for (final a in d.agents.entries) {
        final t = totals.putIfAbsent(a.key, () => AgentPay(a.value.name, team));
        t.prestations += a.value.prestations;
        t.commission += a.value.commission;
        t.days.addAll(a.value.days);
      }
    }
    final sum = totals.values.fold<int>(0, (s, a) => s + a.total);
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        FilterBar(
          f: _gains,
          showTeam: false,
          showCategory: false,
          onChanged: () => setState(() {}),
        ),
        Card(
          color: AppColors.navy,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pick(
                    context,
                    'Total des gains de l\'équipe',
                    'مجموع أرباح الفريق',
                  ),
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
                Text(
                  money(sum),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  pick(
                    context,
                    '6 % par prestation AMANA NADIF + pause 500 FCFA par jour travaillé',
                    '6٪ لكل خدمة أمانة نظيف + استراحة 500 فرنك لكل يوم عمل',
                  ),
                  style: const TextStyle(
                    color: Color(0xFFD6DEEA),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (totals.isEmpty)
          _message(
            pick(
              context,
              'Aucune prestation AMANA NADIF terminée sur cette période.',
              'لا توجد خدمات أمانة نظيف منتهية في هذه الفترة.',
            ),
          ),
        if (totals.isNotEmpty) ...[
          sectionTitle(pick(context, 'Par agent', 'حسب العامل')),
          for (final a in totals.values)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            a.name,
                            style: _big.copyWith(fontSize: 19),
                          ),
                        ),
                        Text(money(a.total), style: _big),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pick(
                        context,
                        '${a.prestations} prestation(s) · commission ${money(a.commission)} · pauses ${money(a.breaks)} (${a.days.length} jour(s))',
                        '${a.prestations} خدمة · عمولة ${money(a.commission)} · استراحات ${money(a.breaks)} (${a.days.length} يوم)',
                      ),
                      style: const TextStyle(
                        fontSize: 15,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          sectionTitle(pick(context, 'Jour par jour', 'يومًا بيوم')),
          for (final d in days)
            Card(
              child: ExpansionTile(
                title: Text(_dayLabel(context, d.day), style: _mid),
                trailing: Text(money(d.total), style: priceStyle),
                children: [
                  for (final a in d.agents.values)
                    ListTile(
                      title: Text(a.name, style: const TextStyle(fontSize: 16)),
                      subtitle: Text(
                        pick(
                          context,
                          '${a.prestations} prestation(s) · ${money(a.commission)} + pause ${money(a.breaks)}',
                          '${a.prestations} خدمة · ${money(a.commission)} + استراحة ${money(a.breaks)}',
                        ),
                      ),
                      trailing: Text(money(a.total), style: priceStyleSmall),
                    ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  String _dayLabel(BuildContext context, String key) {
    final p = key.split('-').map(int.parse).toList();
    return formatDay(context, DateTime(p[0], p[1], p[2]));
  }

  Widget _historyTab(BuildContext context, List<Doc> past, String team) {
    var ca = 0;
    for (final d in past) {
      if (d.f('statut') == 'terminee') ca += billable(d.data());
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        FilterBar(
          f: _history,
          showTeam: false,
          showCategory: false,
          onChanged: () => setState(() {}),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            pick(
              context,
              '${past.length} commande(s) · ${money(ca)}',
              '${past.length} طلب · ${money(ca)}',
            ),
            style: _big.copyWith(fontSize: 18),
          ),
        ),
        for (final d in past) _tile(context, d, team),
        if (past.isEmpty)
          _message(
            pick(
              context,
              'Aucune commande sur cette période.',
              'لا توجد طلبات في هذه الفترة.',
            ),
          ),
      ],
    );
  }

  Widget _tile(
    BuildContext context,
    Doc d,
    String team, {
    bool free = false,
    bool highlight = false,
  }) {
    final o = d.data();
    final pos = o['position'] as Map<String, dynamic>?;
    final spec = _catIcon(o['categorie']);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: highlight || free ? AppColors.orange : AppColors.border,
          width: highlight || free ? 2.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openMission(d, team),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ServiceIcon(spec, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${o['service'] ?? ''}',
                          style: _big.copyWith(fontSize: 19),
                        ),
                        Text(
                          categoryName(o['categorie']),
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              StatusChip(o['statut']),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.place, color: AppColors.orange, size: 22),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${o['quartier'] ?? ''}'
                      '${'${o['repere'] ?? ''}'.isEmpty ? '' : ' · ${o['repere']}'}',
                      style: _mid,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  const Icon(Icons.schedule, color: AppColors.navy, size: 22),
                  const SizedBox(width: 6),
                  Expanded(child: Text(whenText(context, o), style: _mid)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                amountText(context, o),
                style: priceStyle.copyWith(fontSize: 20),
              ),
              Text(
                'N° ${o['numero'] ?? d.id}',
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              if (free && !_busy)
                bigButton(
                  pick(context, 'JE PRENDS CETTE COMMANDE', 'آخذ هذا الطلب'),
                  Icons.pan_tool_alt,
                  () => _claim(d, team),
                  color: AppColors.orange,
                ),
              if (free && _busy)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    pick(
                      context,
                      '🔒 Terminez d\'abord votre mission en cours pour prendre celle-ci.',
                      '🔒 أنهِ مهمتك الحالية أولًا لأخذ هذه.',
                    ),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              if (!free && activeStatuses.contains(o['statut'])) ...[
                Row(
                  children: [
                    Expanded(
                      child: bigButton(
                        pick(context, 'Appeler', 'اتصال'),
                        Icons.phone,
                        () => callPhone(context, '${o['telephone'] ?? ''}'),
                        color: _green,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: bigButton(
                        pick(context, 'Itinéraire', 'المسار'),
                        Icons.directions,
                        pos == null ? null : () => openRoute(context, pos),
                      ),
                    ),
                  ],
                ),
              ],
              if (free && pos != null)
                TextButton.icon(
                  onPressed: () => openRoute(context, pos),
                  icon: const Icon(Icons.map),
                  label: Text(
                    pick(context, 'Voir sur Google Maps', 'عرض على الخريطة'),
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _poolTab(BuildContext context, List<Doc> pool, String team) {
    return StreamBuilder<List<Doc>>(
      key: ValueKey('taken$_reload'),
      stream: OrderService.recentlyTaken(),
      builder: (context, takenSnap) {
        final taken = [
          for (final t in takenSnap.data ?? const <Doc>[])
            if (teamHandles(team, t.f('categorie'))) t,
        ];
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Text(
              pick(
                context,
                'Commandes pas encore prises. La première équipe qui touche « Je prends » l\'obtient.',
                'طلبات لم تؤخذ بعد. أول فريق يضغط "آخذ" يحصل عليها.',
              ),
              style: const TextStyle(fontSize: 15, color: AppColors.muted),
            ),
            const SizedBox(height: 8),
            if (pool.isEmpty)
              _message(
                pick(
                  context,
                  'Aucune commande libre pour le moment.',
                  'لا توجد طلبات متاحة حاليًا.',
                ),
              ),
            for (final d in pool) _tile(context, d, team, free: true),
            if (taken.isNotEmpty) ...[
              sectionTitle(
                pick(
                  context,
                  'Déjà prises (24 dernières heures)',
                  'مأخوذة (آخر 24 ساعة)',
                ),
              ),
              for (final t in taken)
                Card(
                  color: const Color(0xFFEFF1F4),
                  child: ListTile(
                    leading: Icon(
                      Icons.lock,
                      color: t.f('equipe') == team ? _green : AppColors.muted,
                      size: 30,
                    ),
                    title: Text(
                      '${t.f('service') ?? ''} · ${t.f('quartier') ?? ''}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      t.f('equipe') == team
                          ? pick(
                              context,
                              'Prise par votre équipe (${t.f('agentNom') ?? ''})',
                              'أخذها فريقك (${t.f('agentNom') ?? ''})',
                            )
                          : pick(
                              context,
                              'Déjà prise par l\'équipe ${t.f('equipe')} · ${formatDateTime(context, t.f('le'))}',
                              'أخذها الفريق ${t.f('equipe')} · ${formatDateTime(context, t.f('le'))}',
                            ),
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _list(BuildContext context, List<Doc> docs, String team) {
    if (docs.isEmpty) {
      return _message(
        pick(context, 'Aucune mission en cours.', 'لا توجد مهام جارية.'),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [for (final d in docs) _tile(context, d, team)],
    );
  }
}

/// Grande tuile de chiffre, lisible de loin.
class BigStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const BigStat(
    this.label,
    this.value, {
    super.key,
    required this.icon,
    this.color = AppColors.navy,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 172,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  color: color == AppColors.orange ? AppColors.orange : color,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                color: color == AppColors.orange ? AppColors.navy : color,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class MissionScreen extends StatefulWidget {
  final Doc doc;
  final String team;
  final String? Function() agent;
  final Future<String?> Function() chooseAgent;
  final bool Function() busy;
  final List<Map<String, dynamic>> Function() teamOrders;
  const MissionScreen({
    super.key,
    required this.doc,
    required this.team,
    required this.agent,
    required this.chooseAgent,
    required this.busy,
    required this.teamOrders,
  });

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

  Future<String?> _agent() async =>
      widget.agent() ?? await widget.chooseAgent();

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
      widget.doc.reference,
      widget.team,
      agent,
    );
    if (!mounted) return;
    snack(
      context,
      ok
          ? pick(context, 'Mission acceptée', 'تم قبول المهمة')
          : pick(
              context,
              'Mission déjà prise ou indisponible.',
              'المهمة مأخوذة أو غير متاحة.',
            ),
      error: !ok,
    );
    if (ok) await _setTime(null, agent);
  });

  Future<void> _setTime(String? current, [String? agent]) async {
    final a = agent ?? await _agent();
    if (a == null || !mounted) return;
    final h = await askArrivalTime(
      context,
      current: current,
      suggested: nextFreeSlot(widget.teamOrders(), widget.team, DateTime.now()),
    );
    if (h == null || h.isEmpty) return;
    await OrderService.setArrivalTime(widget.doc.reference, h, a);
  }

  Future<void> _claim() => _run(() async {
    if (widget.busy()) {
      snack(
        context,
        pick(
          context,
          'Terminez d\'abord votre mission en cours avant d\'en prendre une autre.',
          'أنهِ مهمتك الحالية أولًا قبل أخذ مهمة أخرى.',
        ),
        error: true,
      );
      return;
    }
    final agent = await _agent();
    if (agent == null) return;
    final r = await OrderService.claim(
      widget.doc.reference,
      widget.team,
      agent,
    );
    if (!mounted) return;
    final ok = r == ClaimResult.ok;
    snack(context, claimMessage(context, r), error: !ok);
    if (ok) await _setTime(null, agent);
  });

  Future<void> _next(Map<String, dynamic> o, String status) => _run(() async {
    final agent = await _agent();
    if (agent == null || !mounted) return;
    List<String>? agents;
    if (status == 'terminee') {
      final members = await teamMembers(widget.team).first;
      if (!mounted) return;
      agents = await pickNames(
        context,
        members: members,
        multiple: true,
        initial: [
          ...((o['agentsIntervenants'] as List?) ?? const []).map((e) => '$e'),
          if (o['agentNom'] != null) '${o['agentNom']}',
        ],
        title: o['categorie'] == 'nadif'
            ? pick(
                context,
                'Agents ayant fait la prestation',
                'العمال الذين قاموا بالخدمة',
              )
            : pick(context, 'Agents présents', 'العمال الحاضرون'),
      );
      if (agents == null) return;
    }
    await OrderService.teamStatus(
      widget.doc.reference,
      status: status,
      by: agent,
      agents: agents,
      observations: _obs.text.trim(),
    );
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
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              PriceAlert(o, forTeam: true),
              Row(
                children: [
                  ServiceIcon(_catIcon(o['categorie']), size: 52),
                  const SizedBox(width: 12),
                  Expanded(child: Text('${o['service']}', style: _big)),
                ],
              ),
              const SizedBox(height: 8),
              StatusChip(st),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.place, color: AppColors.orange, size: 24),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${o['quartier'] ?? ''}'
                      '${'${o['repere'] ?? ''}'.isEmpty ? '' : ' · ${o['repere']}'}',
                      style: _mid,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  const Icon(Icons.schedule, color: AppColors.navy, size: 24),
                  const SizedBox(width: 6),
                  Expanded(child: Text(whenText(context, o), style: _mid)),
                  if (mine && working)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                              () => _setTime('${o['heurePassage'] ?? ''}'),
                            ),
                      child: Text(
                        o['heurePassage'] == null
                            ? pick(context, 'Indiquer l\'heure', 'تحديد الساعة')
                            : pick(
                                context,
                                'Modifier l\'heure',
                                'تعديل الساعة',
                              ),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              if (o['agentNom'] != null)
                infoRow(
                  pick(context, 'Acceptée par', 'قبلها'),
                  '${o['agentNom']}',
                ),
              Row(
                children: [
                  Expanded(
                    child: bigButton(
                      pick(context, 'Appeler le client', 'اتصل بالعميل'),
                      Icons.phone,
                      () => callPhone(context, '${o['telephone'] ?? ''}'),
                      color: _green,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: bigButton(
                      pick(context, 'Itinéraire', 'المسار'),
                      Icons.directions,
                      o['position'] == null
                          ? null
                          : () => openRoute(
                              context,
                              o['position'] as Map<String, dynamic>,
                            ),
                    ),
                  ),
                ],
              ),
              if (o['position'] == null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    pick(
                      context,
                      'Pas de position GPS : suivre l\'adresse et le repère, ou appeler le client.',
                      'لا يوجد موقع: اتبع العنوان والعلامة أو اتصل بالعميل.',
                    ),
                    style: const TextStyle(
                      color: AppColors.orange,
                      fontSize: 15,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              if (o['equipe'] == null &&
                  claimableStatuses.contains(st) &&
                  teamHandles(widget.team, o['categorie']))
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.orange,
                    minimumSize: const Size.fromHeight(58),
                  ),
                  onPressed: _busy ? null : _claim,
                  icon: const Icon(Icons.pan_tool_alt),
                  label: Text(
                    pick(context, 'Je prends cette commande', 'آخذ هذا الطلب'),
                  ),
                ),
              ClientCard(o),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: orderAmounts(context, o),
                ),
              ),
              detailsCard(context, o),
              if (o['categorie'] == categoryCodes[Category.gps] &&
                  (o['details'] as Map?)?['forfaitDataMensuelClient'] != null)
                Card(
                  color: AppColors.background,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      pick(
                        context,
                        'Forfait data payé par le client : ${formatPrice(gpsMonthlyDataPlan)} / mois (hors prix d\'installation).',
                        'باقة البيانات يدفعها العميل: ${formatPrice(gpsMonthlyDataPlan)} شهريًا (خارج سعر التركيب).',
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              if (mine && st == 'affectee')
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.orange,
                    minimumSize: const Size.fromHeight(58),
                  ),
                  onPressed: _busy ? null : _accept,
                  icon: const Icon(Icons.check_circle),
                  label: Text(
                    pick(context, 'Accepter la mission', 'قبول المهمة'),
                  ),
                ),
              if (mine && next != null)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: next == 'terminee'
                        ? const Color(0xFF2E7D4F)
                        : AppColors.navy,
                    minimumSize: const Size.fromHeight(58),
                    textStyle: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  onPressed: _busy ? null : () => _next(o, next),
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(statusText(context, next)),
                ),
              if (mine && (st == 'en_route' || st == 'arrivee'))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB71C1C),
                      minimumSize: const Size.fromHeight(52),
                      side: const BorderSide(
                        color: Color(0xFFB71C1C),
                        width: 2,
                      ),
                    ),
                    onPressed: _busy
                        ? null
                        : () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (c) => AlertDialog(
                                title: Text(
                                  pick(
                                    context,
                                    'Client absent ?',
                                    'العميل غائب؟',
                                  ),
                                ),
                                content: Text(
                                  pick(
                                    context,
                                    'Le client n\'est pas là. La commande revient à la direction et votre équipe est libérée.',
                                    'العميل غير موجود. يعود الطلب إلى الإدارة ويتحرر فريقك.',
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(c, false),
                                    child: Text(
                                      pick(context, 'Annuler', 'إلغاء'),
                                    ),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: const Size(120, 48),
                                    ),
                                    onPressed: () => Navigator.pop(c, true),
                                    child: Text(
                                      pick(context, 'Confirmer', 'تأكيد'),
                                    ),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) await _next(o, 'absent');
                          },
                    icon: const Icon(Icons.person_off),
                    label: Text(
                      pick(context, 'Client absent', 'العميل غائب'),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              if (mine && working) ...[
                sectionTitle(pick(context, 'Observations', 'ملاحظات')),
                TextField(
                  controller: _obs,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: pick(
                      context,
                      'Remarques sur la prestation',
                      'ملاحظات حول الخدمة',
                    ),
                  ),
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
                              widget.doc.reference,
                              _obs.text.trim(),
                              a,
                            );
                          }),
                    child: Text(pick(context, 'Enregistrer', 'حفظ')),
                  ),
                ),
              ],
              PhotosSection(
                ref: widget.doc.reference,
                by: widget.agent(),
                canAdd: mine && st != 'affectee' && st != 'annulee',
              ),
              sectionTitle(tr(context, 'payment')),
              infoRow(
                pick(context, 'Statut', 'الحالة'),
                L(
                  context,
                  paymentStatusLabels[o['statutPaiement']] ??
                      paymentStatusLabels['non_paye']!,
                ),
              ),
              infoRow(
                pick(context, 'Payé (validé)', 'مدفوع (مؤكد)'),
                formatPrice(paid),
              ),
              infoRow(
                pick(context, 'Reste', 'المتبقي'),
                formatPrice((due - paid).clamp(0, 1 << 31)),
              ),
              if (mine)
                StreamBuilder<List<Doc>>(
                  stream: OrderService.teamPayments(widget.team),
                  builder: (_, pSnap) {
                    final mineP = [
                      for (final p in pSnap.data ?? const <Doc>[])
                        if (p.f('commandeId') == widget.doc.id) p,
                    ];
                    final pending = mineP
                        .where((p) => p.f('statut') == 'declare')
                        .fold<int>(
                          0,
                          (a, p) => a + (p.f('montant') as num).toInt(),
                        );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final p in mineP)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              p.f('statut') == 'valide'
                                  ? Icons.check_circle
                                  : p.f('statut') == 'rejete'
                                  ? Icons.cancel
                                  : Icons.hourglass_top,
                              color: p.f('statut') == 'valide'
                                  ? const Color(0xFF2E7D4F)
                                  : p.f('statut') == 'rejete'
                                  ? Colors.red
                                  : AppColors.orange,
                            ),
                            title: Text(
                              '${formatPrice((p.f('montant') as num).toInt())} · ${L(context, paymentModes[p.f('mode')] ?? paymentModes['autre']!)}',
                            ),
                            subtitle: Text(
                              p.f('statut') == 'valide'
                                  ? pick(
                                      context,
                                      'Validé par la direction',
                                      'أكدته الإدارة',
                                    )
                                  : p.f('statut') == 'rejete'
                                  ? pick(
                                      context,
                                      'Refusé par la direction',
                                      'رفضته الإدارة',
                                    )
                                  : pick(
                                      context,
                                      'Déclaré par ${p.f('declarePar')}, en attente de validation',
                                      'صرّح به ${p.f('declarePar')}، بانتظار التأكيد',
                                    ),
                            ),
                          ),
                        if (st != 'affectee' && st != 'annulee')
                          OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _run(() async {
                                    final a = await _agent();
                                    if (a == null || !mounted) return;
                                    final r = await askPayment(
                                      context,
                                      due - paid - pending,
                                      pending: pending,
                                    );
                                    if (r == null) return;
                                    // Ecriture locale immediate : Firestore
                                    // l'envoie des que le reseau le permet.
                                    final sent = OrderService.declarePayment(
                                      order: o,
                                      orderId: widget.doc.id,
                                      amount: r.$1,
                                      mode: r.$2,
                                      by: a,
                                      team: widget.team,
                                    );
                                    sent.catchError((Object e) {
                                      if (mounted) {
                                        snack(context, '$e', error: true);
                                      }
                                      return widget.doc.reference;
                                    });
                                    if (mounted) {
                                      snack(
                                        context,
                                        pick(
                                          context,
                                          'Paiement de ${formatPrice(r.$1)} déclaré. La direction doit le valider.',
                                          'تم التصريح بدفعة ${formatPrice(r.$1)}. يجب أن تؤكدها الإدارة.',
                                        ),
                                      );
                                    }
                                  }),
                            icon: const Icon(Icons.payments),
                            label: Text(
                              pick(
                                context,
                                'Encaisser : déclarer un paiement reçu',
                                'تحصيل: التصريح بدفعة مستلمة',
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              if (mine && working)
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _run(() async {
                          final a = await _agent();
                          if (a == null || !mounted) return;
                          final e = await askExpense(
                            context,
                            orderId: widget.doc.id,
                          );
                          if (e == null) return;
                          await OrderService.addExpense(
                            date: e.date,
                            kind: e.kind,
                            amount: e.amount,
                            orderId: e.orderId,
                            team: widget.team,
                            agent: a,
                            note: e.note,
                          );
                        }),
                  icon: const Icon(Icons.receipt_long),
                  label: Text(
                    pick(context, 'Ajouter une dépense', 'إضافة مصروف'),
                  ),
                ),
              JournalSection(widget.doc.reference),
            ],
          ),
        );
      },
    );
  }
}

/// Tableau du planning quotidien (meme presentation que le document de la
/// direction : N°, client, horaire, telephone, quartier, statut).
class DayPlanTable extends StatelessWidget {
  final List<PlanRow> rows;
  final bool big;
  final String? forTeam;
  const DayPlanTable({
    super.key,
    required this.rows,
    this.big = false,
    this.forTeam,
  });

  @override
  Widget build(BuildContext context) {
    final fs = big ? 16.0 : 14.0;
    final bold = TextStyle(
      fontSize: fs,
      fontWeight: FontWeight.w800,
      color: AppColors.navy,
    );
    final normal = TextStyle(fontSize: fs, fontWeight: FontWeight.w600);
    final filled = rows.where((r) => r.order != null).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              pick(
                context,
                '$filled prestation(s) prévue(s) · moyenne 4 par jour',
                '$filled خدمة مبرمجة · المعدل 4 يوميًا',
              ),
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 6),
            for (final r in rows)
              if (r.label != 'R' || r.order != null)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppColors.border)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 26, child: Text(r.label, style: bold)),
                      SizedBox(
                        width: big ? 118 : 104,
                        child: Text(r.hours, style: bold),
                      ),
                      Expanded(
                        child: r.order == null
                            ? Text(
                                pick(context, 'Libre', 'متاح'),
                                style: normal.copyWith(color: AppColors.muted),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${r.order!['nom'] ?? ''}',
                                    style: normal,
                                  ),
                                  Text(
                                    '${r.order!['quartier'] ?? ''} · ${r.order!['telephone'] ?? ''}',
                                    style: TextStyle(
                                      fontSize: fs - 2,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                      if (r.order != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor(r.order!['statut']),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            planStatus(r.order!, forTeam: forTeam),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                pick(
                  context,
                  'Pause 12h30 – 13h00 · 30 min de déplacement entre deux prestations',
                  'استراحة 12:30 – 13:00 · 30 دقيقة تنقل بين خدمتين',
                ),
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
