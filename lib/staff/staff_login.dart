import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../l10n.dart';
import '../theme.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Connexion par e-mail et mot de passe pour la direction et les equipes
/// A, B, C, D. Les comptes sont crees dans la console Firebase ; aucun mot
/// de passe n'est ecrit dans le code.
class StaffLoginScreen extends StatefulWidget {
  const StaffLoginScreen({super.key});

  @override
  State<StaffLoginScreen> createState() => _StaffLoginScreenState();
}

class _StaffLoginScreenState extends State<StaffLoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final state = AppScope.read(context);
    final bad = tr(context, 'badLogin');
    final noRole = pick(context,
        "Ce compte n'est rattaché ni à la direction ni à une équipe.",
        'هذا الحساب غير مرتبط بالإدارة أو بفريق.');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _email.text.trim(), password: _password.text);
      await state.refresh();
      if (state.role != Role.team && state.role != Role.direction) {
        await claimTeamInvitation(cred.user);
        await state.refresh();
      }
    } on FirebaseException {
      setState(() {
        _busy = false;
        _error = bad;
      });
      return;
    }
    if (!mounted) return;
    if (state.role == Role.team || state.role == Role.direction) {
      Navigator.of(context).popUntil((r) => r.isFirst);
    } else {
      await FirebaseAuth.instance.signOut();
      setState(() {
        _busy = false;
        _error = noRole;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(pick(context, 'Équipes et direction', 'الفرق والإدارة'))),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Image.asset('assets/icone.png', height: 90),
          const SizedBox(height: 8),
          const Text('AMANA NADIF',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy)),
          const SizedBox(height: 24),
          TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: InputDecoration(labelText: tr(context, 'email'))),
          const SizedBox(height: 12),
          TextField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(labelText: tr(context, 'password')),
              onSubmitted: (_) => _signIn()),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          const SizedBox(height: 20),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.navy),
            onPressed: _busy ? null : _signIn,
            child: _busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: AppColors.white))
                : Text(tr(context, 'signIn')),
          ),
        ],
      ),
    );
  }
}

/// Premier login d'un compte equipe : si la direction a rattache son e-mail
/// a une equipe (invitationsEquipe/{email}), le compte s'enregistre dans
/// comptesEquipe/{uid}. Les regles Firestore verifient l'e-mail du compte.
Future<void> claimTeamInvitation(User? user) async {
  final email = user?.email?.toLowerCase();
  if (user == null || email == null) return;
  final db = FirebaseFirestore.instance;
  try {
    final inv = await db.doc('invitationsEquipe/$email').get();
    final team = inv.data()?['equipe'];
    if (team is! String) return;
    await db
        .doc('comptesEquipe/${user.uid}')
        .set({'equipe': team, 'email': email});
  } catch (_) {}
}
