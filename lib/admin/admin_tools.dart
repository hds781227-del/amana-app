import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../finance.dart';
import '../map_view.dart';
import '../quartier_detect.dart';
import '../models.dart';
import '../orders.dart';
import '../staff/common.dart';
import '../theme.dart';
import '../ui.dart';
import 'admin_data.dart';

/// Carte des equipes (14/12) : position du telephone de chaque equipe,
/// toutes ensemble. Carte OpenStreetMap gratuite (pas de cle Google).
/// Ou sont les equipes (1.6.0) : une liste simple d'abord, lisible par
/// un debutant ; la carte reste disponible derriere un bouton.
class TeamMapView extends StatefulWidget {
  const TeamMapView({super.key});

  /// Une equipe est "connectee" si son telephone a envoye sa position il y a
  /// moins de 10 minutes.
  static const online = Duration(minutes: 10);
  static const ndjamena = LatLng(12.1131, 15.0491);
  static const colors = {
    'A': Color(0xFFE65100),
    'B': Color(0xFF1565C0),
    'C': Color(0xFF2E7D32),
    'D': Color(0xFF6A1B9A),
    'AUTO': Color(0xFFC62828),
  };

  @override
  State<TeamMapView> createState() => _TeamMapViewState();
}

/// "à l'instant", "il y a 4 min", "il y a 2 h", "il y a 3 jours".
String sinceText(DateTime? d, DateTime now) {
  if (d == null) return 'jamais';
  final m = now.difference(d).inMinutes;
  if (m < 1) return 'à l\'instant';
  if (m < 60) return 'il y a $m min';
  final h = m ~/ 60;
  if (h < 24) return 'il y a $h h';
  final j = h ~/ 24;
  return 'il y a $j jour${j > 1 ? 's' : ''}';
}

