import 'dart:math';

import 'package:geocoding/geocoding.dart';

import 'location.dart';

/// Quartier detecte a partir de la position GPS du telephone.
class DetectedQuartier {
  /// Document quartiers/{id} correspondant, si on l'a reconnu.
  final String? id;
  final String nom;

  /// Distance (m) au point GPS du quartier, si connu.
  final double? distance;
  const DetectedQuartier(this.id, this.nom, [this.distance]);
}

/// En dessous de cette distance du point du quartier, on dit « à X » ;
/// au-dela, « près de X » (remarque 47).
const insideQuartierMeters = 600.0;

/// Texte du quartier pour la direction : « à Moursal », « près de Moursal
/// (1,1 km) » ou null.
String? quartierText(String? nom, num? distance) {
  // Remarque 61 : le quartier seulement s'il est sur ; sinon l'appli
  // affiche les coordonnees exactes (anciennes positions sans distance
  // comprises).
  if (nom == null || nom.isEmpty || distance == null) return null;
  return distance <= insideQuartierMeters ? 'à $nom' : null;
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

/// Suites de mots consecutifs normalisees : "Quartier Ardep Djoumal" ->
/// {quartier, ardep, djoumal, quartierardep, ardepdjoumal, ...}.
Set<String> _wordRuns(String s) {
  final words = [
    for (final w in s.split(RegExp(r'[\s\-_,./]+')))
      if (normalizeName(w).isNotEmpty) normalizeName(w),
  ];
  return {
    for (var i = 0; i < words.length; i++)
      for (var j = i + 1; j <= words.length; j++) words.sublist(i, j).join(),
  };
}

/// Distance en metres entre deux points GPS.
double distanceMeters(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  double rad(double d) => d * pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a =
      sin(dLat / 2) * sin(dLat / 2) +
      cos(rad(lat1)) * cos(rad(lat2)) * sin(dLng / 2) * sin(dLng / 2);
  return 2 * r * asin(sqrt(a));
}

/// Rayon au-dela duquel le point d'un quartier n'est plus considere.
/// Rayon autour du point GPS d'un quartier (resserre le 14/12 : un
/// quartier faux est pire que pas de quartier).
const quartierRadiusMeters = 1200.0;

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
      lat,
      lng,
      (p['lat'] as num).toDouble(),
      (p['lng'] as num).toDouble(),
    );
    if (d < bestD) {
      bestD = d;
      best = q;
    }
  }
  if (best != null && bestD <= quartierRadiusMeters) {
    return DetectedQuartier(best['id'] as String?, '${best['nom']}', bestD);
  }
  // Nom donne par le service de localisation : seulement s'il nomme
  // clairement un de nos quartiers (plus de correspondance approximative).
  for (final name in placeNames) {
    final n = normalizeName(name);
    if (n.length < 4) continue;
    for (final q in quartiers) {
      final qn = normalizeName('${q['nom']}');
      if (qn.isEmpty) continue;
      // Nom exact, ou mots entiers dans le nom ("Quartier Moursal").
      if (qn == n || (qn.length >= 5 && _wordRuns(name).contains(qn))) {
        return DetectedQuartier(q['id'] as String?, '${q['nom']}');
      }
    }
  }
  return null;
}

/// Detection complete (service de localisation gratuit du telephone).
Future<DetectedQuartier?> detectQuartier(
  ClientLocation loc,
  List<Map<String, dynamic>> quartiers,
) async {
  final names = <String>[];
  try {
    final marks = await Geocoding().placemarkFromCoordinates(
      loc.latitude,
      loc.longitude,
    );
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
    placeNames: names,
  );
}
