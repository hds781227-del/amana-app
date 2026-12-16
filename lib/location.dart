import 'dart:async';
import 'dart:io' show Platform;

import 'package:geolocator/geolocator.dart';

/// Position du client au moment de la commande.
class ClientLocation {
  final double latitude;
  final double longitude;

  /// Precision en metres (rayon), si connue.
  final double? accuracy;

  /// Position venant d'une appli de fausse position (option developpeur).
  final bool mocked;
  const ClientLocation(
    this.latitude,
    this.longitude, [
    this.accuracy,
    this.mocked = false,
  ]);

  /// Lien a ouvrir par l'agent pour avoir l'itineraire.
  String get mapsUrl =>
      'https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude';

  @override
  String toString() =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
}

/// Demande l'autorisation puis lit une position GPS FRAICHE et precise
/// (remarque 39 : ce sont les coordonnees qui comptent, pas le quartier).
/// Plusieurs lectures pendant ~20 s au plus : on garde la plus precise et
/// on s'arrete des qu'elle est a 25 m pres. Null si refusee ou desactivee.
Future<ClientLocation?> detectLocation({bool ask = true}) async {
  if (!await Geolocator.isLocationServiceEnabled()) return null;
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied && ask) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    return null;
  }
  Position? best;
  final end = DateTime.now().add(const Duration(seconds: 20));
  for (var i = 0; i < 4 && DateTime.now().isBefore(end); i++) {
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: end.difference(DateTime.now()),
        ),
      );
      if (best == null || p.accuracy < best.accuracy) best = p;
      if (p.accuracy <= 25) break;
    } catch (_) {
      break;
    }
  }
  if (best == null) return null;
  return ClientLocation(
    best.latitude,
    best.longitude,
    best.accuracy,
    best.isMocked,
  );
}

/// Etat de la recherche de position precise (1.7.0, remarque 41).
enum PositionProblem { none, serviceOff, denied, reduced }

/// Verifie que la localisation est active, autorisee et EXACTE (sur
/// Android 12+, l'utilisateur peut n'autoriser qu'une position
/// approximative, fausse de 1 a 3 km).
Future<PositionProblem> positionProblem({bool ask = true}) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return PositionProblem.serviceOff;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied && ask) {
      p = await Geolocator.requestPermission();
    }
    if (p == LocationPermission.denied ||
        p == LocationPermission.deniedForever) {
      return PositionProblem.denied;
    }
    if (await Geolocator.getLocationAccuracy() ==
        LocationAccuracyStatus.reduced) {
      return PositionProblem.reduced;
    }
  } catch (_) {}
  return PositionProblem.none;
}

/// Ecoute le GPS jusqu'a [max] et donne a chaque fois la MEILLEURE
/// position obtenue. S'arrete des qu'elle est a [target] metres pres.
/// Les positions anciennes (cache) sont ignorees.
Stream<ClientLocation> preciseLocation({
  Duration max = const Duration(seconds: 30),
  double target = 15,
}) async* {
  final settings = Platform.isAndroid
      ? AndroidSettings(
          accuracy: LocationAccuracy.best,
          distanceFilter: 0,
          intervalDuration: const Duration(seconds: 1),
        )
      : const LocationSettings(
          accuracy: LocationAccuracy.best,
          distanceFilter: 0,
        );
  final start = DateTime.now();
  Position? best;
  final positions = Geolocator.getPositionStream(locationSettings: settings)
      .timeout(max, onTimeout: (sink) => sink.close());
  await for (final p in positions) {
    if (start.difference(p.timestamp).inSeconds > 10) continue; // cache
    if (best == null || p.accuracy < best.accuracy) {
      best = p;
      yield ClientLocation(p.latitude, p.longitude, p.accuracy, p.isMocked);
    }
    if (p.accuracy <= target) break;
    if (DateTime.now().difference(start) > max) break;
  }
}

/// Position prise en silence des l'ouverture de l'appli (remarque 57) :
/// le telephone l'affine pendant que le client choisit, rien n'est
/// affiche. Elle part avec la commande, sauf si le client dit que la
/// prestation est ailleurs.
class SilentFix {
  static ClientLocation? _best;
  static DateTime? _at;
  static StreamSubscription<ClientLocation>? _sub;

  /// Lance (ou relance) la recherche ; [ask] : demander l'autorisation.
  static Future<void> start({bool ask = true}) async {
    if (_sub != null) return;
    final problem = await positionProblem(ask: ask);
    if (problem == PositionProblem.denied ||
        problem == PositionProblem.serviceOff) {
      return;
    }
    if (_sub != null) return;
    var first = true;
    _sub =
        preciseLocation(
          max: const Duration(seconds: 90),
          target: 5,
        ).listen(
          (p) {
            // Nouvelle recherche : la position la plus recente compte.
            if (first || _best == null || p.accuracy == null ||
                (_best!.accuracy ?? 9999) >= p.accuracy!) {
              _best = p;
              _at = DateTime.now();
            }
            first = false;
          },
          onDone: () => _sub = null,
          onError: (_) => _sub = null,
          cancelOnError: true,
        );
  }

  /// Meilleure position des 10 dernieres minutes, sinon rien.
  static ClientLocation? get fresh =>
      _at != null && DateTime.now().difference(_at!).inMinutes < 10
      ? _best
      : null;
}
