import 'catalog.dart';

/// Controle des prix d'une commande (1.6.0) : on recalcule chaque ligne
/// avec le catalogue officiel et on refait les totaux. Si quelque chose ne
/// correspond pas (appli trafiquee, ancien prix, erreur), la direction et
/// l'equipe voient une alerte « Prix à vérifier ».
///
/// Les commandes sur devis et les « autres services » crees par la
/// direction (prix dans Firestore) ne sont verifies que sur les totaux.
List<String> priceIssues(Map<String, dynamic> o) {
  final issues = <String>[];
  if (o['surDevis'] == true) return issues;
  final cat = o['categorie'];
  final raw = o['lignes'];
  final lines = raw is List ? raw : const [];
  var sum = 0;
  for (final l in lines) {
    if (l is! Map) {
      issues.add('Ligne illisible');
      continue;
    }
    final label = '${l['libelle'] ?? ''}';
    final qty = (l['quantite'] as num?)?.toInt() ?? 0;
    final unit = (l['prixUnitaire'] as num?)?.toInt() ?? -1;
    if (qty <= 0 || unit < 0) {
      issues.add('$label : quantité ou prix invalide');
      continue;
    }
    sum += qty * unit;
    final expected = expectedUnitPrice('$cat', label);
    if (expected != null && expected != unit) {
      issues.add('$label : $unit FCFA au lieu de $expected FCFA');
    }
  }
  int n(String k) => (o[k] as num?)?.toInt() ?? 0;
  if (n('sousTotal') != sum) {
    issues.add('Sous-total ${n('sousTotal')} FCFA au lieu de $sum FCFA');
  }
  final pct = cat == 'auto' ? autoDiscountPercent(lines.length) : 0;
  if (n('reductionPct') != pct) {
    issues.add('Réduction ${n('reductionPct')} % au lieu de $pct %');
  }
  final disc = discountAmount(sum, pct);
  if (n('reduction') != disc || n('total') != sum - disc) {
    issues.add('Total ${n('total')} FCFA au lieu de ${sum - disc} FCFA');
  }
  return issues;
}

final _area = RegExp(r'=\s*([0-9]+(?:[.,][0-9]+)?)\s*m²\)?\s*$');

/// Prix unitaire attendu d'apres le libelle, ou null si inconnu.
int? expectedUnitPrice(String category, String label) {
  // Surfaces (tapis, moquettes, locaux) : prix au m² × surface.
  final m = _area.firstMatch(label);
  if (m != null) {
    final m2 = double.tryParse(m.group(1)!.replaceAll(',', '.'));
    if (m2 == null) return null;
    for (final r in rugServices) {
      if (label.startsWith(r.name.fr)) return areaPrice(r, m2);
    }
    if (label.startsWith('Nettoyage ')) return premisesPrice(m2);
    return null;
  }
  switch (category) {
    case 'nadif':
      for (final s in nadifUnitServices) {
        if (label == s.name.fr || label.startsWith('${s.name.fr} – ')) {
          return s.price;
        }
      }
    case 'auto':
      for (final s in autoServices) {
        for (var v = 0; v < vehicleCategories.length; v++) {
          if (label == '${s.name.fr} (${vehicleCategories[v].fr})') {
            return s.prices[v];
          }
        }
      }
    case 'gps':
    case 'autres':
      for (final s in gpsServices) {
        if (label == s.name.fr) return s.price;
      }
  }
  return null;
}
