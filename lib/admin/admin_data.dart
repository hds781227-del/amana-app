import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../finance.dart';
import '../l10n.dart';
import '../orders.dart';
import '../theme.dart';

/// Donnees de la direction, chargees une fois et tenues a jour en temps reel.
class AdminData extends ChangeNotifier {
  List<Doc> orders = [];
  List<Doc> payments = [];
  List<Doc> expenses = [];
  bool loaded = false;
  String? error;
  final _subs = <StreamSubscription>[];

  void start() {
    final db = FirebaseFirestore.instance;
    void onErr(Object e) {
      error = '$e';
      notifyListeners();
    }

    _subs.add(
      OrderService.all().listen((d) {
        orders = d;
        loaded = true;
        notifyListeners();
      }, onError: onErr),
    );
    _subs.add(
      db
          .collection('paiements')
          .orderBy('creeLe', descending: true)
          .limit(1000)
          .snapshots()
          .listen((s) {
            payments = s.docs;
            notifyListeners();
          }, onError: onErr),
    );
    _subs.add(
      db
          .collection('depenses')
          .orderBy('date', descending: true)
          .limit(1000)
          .snapshots()
          .listen((s) {
            expenses = s.docs;
            notifyListeners();
          }, onError: onErr),
    );
  }

  /// Relance l'ecoute apres un souci de reseau.
  void restart() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    error = null;
    start();
  }

  /// Commande avec son id, pour les calculs.
  static Map<String, dynamic> withId(Doc d) => {...d.data(), 'id': d.id};

  List<Map<String, dynamic>> get orderMaps => [
    for (final d in orders) withId(d),
  ];

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}

/// Date de reference d'une commande : date d'intervention, sinon creation.
DateTime? orderDate(Map<String, dynamic> o) =>
    asDate(o['dateIntervention']) ?? asDate(o['creeLe']);

/// Filtre commun : periode, equipe, categorie.
class Filters {
  String period = 'mois';
  DateTime? from;
  DateTime? to;
  String? team;
  String? category;

  (DateTime, DateTime) bounds() =>
      periodBounds(period, DateTime.now(), from, to);

  bool inPeriod(DateTime? d) {
    if (d == null) return false;
    final (a, b) = bounds();
    return !d.isBefore(a) && d.isBefore(b);
  }

  bool matchOrder(Map<String, dynamic> o) =>
      inPeriod(orderDate(o)) &&
      (team == null || o['equipe'] == team) &&
      (category == null || o['categorie'] == category);
}

class FilterBar extends StatelessWidget {
  final Filters f;
  final VoidCallback onChanged;
  final bool showTeam;
  final bool showCategory;
  const FilterBar({
    super.key,
    required this.f,
    required this.onChanged,
    this.showTeam = true,
    this.showCategory = true,
  });

  @override
  Widget build(BuildContext context) {
    const periods = {
      'jour': "Aujourd'hui",
      'semaine': 'Semaine',
      'mois': 'Mois',
      'mois_passe': 'Mois passé',
      'annee': 'Année',
      'annee_passee': 'Année passée',
      'custom': 'Période…',
    };
    final ml = MaterialLocalizations.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final e in periods.entries)
          ChoiceChip(
            label: Text(
              e.key == 'custom' && f.period == 'custom' && f.from != null
                  ? '${ml.formatShortDate(f.from!)} → ${ml.formatShortDate(f.to ?? f.from!)}'
                  : e.value,
            ),
            selected: f.period == e.key,
            onSelected: (_) async {
              if (e.key == 'custom') {
                final r = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2025),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (r == null) return;
                f.from = r.start;
                f.to = r.end;
              }
              f.period = e.key;
              onChanged();
            },
          ),
        if (showTeam)
          DropdownButton<String?>(
            value: f.team,
            hint: const Text('Toutes équipes'),
            items: [
              const DropdownMenuItem(
                value: null,
                child: Text('Toutes équipes'),
              ),
              for (final t in ['A', 'B', 'C', 'D'])
                DropdownMenuItem(value: t, child: Text('Équipe $t')),
            ],
            onChanged: (v) {
              f.team = v;
              onChanged();
            },
          ),
        if (showCategory)
          DropdownButton<String?>(
            value: f.category,
            hint: const Text('Toutes catégories'),
            items: [
              const DropdownMenuItem(
                value: null,
                child: Text('Toutes catégories'),
              ),
              for (final c in Category.values)
                DropdownMenuItem(
                  value: categoryCodes[c],
                  child: Text(categoryLabels[c]!.fr),
                ),
            ],
            onChanged: (v) {
              f.category = v;
              onChanged();
            },
          ),
      ],
    );
  }
}

String categoryName(Object? code) =>
    categoryLabels.entries
        .where((e) => categoryCodes[e.key] == code)
        .map((e) => e.value.fr)
        .firstOrNull ??
    '$code';

class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  /// Toucher la case ouvre la liste correspondante (remarque 44).
  final VoidCallback? onTap;
  const StatTile(
    this.label,
    this.value, {
    super.key,
    this.color = AppColors.navy,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 165,
    child: Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  // Montants toujours lisibles : jamais en orange.
                  color: color == AppColors.orange ? AppColors.navy : color,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (onTap != null)
                const Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: AppColors.muted,
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

String money(int v) => formatPrice(v);
