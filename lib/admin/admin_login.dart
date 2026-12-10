import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../theme.dart';
import 'admin_home.dart';

/// Un compte est administrateur si le document admins/{uid} existe.
/// Ce document se cree uniquement depuis la console Firebase.
Future<bool> isAdmin(User user) async {
  final doc = await FirebaseFirestore.instance
      .collection('admins')
      .doc(user.uid)
      .get();
  return doc.exists;
}

/// Ouvre l'espace administration : connexion si besoin, puis les commandes.
Future<void> openAdmin(BuildContext context) async {
  final user = FirebaseAuth.instance.currentUser;
  final ok = user != null && await isAdmin(user).catchError((_) => false);
  if (!context.mounted) return;
  Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ok ? const AdminHomeScreen() : const AdminLoginScreen()));
}

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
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
    final bad = tr(context, 'badLogin');
    final notAdmin = tr(context, 'notAdmin');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _email.text.trim(), password: _password.text);
      if (!await isAdmin(cred.user!)) {
        await FirebaseAuth.instance.signOut();
        setState(() {
          _busy = false;
          _error = notAdmin;
        });
        return;
      }
    } on FirebaseException catch (e) {
      setState(() {
        _busy = false;
        _error = e.code == 'permission-denied' ? notAdmin : bad;
      });
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const AdminHomeScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'admin'))),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Image.asset('assets/logo.png', height: 90),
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
