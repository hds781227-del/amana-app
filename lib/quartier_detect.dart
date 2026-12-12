import 'dart:math';

import 'package:geocoding/geocoding.dart';

import 'location.dart';

/// Quartier detecte a partir de la position GPS du telephone.
class DetectedQuartier {
  /// Document quartiers/{id} correspondant, si on l'a reconnu.
  final String? id;
  final String nom;
  const DetectedQuartier(this.id, this.nom);
}

/// Nom simplifie pour comparer : minuscules, sans accents ni tirets.
String normalizeName(String s) {
  const from = 'àâäáãéèêëíìîïóòôöõúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  var out = s.toLowerCase();
  for (var i = 0; i < from.length; i++) {
    out = out.replaceAll(from[i], to[i]);
  }
  return out.replaceAll(RegExp(r"[^a-z0-9]"), '');
}

/// Distance en metres entre deux points GPS.
double distanceMeters(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  double rad(double d) => d * pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a = sin(dLat / 2) * sin(dLat / 2) +
      cos(rad(lat1)) * cos(rad(lat2)) * sin(dLng / 2) * sin(dLng / 2);
  return 2 * r * asin(sqrt(a));
}

/// Rayon au-dela duquel le point d'un quartier n'est plus considere.
const quartierRadiusMeters = 2500.0;

/// 1) Quartier dont le point GPS (enregistre par la direction) est le plus
///    proche, a moins de 2,5 km.
/// 2) Sinon, noms renvoyes par le service de localisation du telephone,
///    compares a la liste des quartiers.
DetectedQuartier? matchQuartier({
  required double lat,
  required double lng,
  required List<Map<String, dynamic>> quartiers,
  List<String> placeNames = const [],
}) {
  Map<String, dynamic>? best;
  var bestD = double.infinity;
  for (final q in quartiers) {
    final p = q['position'];
    if (p is! Map || p['lat'] is! num || p['lng'] is! num) continue;
    final d = distanceMeters(
        lat, lng, (p['lat'] as num).toDouble(), (p['lng'] as num).toDouble());
    if (d < bestD) {
      bestD = d;
      best = q;
    }
  }
  if (best != null && bestD <= quartierRadiusMeters) {
    return DetectedQuartier(best['id'] as String?, '${best['nom']}');
  }
  for (final name in placeNames) {
    final n = normalizeName(name);
    if (n.length < 3) continue;
    for (final q in quartiers) {
      final qn = normalizeName('${q['nom']}');
      if (qn.isEmpty) continue;
      if (qn == n || n.contains(qn) || qn.contains(n)) {
        return DetectedQuartier(q['id'] as String?, '${q['nom']}');
      }
    }
  }
  return null;
}

/// Detection complete (service de localisation gratuit du telephone).
Future<DetectedQuartier?> detectQuartier(
    ClientLocation loc, List<Map<String, dynamic>> quartiers) async {
  final names = <String>[];
  try {
    final marks =
        await Geocoding().placemarkFromCoordinates(loc.latitude, loc.longitude);
    for (final m in marks) {
      for (final v in [m.subLocality, m.name, m.thoroughfare, m.locality]) {
        if (v != null && v.trim().isNotEmpty) names.add(v.trim());
      }
    }
  } catch (_) {}
  return matchQuartier(
      lat: loc.latitude,
      lng: loc.longitude,
      quartiers: quartiers,
      placeNames: names);
}
