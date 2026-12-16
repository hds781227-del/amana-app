import '../safe_field.dart';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../connection.dart';
import '../finance.dart';
import '../models.dart';
import '../theme.dart';
import '../ui.dart';
import 'admin_data.dart';
import 'admin_tools.dart';
import 'admin_money.dart';
import 'admin_orders.dart';
import 'admin_settings.dart';
import 'phone_order.dart';

/// Espace direction : droits complets (verifies aussi dans les regles).
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  final data = AdminData();
  int _section = 0;

  static const _sections = [
    (Icons.dashboard, 'Tableau de bord'),
    (Icons.list_alt, 'Commandes et devis'),
    (Icons.calendar_month, 'Planning'),
    (Icons.payments, 'Paiements à valider'),
    (Icons.receipt_long, 'Dépenses'),
    (Icons.percent, 'Commissions NADIF'),
    (Icons.people, 'Clients'),
    (Icons.groups, 'Équipes'),
    (Icons.map, 'Où sont les équipes'),
    (Icons.location_city, 'Quartiers'),
    (Icons.design_services, 'Autres services'),
    (Icons.restart_alt, 'Données de test'),
  ];

  @override
  void initState() {
    super.initState();
    data.start();
  }

  @override
  void dispose() {
    data.dispose();
    super.dispose();
  }

  Widget _body() => switch (_section) {
    0 => DashboardView(data: data),
    1 => OrdersAdminView(data: data),
    2 => PlanningView(data: data),
    3 => PaymentsView(data: data),
    4 => ExpensesView(data: data),
    5 => CommissionsView(data: data),
    6 => ClientsView(data: data),
    7 => const TeamsView(),
    8 => const TeamMapView(),
    9 => const QuartiersView(),
    10 => const ServicesAdminView(),
    _ => ResetView(data: data),
  };

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_sections[_section].$2),
        actions: [
          IconButton(
            tooltip: 'Nouvelle commande par téléphone',
            icon: const Icon(Icons.add_call),
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const PhoneOrderScreen())),
          ),
          RefreshButton(
            onRefreshed: () {
              data.restart();
              setState(() {});
            },
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(color: AppColors.white),
              child: Column(
                children: [
                  Image.asset('assets/icone.png', height: 70),
                  const SizedBox(height: 6),
                  const Text(
                    'AMANA NADIF · Direction',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.add_call, color: AppColors.orange),
              title: const Text('Nouvelle commande par téléphone'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PhoneOrderScreen()),
                );
              },
            ),
            const Divider(),
            for (var i = 0; i < _sections.length; i++)
              ListTile(
                leading: Icon(
                  _sections[i].$1,
                  color: i == _section ? AppColors.orange : AppColors.navy,
                ),
                title: Text(_sections[i].$2),
                selected: i == _section,
                onTap: () {
                  setState(() => _section = i);
                  Navigator.pop(context);
                },
              ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Se déconnecter'),
              onTap: () => state.signOut(),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          const OfflineBanner(),
          const RulesCheckBanner(direction: true),
          Expanded(
            child: ListenableBuilder(
              listenable: data,
              builder: (context, _) {
                if (data.error != null && !data.loaded) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('Erreur de chargement : ${data.error}'),
                    ),
                  );
                }
                if (!data.loaded) {
                  return const Center(child: CircularProgressIndicator());
                }
                return _body();
              },
            ),
          ),
        ],
      ),
    );
  }
}

class DashboardView extends StatefulWidget {
  final AdminData data;
  const DashboardView({super.key, required this.data});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  final f = Filters();

  @override
  Widget build(BuildContext context) {
    final orders = [
      for (final o in widget.data.orderMaps)
        if (f.matchOrder(o)) o,
    ];
    final payments = [
      for (final p in widget.data.payments)
        if (f.inPeriod(asDate(p.f('creeLe'))) &&
            (f.team == null || p.f('equipe') == f.team))
          p.data(),
    ];
    final expenses = [
      for (final e in widget.data.expenses)
        if (f.inPeriod(asDate(e.f('date'))) &&
            (f.team == null || e.f('equipe') == f.team))
          e.data(),
    ];
    final s = summarize(orders: orders, payments: payments, expenses: expenses);
    final pendingAll = widget.data.payments
        .where((p) => p.f('statut') == 'declare')
        .length;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        FilterBar(f: f, onChanged: () => setState(() {})),
        const SizedBox(height: 8),
        Wrap(
          children: [
            StatTile('Commandes', '${orders.length}'),
            StatTile(
              'Nouvelles',
              '${s.count('nouvelle') + s.count('attente_affectation')}',
              color: AppColors.orange,
            ),
            StatTile(
              'En cours',
              '${s.count('affectee') + s.count('acceptee') + s.count('en_route') + s.count('arrivee') + s.count('en_cours')}',
            ),
            StatTile(
              'Terminées',
              '${s.count('terminee')}',
              color: const Color(0xFF2E7D4F),
            ),
            StatTile(
              'Annulées',
              '${s.count('annulee')}',
              color: AppColors.muted,
            ),
            StatTile('Montant facturé', money(s.billed)),
            StatTile(
              'Encaissé (validé)',
              money(s.collected),
              color: const Color(0xFF2E7D4F),
            ),
            StatTile(
              'Reste à encaisser',
              money(s.balance),
              color: AppColors.orange,
            ),
            StatTile(
              'Paiements à valider',
              '$pendingAll',
              color: AppColors.orange,
            ),
            StatTile('Réductions auto', money(s.discounts)),
            StatTile('Commissions 6 %', money(s.commissions)),
            StatTile('Pauses 500 F', money(s.breaks)),
            StatTile('Dépenses', money(s.expenses)),
            StatTile('Après charges suivies', money(s.remaining)),
          ],
        ),
        const Padding(
          padding: EdgeInsets.all(6),
          child: Text(
            '« Après charges suivies » = facturé − commissions − pauses − dépenses saisies. '
            "Ce n'est pas un bénéfice comptable : salaires et autres frais ne sont pas inclus.",
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ),
        sectionTitle('Par statut'),
        for (final st in orderStatuses)
          if (s.count(st) > 0)
            ListTile(
              dense: true,
              leading: StatusChip(st),
              trailing: Text('${s.count(st)}'),
            ),
        sectionTitle('Par équipe'),
        for (final t in teams)
          ListTile(
            dense: true,
            title: Text('Équipe $t'),
            trailing: Text(
              '${s.byTeam[t]?['missions'] ?? 0} missions · ${s.byTeam[t]?['terminee'] ?? 0} terminées',
            ),
          ),
      ],
    );
  }
}
