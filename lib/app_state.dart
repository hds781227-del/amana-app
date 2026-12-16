import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Profils de l'appli. [guest] : pas encore inscrit ni connecte.
enum Role { loading, guest, client, team, direction }

/// Etat global : langue choisie et profil connecte.
class AppState extends ChangeNotifier {
  static const _langKey = 'langue';
  String? _lang;
  Role role = Role.loading;

  /// Lettre de l'equipe (A, B, C, D) pour un compte equipe.
  String? team;

  /// Compte equipe inscrit seul, pas encore valide par la direction.
  bool teamPending = false;

  /// Fiche du client connecte (clients/{uid}).
  Map<String, dynamic>? client;

  /// Client saisi par la direction pour une commande recue par telephone.
  /// Tant qu'il est rempli, les ecrans de commande travaillent pour lui.
  Map<String, dynamic>? phoneClient;
  StreamSubscription<User?>? _authSub;

  String? get lang => _lang;
  bool get hasChosenLanguage => _lang != null;
  Locale get locale => Locale(_lang ?? 'fr');
  String? get uid => FirebaseAuth.instance.currentUser?.uid;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _lang = prefs.getString(_langKey);
    _authSub = FirebaseAuth.instance.authStateChanges().listen(_resolveRole);
  }

  Future<void> setLanguage(String code) async {
    _lang = code;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_langKey, code);
  }

  /// Le role vient de documents que seule la direction (ou la console
  /// Firebase) peut creer : admins/{uid} et comptesEquipe/{uid}.
  Future<void> _resolveRole(User? user) async {
    team = null;
    client = null;
    teamPending = false;
    if (user == null) {
      role = Role.guest;
      notifyListeners();
      return;
    }
    final db = FirebaseFirestore.instance;
    try {
      if ((await db.doc('admins/${user.uid}').get()).exists) {
        role = Role.direction;
      } else {
        final t = await db.doc('comptesEquipe/${user.uid}').get();
        if (t.exists && t.data()?['enAttente'] == true) {
          // Valide par la direction avant tout acces (audit 16/12).
          teamPending = true;
          role = Role.guest;
        } else if (t.exists) {
          role = Role.team;
          team = t.data()?['equipe'] as String?;
        } else {
          final c = await db.doc('clients/${user.uid}').get();
          client = c.data();
          role = c.exists ? Role.client : Role.guest;
        }
      }
    } catch (_) {
      role = Role.guest;
    }
    notifyListeners();
  }

  Future<void> refresh() => _resolveRole(FirebaseAuth.instance.currentUser);

  Future<void> signOut() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Sans s'abonner aux changements (pour les callbacks).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
