import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart' show TextInput;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  bool _remember = true;
  bool _showPassword = false;
  String? _error;

  /// Seul l'identifiant (e-mail) est retenu par l'appli. Le mot de passe
  /// peut etre enregistre par le gestionnaire de mots de passe du telephone
  /// (Google), jamais par l'appli ni dans le code.
  static const _emailKey = 'identifiantEquipe';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final e = p.getString(_emailKey);
      if (e != null && mounted && _email.text.isEmpty) {
        setState(() => _email.text = e);
      }
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final state = AppScope.read(context);
    final bad = tr(context, 'badLogin');
    final pendingText = pick(
      context,
      'Compte enregistré. La direction doit maintenant le valider '
          '(Équipes > Comptes reconnus), puis reconnectez-vous.',
      'تم تسجيل الحساب. يجب على الإدارة الآن تأكيده، ثم أعد تسجيل الدخول.',
    );
    final noRole = pick(
      context,
      "Ce compte n'est rattaché ni à la direction ni à une équipe.",
      'هذا الحساب غير مرتبط بالإدارة أو بفريق.',
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      await state.refresh();
      if (state.role != Role.team &&
          state.role != Role.direction &&
          !state.teamPending) {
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
      final p = await SharedPreferences.getInstance();
      if (_remember) {
        await p.setString(_emailKey, _email.text.trim());
        TextInput.finishAutofillContext();
      } else {
        await p.remove(_emailKey);
        TextInput.finishAutofillContext(shouldSave: false);
      }
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
    } else {
      final pending = state.teamPending;
      await FirebaseAuth.instance.signOut();
      setState(() {
        _busy = false;
        _error = pending ? pendingText : noRole;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(pick(context, 'Équipes et direction', 'الفرق والإدارة')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Image.asset('assets/icone.png', height: 90),
          const SizedBox(height: 8),
          const Text(
            'AMANA NADIF',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 24),
          AutofillGroup(
            child: Column(
              children: [
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  autofillHints: const [
                    AutofillHints.email,
                    AutofillHints.username,
                  ],
                  style: const TextStyle(fontSize: 18),
                  decoration: InputDecoration(labelText: tr(context, 'email')),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _password,
                  obscureText: !_showPassword,
                  autofillHints: const [AutofillHints.password],
                  style: const TextStyle(fontSize: 18),
                  decoration: InputDecoration(
                    labelText: tr(context, 'password'),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _showPassword ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () =>
                          setState(() => _showPassword = !_showPassword),
                    ),
                  ),
                  onSubmitted: (_) => _signIn(),
                ),
              ],
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _remember,
            onChanged: (v) => setState(() => _remember = v ?? true),
            title: Text(
              pick(context, 'Se souvenir de mon identifiant', 'تذكر معرّفي'),
            ),
            subtitle: Text(
              pick(
                context,
                'Le téléphone peut aussi proposer d\'enregistrer le mot de passe.',
                'يمكن للهاتف أيضًا حفظ كلمة المرور.',
              ),
            ),
          ),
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
                      strokeWidth: 2.5,
                      color: AppColors.white,
                    ),
                  )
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
    await db.doc('comptesEquipe/${user.uid}').set({
      'equipe': team,
      'email': email,
      // La direction valide ce compte dans Equipes > Comptes reconnus.
      'enAttente': true,
    });
  } catch (_) {}
}
