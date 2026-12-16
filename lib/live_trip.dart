import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'map_view.dart';
import 'quartier_detect.dart';
import 'theme.dart';

/// Suivi en direct d'une mission (remarque 59) : pendant le trajet,
/// le telephone de l'equipe ecrit sa position dans suivi/{commande}
/// toutes les ~10 s. Seuls le client de la commande, l'equipe et la
/// direction peuvent la lire (regles Firestore).
const liveStatuses = ['acceptee', 'en_route', 'arrivee'];

CollectionReference<Map<String, dynamic>> get _trips =>
    FirebaseFirestore.instance.collection('suivi');

/// Cote equipe : ecoute ses missions et envoie la position tant qu'une
/// mission est acceptee, en route ou arrivee.
class LiveTrip {
  final String team;
  LiveTrip(this.team);

  static const every = Duration(seconds: 10);

  StreamSubscription? _orders;
  StreamSubscription<Position>? _gps;
  Set<String> _active = {};
  DateTime? _sentAt;

  void start() {
    _orders ??= FirebaseFirestore.instance
        .collection('commandes')
        .where('equipe', isEqualTo: team)
        .snapshots()
        .listen((s) {
          _active = {
            for (final d in s.docs)
              if (liveStatuses.contains(d.data()['statut'])) d.id,
          };
          _follow();
        }, onError: (_) {});
  }

  void _follow() {
    if (_active.isEmpty) {
      _gps?.cancel();
      _gps = null;
      return;
    }
    _gps ??=
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 5,
          ),
        ).listen(
          _send,
          onError: (_) {
            _gps = null;
          },
          cancelOnError: true,
        );
  }

  Future<void> _send(Position p) async {
    final now = DateTime.now();
    if (_sentAt != null && now.difference(_sentAt!) < every) return;
    _sentAt = now;
    for (final id in _active) {
      try {
        await _trips.doc(id).set({
          'lat': p.latitude,
          'lng': p.longitude,
          'precision': p.accuracy.round(),
          'vitesse': p.speed >= 0
              ? double.parse(p.speed.toStringAsFixed(1))
              : 0,
          'equipe': team,
          'le': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }
  }

  void stop() {
    _orders?.cancel();
    _orders = null;
    _gps?.cancel();
    _gps = null;
  }
}

/// Distance et duree estimees, sans service payant : ligne droite x 1,3
/// (les rues tournent), a la vitesse GPS si l'equipe roule, sinon 25 km/h.
({double meters, Duration eta}) tripEstimate(double straight, double? speed) {
  final road = straight * 1.3;
  final v = (speed != null && speed > 2) ? speed : 25 / 3.6;
  return (meters: road, eta: Duration(seconds: (road / v).round()));
}

String distanceText(double m) => m < 1000
    ? '${(m / 10).round() * 10} m'
    : '${(m / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

/// Carte du trajet : l'equipe, le client, la distance et l'heure
/// d'arrivee estimee. Pour le client (sa commande) et la direction.
class LiveTripCard extends StatelessWidget {
  final String orderId;
  final Map<String, dynamic> order;
  const LiveTripCard({super.key, required this.orderId, required this.order});

  @override
  Widget build(BuildContext context) {
    if (!liveStatuses.contains(order['statut'])) {
      return const SizedBox.shrink();
    }
    final client = order['position'] is Map ? order['position'] as Map : null;
    final cLat = (client?['lat'] as num?)?.toDouble();
    final cLng = (client?['lng'] as num?)?.toDouble();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _trips.doc(orderId).snapshots(),
      builder: (context, snap) {
        final t = snap.data?.data();
        final tLat = (t?['lat'] as num?)?.toDouble();
        final tLng = (t?['lng'] as num?)?.toDouble();
        final arrived = order['statut'] == 'arrivee';
        String line;
        if (arrived) {
          line = pick(context, 'L\'équipe est arrivée.', 'وصل الفريق.');
        } else if (tLat == null || tLng == null) {
          line = pick(
            context,
            'Position de l\'équipe bientôt disponible…',
            'موقع الفريق سيظهر قريبًا…',
          );
        } else if (cLat == null || cLng == null) {
          line = pick(context, 'L\'équipe est en chemin.', 'الفريق في الطريق.');
        } else {
          final est = tripEstimate(
            distanceMeters(tLat, tLng, cLat, cLng),
            (t?['vitesse'] as num?)?.toDouble(),
          );
          final at = DateTime.now().add(est.eta);
          final hh =
              '${at.hour.toString().padLeft(2, '0')}h'
              '${at.minute.toString().padLeft(2, '0')}';
          final min = est.eta.inMinutes < 1 ? 1 : est.eta.inMinutes;
          line = pick(
            context,
            'À ${distanceText(est.meters)} · arrivée vers $hh (≈ $min min)',
            'على بعد ${distanceText(est.meters)} · الوصول حوالي $hh (≈ $min د)',
          );
        }
        final pins = [
          if (tLat != null && tLng != null)
            MapPin(
              tLat,
              tLng,
              pick(context, 'Équipe', 'الفريق'),
              AppColors.orange,
            ),
          if (cLat != null && cLng != null)
            MapPin(
              cLat,
              cLng,
              pick(context, 'Client', 'العميل'),
              AppColors.navy,
            ),
        ];
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      arrived ? Icons.where_to_vote : Icons.directions_car,
                      color: AppColors.orange,
                      size: 30,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        line,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                    ),
                  ],
                ),
                if (pins.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      height: 220,
                      child: AmanaMap(
                        key: ValueKey('${pins.length}'),
                        lat: pins.first.lat,
                        lng: pins.first.lng,
                        zoom: 14,
                        pins: pins,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
