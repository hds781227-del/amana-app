import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'models.dart';

/// Coordonnees de l'entreprise, modifiables par la direction a tout moment
/// (remarque 72, 18/12 : l'entreprise a demenage 2 fois en un an).
/// Document reglages/entreprise ; valeurs de depart si rien n'est enregistre.
class CompanyInfo {
  final String address;
  final String mapsUrl;
  final List<String> phones;
  final String tiktok;
  const CompanyInfo({
    required this.address,
    required this.mapsUrl,
    required this.phones,
    required this.tiktok,
  });

  static const defaults = CompanyInfo(
    address: 'Sabangali, Avenue CEMAC, N\'Djamena',
    mapsUrl: 'https://maps.app.goo.gl/tXL3qBs35G2J9cr98',
    phones: companyPhones,
    tiktok: 'https://www.tiktok.com/@tappaulamana',
  );

  static DocumentReference<Map<String, dynamic>> get doc =>
      FirebaseFirestore.instance.doc('reglages/entreprise');

  factory CompanyInfo.fromMap(Map<String, dynamic>? m) {
    String text(String k, String fallback) {
      final v = m?[k];
      return v is String && v.trim().isNotEmpty ? v.trim() : fallback;
    }

    final phones = [
      for (final p in (m?['telephones'] as List?) ?? const [])
        if (p is String && p.trim().isNotEmpty) p.trim(),
    ];
    return CompanyInfo(
      address: text('adresse', defaults.address),
      mapsUrl: text('carte', defaults.mapsUrl),
      phones: phones.isEmpty ? defaults.phones : phones,
      tiktok: text('tiktok', defaults.tiktok),
    );
  }

  Map<String, dynamic> toMap() => {
    'adresse': address,
    'carte': mapsUrl,
    'telephones': phones,
    'tiktok': tiktok,
    'majLe': FieldValue.serverTimestamp(),
  };

  static CompanyInfo _last = defaults;

  /// Dernieres coordonnees connues (pour les boutons hors d'un ecran).
  static CompanyInfo get current => _last;

  static Stream<CompanyInfo> watch() => doc
      .snapshots()
      .map((s) {
        return _last = CompanyInfo.fromMap(s.data());
      })
      .handleError((_) {});
}

/// Construit un widget avec les coordonnees a jour.
class CompanyBuilder extends StatelessWidget {
  final Widget Function(BuildContext, CompanyInfo) builder;
  const CompanyBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) => StreamBuilder<CompanyInfo>(
    stream: CompanyInfo.watch(),
    initialData: CompanyInfo.current,
    builder: (context, snap) =>
        builder(context, snap.data ?? CompanyInfo.current),
  );
}

/// Un numero de telephone valide (Tchad : 8 chiffres, +235 ajoute).
String? normalizePhone(String raw) {
  final d = raw.replaceAll(RegExp(r'\D'), '');
  if (d.length == 8) return '+235$d';
  if (d.length == 11 && d.startsWith('235')) return '+$d';
  return null;
}
