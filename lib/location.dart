import 'package:geolocator/geolocator.dart';

/// Position du client au moment de la commande.
class ClientLocation {
  final double latitude;
  final double longitude;

  /// Precision en metres (rayon), si connue.
  final double? accuracy;
  const ClientLocation(this.latitude, this.longitude, [this.accuracy]);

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
  return ClientLocation(best.latitude, best.longitude, best.accuracy);
}
