import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../l10n.dart';
import '../models.dart';
import '../quartiers.dart';
import '../theme.dart';

/// Inscription du client (ou modification de son profil) :
/// nom complet, telephone et quartier obligatoires. Pas de SMS.
class RegisterScreen extends StatefulWidget {
  final bool edit;
  const RegisterScreen({super.key, this.edit = false});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _other = TextEditingController();
  String? _quartierId;
  String? _quartierNom;
  bool _notListed = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = AppScope.read(context).client;
    if (c != null) {
      _name.text = '${c['nom'] ?? ''}';
      _phone.text = '${c['telephone'] ?? ''}';
      _quartierId = c['quartierId'] as String?;
      _quartierNom = c['quartier'] as String?;
      if (_quartierId == null && (_quartierNom ?? '').isNotEmpty) {
        _notListed = true;
        _other.text = _quartierNom!;
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _other.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final state = AppScope.read(context);
    final failed = tr(context, 'sendError');
    final quartier = _notListed ? _other.text.trim() : _quartierNom!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = FirebaseAuth.instance;
      if (auth.currentUser == null) await auth.signInAnonymously();
      final uid = auth.currentUser!.uid;
      await FirebaseFirestore.instance.doc('clients/$uid').set({
        'nom': _name.text.trim(),
        'telephone': _phone.text.trim(),
        'quartier': quartier,
        'quartierId': _notListed ? null : _quartierId,
        'ville': defaultCity,
        'majLe': FieldValue.serverTimestamp(),
        if (!widget.edit) 'creeLe': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (_notListed) await QuartierService.report(quartier, uid);
      await state.refresh();
    } on FirebaseException catch (e) {
      setState(() {
        _busy = false;
        _error = '$failed (${e.code})';
      });
      return;
    }
    if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? tr(context, 'required') : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.edit
              ? pick(context, 'Mon profil', 'ملفي')
              : pick(context, 'Inscription', 'التسجيل'),
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _name,
              validator: (v) => (v == null || v.trim().split(' ').length < 2)
                  ? pick(
                      context,
                      'Indiquez le nom et le prénom',
                      'أدخل الاسم واللقب',
                    )
                  : null,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: pick(context, 'Nom et prénom', 'الاسم واللقب'),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              validator: (v) =>
                  (v == null || v.replaceAll(RegExp(r'\D'), '').length < 8)
                  ? pick(
                      context,
                      'Numéro de téléphone invalide',
                      'رقم الهاتف غير صالح',
                    )
                  : null,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: tr(context, 'phone'),
                prefixText: '+235 ',
              ),
            ),
            const SizedBox(height: 12),
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: QuartierService.active(),
              builder: (context, snap) {
                final list = snap.data ?? const [];
                final ids = list.map((q) => q['id']).toSet();
                return DropdownButtonFormField<String>(
                  initialValue: ids.contains(_quartierId) ? _quartierId : null,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: pick(
                      context,
                      'Quartier de résidence',
                      'حي السكن',
                    ),
                  ),
                  items: [
                    for (final q in list)
                      DropdownMenuItem(
                        value: q['id'] as String,
                        child: Text('${q['nom']}'),
                      ),
                  ],
                  validator: (v) => (!_notListed && v == null)
                      ? tr(context, 'required')
                      : null,
                  onChanged: _notListed
                      ? null
                      : (v) => setState(() {
                          _quartierId = v;
                          _quartierNom =
                              list.firstWhere((q) => q['id'] == v)['nom']
                                  as String;
                        }),
                );
              },
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _notListed,
              activeColor: AppColors.orange,
              onChanged: (v) => setState(() => _notListed = v ?? false),
              title: Text(
                pick(
                  context,
                  "Mon quartier n'est pas dans la liste",
                  'حيي غير موجود في القائمة',
                ),
              ),
            ),
            if (_notListed)
              TextFormField(
                controller: _other,
                validator: required,
                decoration: InputDecoration(
                  labelText: pick(context, 'Nom de mon quartier', 'اسم حيي'),
                  helperText: pick(
                    context,
                    'Nous le signalons à la direction pour l\'ajouter.',
                    'سنبلغ الإدارة لإضافته.',
                  ),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: AppColors.white,
                      ),
                    )
                  : Text(
                      widget.edit
                          ? pick(context, 'Enregistrer', 'حفظ')
                          : pick(context, 'Créer mon compte', 'إنشاء حسابي'),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
