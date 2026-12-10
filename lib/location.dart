import 'package:geolocator/geolocator.dart';

/// Position du client au moment de la commande.
class ClientLocation {
  final double latitude;
  final double longitude;
  const ClientLocation(this.latitude, this.longitude);

  /// Lien a ouvrir par l'agent pour avoir l'itineraire.
  String get mapsUrl =>
      'https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude';

  @override
  String toString() =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
}

/// Demande l'autorisation puis lit la position GPS.
/// Renvoie null si la localisation est refusee ou desactivee.
Future<ClientLocation?> detectLocation() async {
  if (!await Geolocator.isLocationServiceEnabled()) return null;
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    return null;
  }
  final p = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
  );
  return ClientLocation(p.latitude, p.longitude);
}
