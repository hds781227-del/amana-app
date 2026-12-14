import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../finance.dart';
import '../models.dart';
import '../orders.dart';
import '../staff/common.dart';
import '../theme.dart';
import '../ui.dart';
import 'admin_data.dart';

/// Carte des equipes (14/12) : position du telephone de chaque equipe,
/// toutes ensemble. Carte OpenStreetMap gratuite (pas de cle Google).
class TeamMapView extends StatelessWidget {
  const TeamMapView({super.key});

  /// Une equipe est "connectee" si son telephone a envoye sa position il y a
  /// moins de 10 minutes (envoi toutes les 3 minutes).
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
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream:
          FirebaseFirestore.instance.collection('positionsEquipes').snapshots(),
      builder: (context, snap) {
        if (snap.hasError && !snap.hasData) {
          return Center(child: Text('${snap.error}'));
        }
        final now = DateTime.now();
        final byTeam = {
          for (final d in snap.data?.docs ?? const []) d.id: d.data()
        };
        bool isOnline(Map<String, dynamic>? p) {
          final le = asDate(p?['le']);
          return p != null &&
              p['enLigne'] != false &&
              le != null &&
              now.difference(le) < online;
        }

        final points = [
          for (final t in teams)
            if (byTeam[t]?['lat'] is num && byTeam[t]?['lng'] is num)
              (t, LatLng((byTeam[t]!['lat'] as num).toDouble(),
                  (byTeam[t]!['lng'] as num).toDouble()))
        ];
        return Column(children: [
          SizedBox(
            height: 360,
            child: FlutterMap(
              options: MapOptions(
                initialCenter: points.isEmpty ? ndjamena : points.first.$2,
                initialZoom: 12,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.tappaulamana.amanaApp',
                ),
                MarkerLayer(markers: [
                  for (final (t, p) in points)
                    Marker(
                      point: p,
                      width: 64,
                      height: 64,
                      child: Column(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                              color: isOnline(byTeam[t])
                                  ? colors[t]
                                  : Colors.grey,
                              borderRadius: BorderRadius.circular(10)),
                          child: Text(t,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900)),
                        ),
                        Icon(Icons.location_on,
                            size: 34,
                            color:
                                isOnline(byTeam[t]) ? colors[t] : Colors.grey),
                      ]),
                    ),
                ]),
                SimpleAttributionLayer(
                    builder: (_) => const Text('© OpenStreetMap contributors',
                        style: TextStyle(fontSize: 11))),
              ],
            ),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.all(12), children: [
              for (final t in teams)
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          isOnline(byTeam[t]) ? colors[t] : Colors.grey,
                      child: Text(t,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12)),
                    ),
                    title: Text(
                        'Équipe $t · ${isOnline(byTeam[t]) ? 'connectée' : 'non connectée'}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(byTeam[t] == null
                        ? 'Aucune position reçue'
                        : '${byTeam[t]!['quartier'] ?? 'Quartier inconnu'}'
                            '${byTeam[t]!['agent'] == null ? '' : ' · ${byTeam[t]!['agent']}'}'
                            ' · vue le ${formatDateTime(context, byTeam[t]!['le'])}'),
                    trailing: byTeam[t]?['lat'] == null
                        ? null
                        : IconButton(
                            tooltip: 'Ouvrir dans Google Maps',
                            icon: const Icon(Icons.map, color: AppColors.navy),
                            onPressed: () => openUri(
                                context,
                                Uri.parse(
                                    'https://www.google.com/maps/search/?api=1&query=${byTeam[t]!['lat']},${byTeam[t]!['lng']}'))),
                  ),
                ),
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                    'Position en temps réel : envoyée chaque minute quand l\'équipe se déplace (au moins toutes les 5 minutes), même appli fermée, tant que la localisation et les données du téléphone sont activées.',
                    style: TextStyle(color: AppColors.muted)),
              ),
            ]),
          ),
        ]);
      },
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
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text(
              'Toutes les commandes, devis, paiements, dépenses et positions seront supprimés définitivement. '
              'Les comptes, équipes, agents, quartiers et services sont gardés.\n\n'
              'Pour confirmer, écrivez EFFACER :'),
          TextField(controller: c, autofocus: true),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red, minimumSize: const Size(120, 48)),
              onPressed: () =>
                  Navigator.pop(ctx, c.text.trim().toUpperCase() == 'EFFACER'),
              child: const Text('Effacer')),
        ],
      ),
    );
    c.dispose();
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final n = await OrderService.resetTestData(
          progress: (p) => mounted ? setState(() => _progress = p) : null);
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
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Données de test',
          style: TextStyle(
              fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.navy)),
      const SizedBox(height: 8),
      Text('Actuellement : ${d.orders.length} commande(s), '
          '${d.payments.length} paiement(s), ${d.expenses.length} dépense(s).'),
      const SizedBox(height: 16),
      const Text(
          'Pour supprimer un seul élément : ouvrez la commande (bouton « Supprimer »), '
          'ou touchez la corbeille dans Dépenses ou Paiements.'),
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
          child: Row(children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 16),
            Expanded(child: Text(_progress)),
          ]),
        ),
    ]);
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
              child: const Text('Annuler')),
          ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red, minimumSize: const Size(120, 48)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Supprimer')),
        ],
      ),
    ) ==
    true;
