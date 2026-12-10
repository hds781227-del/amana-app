import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import 'done_screen.dart';

/// Nettoyage de chantier : demande de devis (aucun prix avant la visite).
class ChantierScreen extends StatefulWidget {
  final ClientLocation? location;
  const ChantierScreen({super.key, this.location});

  @override
  State<ChantierScreen> createState() => _ChantierScreenState();
}

class _ChantierScreenState extends State<ChantierScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _desc = TextEditingController();
  String _type = 'Après construction';

  static const _types = [
    ('Après construction', 'بعد البناء'),
    ('Après rénovation', 'بعد الترميم'),
    ('Maison ou bâtiment', 'منزل أو مبنى'),
    ('Bureaux et locaux', 'مكاتب ومحلات'),
  ];

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _desc.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    // TODO(firebase): enregistrer la demande de devis dans Firestore
    // avec _type, _name, _phone, _desc et widget.location.
    Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => DoneScreen(
            title: tr(context, 'quoteSent'),
            body: tr(context, 'quoteSentBody'))));
  }

  @override
  Widget build(BuildContext context) {
    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? tr(context, 'required') : null;
    return Scaffold(
      appBar: AppBar(
          title: Text(pick(context, 'Nettoyage de chantier', 'تنظيف الورشات'))),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(tr(context, 'quoteIntro'),
                style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (fr, ar) in _types)
                  ChoiceChip(
                    label: Text(pick(context, fr, ar)),
                    selected: _type == fr,
                    onSelected: (_) => setState(() => _type = fr),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
                controller: _name,
                validator: required,
                decoration: InputDecoration(labelText: tr(context, 'name'))),
            const SizedBox(height: 12),
            TextFormField(
                controller: _phone,
                validator: required,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: tr(context, 'phone'))),
            const SizedBox(height: 12),
            TextFormField(
                controller: _desc,
                maxLines: 4,
                decoration:
                    InputDecoration(labelText: tr(context, 'description'))),
            if (widget.location != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                    '${tr(context, 'yourPosition')} : ${widget.location}',
                    style: const TextStyle(color: AppColors.muted)),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ElevatedButton(
              onPressed: _submit, child: Text(tr(context, 'requestQuote'))),
        ),
      ),
    );
  }
}
