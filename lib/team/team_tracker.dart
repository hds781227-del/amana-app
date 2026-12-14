import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

import '../quartier_detect.dart';
import '../quartiers.dart';

/// Position du telephone de l'equipe, envoyee a la direction (14/12) :
/// positionsEquipes/{equipe}. Mise a jour toutes les 3 minutes tant que
/// l'espace equipe est ouvert (gratuit : ecriture Firestore seulement).
class TeamTracker {
  static Timer? _timer;
  static String? _team;
  static String? Function()? _agent;
  static List<Map<String, dynamic>> _quartiers = const [];
  static StreamSubscription? _qSub;
  static const every = Duration(minutes: 3);

  static DocumentReference<Map<String, dynamic>> _ref(String team) =>
      FirebaseFirestore.instance.collection('positionsEquipes').doc(team);

  static void start(String team, String? Function() agent) {
    stop();
    _team = team;
    _agent = agent;
    _qSub = QuartierService.active().listen((q) => _quartiers = q, onError: (_) {});
    _send();
    _timer = Timer.periodic(every, (_) => _send());
  }

  static Future<void> _send() async {
    final team = _team;
    if (team == null) return;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return;
      }
      final p = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 30)));
      final q = matchQuartier(
          lat: p.latitude, lng: p.longitude, quartiers: _quartiers);
      await _ref(team).set({
        'lat': p.latitude,
        'lng': p.longitude,
        'precision': p.accuracy.round(),
        'quartier': q?.nom,
        'agent': _agent?.call(),
        'enLigne': true,
        'le': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Pas de position ou pas de reseau : on reessaiera au prochain tour.
    }
  }

  /// A la deconnexion : la direction voit l'equipe "hors ligne".
  static Future<void> goOffline() async {
    final team = _team;
    stop();
    if (team == null) return;
    try {
      await _ref(team)
          .update({'enLigne': false, 'le': FieldValue.serverTimestamp()})
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  static void stop() {
    _timer?.cancel();
    _timer = null;
    _qSub?.cancel();
    _qSub = null;
  }
}
