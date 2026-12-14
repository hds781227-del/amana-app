import 'package:cloud_firestore/cloud_firestore.dart';

/// Lecture sure d'un champ : null s'il n'existe pas (au lieu de planter,
/// ce que fait `doc['champ']` de Firestore quand le champ manque).
extension SafeField on DocumentSnapshot<Map<String, dynamic>> {
  Object? f(String field) => data()?[field];
}
