import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../catalog.dart';
import '../icons.dart';
import '../models.dart';
import '../quartiers.dart';
import '../screens/auto_screen.dart';
import '../screens/gps_screen.dart';
import '../screens/nadif_screen.dart';
import '../screens/other_services_screen.dart';
import '../theme.dart';
import '../ui.dart';

/// Commande recue par telephone : la direction saisit le client, puis
/// choisit les prestations avec les memes ecrans, tarifs et calculs que
/// le client. La commande arrive ensuite chez les equipes (commande libre).
class PhoneOrderScreen extends StatefulWidget {
  const PhoneOrderScreen({super.key});

  @override
  State<PhoneOrderScreen> createState() => _PhoneOrderScreenState();
}

class _PhoneOrderScreenState extends State<PhoneOrderScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _quartierId;
  String _quartier = '';
  late final AppState _state;

  @override
  void initState() {
    super.initState();
    _state = AppScope.read(context);
  }

  @override
  void dispose() {
    _state.phoneClient = null;
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _open(Widget screen) {
    if (!_form.currentState!.validate()) return;
    _state.phoneClient = {
      'nom': _name.text.trim(),
      'telephone': _phone.text.trim(),
      'quartier': _quartier,
      'quartierId': _quartierId,
      'ville': defaultCity,
    };
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    Widget cat(Category c, IconData icon, Widget screen) => Card(
      child: ListTile(
        leading: ServiceIcon(categoryIcons[c]!),
        title: Text(
          categoryLabels[c]!.fr,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.navy,
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _open(screen),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Commande par téléphone')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'La commande sera enregistrée au nom de ce client. Elle apparaîtra ensuite chez toutes les équipes '
              '(commande libre), ou vous pourrez l\'affecter à une équipe depuis la liste des commandes.',
              style: TextStyle(color: AppColors.muted),
            ),
            sectionTitle('Client'),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nom complet'),
              validator: (v) =>
                  (v ?? '').trim().length < 3 ? 'Nom obligatoire' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Téléphone',
                prefixText: '+235 ',
              ),
              validator: (v) =>
                  (v ?? '').replaceAll(RegExp(r'\D'), '').length < 8
                  ? 'Numéro incomplet'
                  : null,
            ),
            const SizedBox(height: 10),
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: QuartierService.active(),
              builder: (context, snap) {
                final list = snap.data ?? const [];
                return DropdownButtonFormField<String>(
                  initialValue: _quartierId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Quartier'),
                  items: [
                    for (final q in list)
                      DropdownMenuItem(
                        value: q['id'] as String,
                        child: Text('${q['nom']}'),
                      ),
                  ],
                  validator: (_) =>
                      _quartier.isEmpty ? 'Quartier obligatoire' : null,
                  onChanged: (v) => setState(() {
                    _quartierId = v;
                    _quartier =
                        '${list.firstWhere((q) => q['id'] == v)['nom']}';
                  }),
                );
              },
            ),
            sectionTitle('Prestations'),
            cat(Category.nadif, Icons.weekend, const NadifScreen()),
            cat(Category.auto, Icons.directions_car, const AutoScreen()),
            cat(Category.gps, Icons.gps_fixed, const GpsScreen()),
            cat(
              Category.autres,
              Icons.design_services,
              const OtherServicesScreen(),
            ),
            const SizedBox(height: 8),
            const Text(
              'Sans position GPS, l\'adresse et un repère seront demandés à l\'étape suivante.',
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