class _TeamMapViewState extends State<TeamMapView> {
  bool _map = false;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('positionsEquipes')
          .snapshots(),
      builder: (context, snap) {
        if (snap.hasError && !snap.hasData) {
          return Center(child: Text('${snap.error}'));
        }
        final now = DateTime.now();
        final byTeam = {
          for (final d in snap.data?.docs ?? const []) d.id: d.data(),
        };
        bool isOnline(Map<String, dynamic>? p) {
          final le = asDate(p?['le']);
          return p != null &&
              p['enLigne'] != false &&
              le != null &&
              now.difference(le) < TeamMapView.online;
        }

        Color color(String t) =>
            isOnline(byTeam[t]) ? TeamMapView.colors[t]! : Colors.grey;
        final points = [
          for (final t in teams)
            if (byTeam[t]?['lat'] is num && byTeam[t]?['lng'] is num)
              (
                t,
                LatLng(
                  (byTeam[t]!['lat'] as num).toDouble(),
                  (byTeam[t]!['lng'] as num).toDouble(),
                ),
              ),
        ];
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            for (final t in teams)
              _teamCard(
                context,
                t,
                byTeam[t],
                color(t),
                isOnline(byTeam[t]),
                now,
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => setState(() => _map = !_map),
              icon: Icon(_map ? Icons.expand_less : Icons.map_outlined),
              label: Text(
                _map
                    ? 'Cacher la carte'
                    : 'Voir toutes les équipes sur une carte',
              ),
            ),
            if (_map)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  height: 360,
                  child: AmanaMap(
                    lat: points.isEmpty
                        ? TeamMapView.ndjamena.latitude
                        : points.first.$2.latitude,
                    lng: points.isEmpty
                        ? TeamMapView.ndjamena.longitude
                        : points.first.$2.longitude,
                    zoom: 12,
                    pins: [
                      for (final (t, p) in points)
                        MapPin(p.latitude, p.longitude, t, color(t)),
                    ],
                  ),
                ),
              ),
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                'Vert ou couleur = téléphone de l\'équipe connecté (position reçue il y a moins de 10 minutes). '
                'Gris = pas de nouvelles : téléphone éteint, sans internet ou localisation coupée.',
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _teamCard(
    BuildContext context,
    String t,
    Map<String, dynamic>? p,
    Color c,
    bool on,
    DateTime now,
  ) {
    final hasPos = p?['lat'] is num && p?['lng'] is num;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: c,
                  child: Text(
                    t,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Équipe $t',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                      Text(
                        on ? '● Connectée' : '● Pas de nouvelles',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: on ? const Color(0xFF2E7D32) : AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (p == null)
              const Text(
                'Aucune position reçue pour le moment.',
                style: TextStyle(fontSize: 16),
              )
            else ...[
              Text(
                quartierText(
                      p['quartier'] as String?,
                      p['distanceQuartier'] as num?,
                    ) ??
                    (p['lat'] is num && p['lng'] is num
                        ? '${(p['lat'] as num).toStringAsFixed(5)}, '
                              '${(p['lng'] as num).toStringAsFixed(5)}'
                        : 'Position inconnue'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
              Text(
                'Vue ${sinceText(asDate(p['le']), now)}'
                '${p['precision'] is num ? ' · précision ± ${p['precision']} m' : ''}'
                '${p['agent'] == null ? '' : '\nAgent : ${p['agent']}'}',
                style: const TextStyle(fontSize: 15),
              ),
              if (p['simulee'] == true)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    '⚠ Position SIMULÉE : une application de fausse position '
                    'GPS est utilisée sur ce téléphone.',
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              if (p['exacte'] == false ||
                  (p['precision'] is num && (p['precision'] as num) > 50))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    p['exacte'] == false
                        ? '⚠ Position approximative : sur le téléphone de l\'équipe, activez « Utiliser la position exacte ».'
                        : '⚠ Position approximative (téléphone à l\'intérieur ou GPS faible).',
                    style: const TextStyle(
                      color: Color(0xFFE65100),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              if (p['quartier'] == null)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Pour voir le quartier, enregistrez le point GPS de chaque quartier (menu Quartiers > « Point GPS = ma position actuelle »).',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                ),
            ],
            if (hasPos) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => openUri(
                    context,
                    Uri.parse(
                      'https://www.google.com/maps/search/?api=1&query=${p!['lat']},${p['lng']}',
                    ),
                  ),
                  icon: const Icon(Icons.place),
                  label: const Text('Voir sur Google Maps'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Remise a zero des donnees d'essai (14/12), reservee a la direction.
class ResetView extends StatefulWidget {
  final AdminData data;
  const ResetView({super.key, required this.data});

  @override
  State<ResetView> createState() => _ResetViewState();
}

class _ResetViewState extends State<ResetView> {
  bool _busy = false;
  String _progress = '';

  Future<void> _reset() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tout effacer ?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Toutes les commandes, devis, paiements, dépenses et positions seront supprimés définitivement. '
              'Les comptes, équipes, agents, quartiers et services sont gardés.\n\n'
              'Pour confirmer, écrivez EFFACER :',
            ),
            TextField(controller: c, autofocus: true),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              minimumSize: const Size(120, 48),
            ),
            onPressed: () =>
                Navigator.pop(ctx, c.text.trim().toUpperCase() == 'EFFACER'),
            child: const Text('Effacer'),
          ),
        ],
      ),
    );
    c.dispose();
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final n = await OrderService.resetTestData(
        progress: (p) => mounted ? setState(() => _progress = p) : null,
      );
      widget.data.restart();
      if (mounted) snack(context, 'Données effacées ($n éléments).');
    } catch (e) {
      if (mounted) snack(context, '$e', error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Données de test',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.navy,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Actuellement : ${d.orders.length} commande(s), '
          '${d.payments.length} paiement(s), ${d.expenses.length} dépense(s).',
        ),
        const SizedBox(height: 16),
        const Text(
          'Pour supprimer un seul élément : ouvrez la commande (bouton « Supprimer »), '
          'ou touchez la corbeille dans Dépenses ou Paiements.',
        ),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
          onPressed: _busy ? null : _reset,
          icon: const Icon(Icons.delete_forever),
          label: const Text('Réinitialiser : tout effacer'),
        ),
        if (_busy)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const CircularProgressIndicator(),
                const SizedBox(width: 16),
                Expanded(child: Text(_progress)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Confirmation avant suppression d'un element.
Future<bool> confirmDelete(BuildContext context, String what) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Supprimer $what ?'),
        content: const Text('Cette suppression est définitive.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              minimumSize: const Size(120, 48),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    ) ==
    true;
