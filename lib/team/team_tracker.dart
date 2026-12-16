import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../background.dart';
import '../live_trip.dart';
import '../location.dart';
import '../quartier_detect.dart';
import '../quartiers.dart';

/// Envoi de la position du telephone d'une equipe : positionsEquipes/{equipe}.
/// Utilise par l'appli ouverte et par le service Android permanent (appli
/// fermee, remarque 35). Pour rester dans le forfait gratuit, on n'ecrit
/// que si l'equipe a bouge de plus de 30 m, ou au moins toutes les 5 min.
class PositionSender {
  final String team;
  PositionSender(this.team);

  List<Map<String, dynamic>> _quartiers = const [];
  StreamSubscription? _qSub;
  double? _lat, _lng;
  DateTime? _at;

  static const minMove = 30.0; // metres
  static const maxSilence = Duration(minutes: 5);

  void start() {
    _qSub ??= QuartierService.active().listen(
      (q) => _quartiers = q,
      onError: (_) {},
    );
  }

  void stop() {
    _qSub?.cancel();
    _qSub = null;
  }

  DocumentReference<Map<String, dynamic>> get _ref =>
      FirebaseFirestore.instance.collection('positionsEquipes').doc(team);

  Future<void> send({bool force = false}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return;
      }
      // Plusieurs mesures, on garde la meilleure (1.7.0) : 15 s au plus
      // au premier envoi, 5 s ensuite pour menager la batterie (62f).
      ClientLocation? p;
      await for (final l in preciseLocation(
        max: Duration(seconds: _lat == null || force ? 15 : 5),
        target: 15,
      )) {
        p = l;
      }
      if (p == null) return;
      final exact =
          await Geolocator.getLocationAccuracy() !=
          LocationAccuracyStatus.reduced;
      final now = DateTime.now();
      final moved = _lat == null
          ? double.infinity
          : distanceMeters(_lat!, _lng!, p.latitude, p.longitude);
      if (!force &&
          moved < minMove &&
          _at != null &&
          now.difference(_at!) < maxSilence) {
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final q = matchQuartier(
        lat: p.latitude,
        lng: p.longitude,
        quartiers: _quartiers,
      );
      await _ref.set({
        'lat': p.latitude,
        'lng': p.longitude,
        'precision': (p.accuracy ?? 9999).round(),
        'exacte': exact,
        'quartier': q?.nom,
        'distanceQuartier': q?.distance?.round(),
        'agent': prefs.getString('agentNom'),
        'enLigne': true,
        'simulee': p.mocked,
        'le': FieldValue.serverTimestamp(),
      });
      _lat = p.latitude;
      _lng = p.longitude;
      _at = now;
    } catch (_) {
      // Pas de position ou pas de reseau : on reessaiera au prochain tour.
    }
  }

  Future<void> goOffline() async {
    try {
      await _ref
          .update({'enLigne': false, 'le': FieldValue.serverTimestamp()})
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }
}

/// Dans l'appli ouverte : demande l'autorisation de localisation, puis envoie
/// la position toutes les minutes (si le service permanent ne le fait pas).
class TeamTracker {
  static Timer? _timer;
  static PositionSender? _sender;
  static LiveTrip? _trip;
  static const every = Duration(minutes: 1);

  static void start(String team, String? Function() agent) {
    stop();
    final s = _sender = PositionSender(team)..start();
    _askPermission().then((_) async {
      await s.send(force: true);
      // Suivi en direct : par le service permanent s'il tourne.
      if (_sender == s && !await BackgroundWatch.running) {
        _trip = LiveTrip(team)..start();
      }
    });
    _timer = Timer.periodic(every, (_) async {
      // Le service permanent envoie deja la position : pas de doublon.
      if (await BackgroundWatch.running) return;
      await s.send();
    });
  }

  static Future<void> _askPermission() async {
    try {
      if (await Geolocator.checkPermission() == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
    } catch (_) {}
  }

  /// A la deconnexion : la direction voit l'equipe "hors ligne".
  static Future<void> goOffline() async {
    final s = _sender;
    stop();
    await s?.goOffline();
  }

  static void stop() {
    _timer?.cancel();
    _timer = null;
    _sender?.stop();
    _sender = null;
    _trip?.stop();
    _trip = null;
  }
}
