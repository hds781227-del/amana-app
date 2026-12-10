import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import 'checkout_screen.dart';

/// Commande auto detailing : categorie de vehicule puis prestations.
class AutoScreen extends StatefulWidget {
  final ClientLocation? location;
  const AutoScreen({super.key, this.location});

  @override
  State<AutoScreen> createState() => _AutoScreenState();
}

class _AutoScreenState extends State<AutoScreen> {
  int _category = 0;
  final Set<int> _selected = {};

  int get _total =>
      _selected.fold(0, (sum, i) => sum + autoServices[i].prices[_category]);

  void _next() {
    if (_selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr(context, 'nothingSelected'))));
      return;
    }
    final cat = vehicleCategories[_category].fr;
    final lines = [
      for (final i in _selected.toList()..sort())
        OrderLine('${autoServices[i].name.fr} ($cat)', 1,
            autoServices[i].prices[_category]),
    ];
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => CheckoutScreen(
            service: 'Auto detailing',
            lines: lines,
            location: widget.location)));
  }

  @override
  Widget build(BuildContext context) {
    String? lastGroup;
    return Scaffold(
      appBar: AppBar(title: const Text('Auto detailing')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(tr(context, 'vehicle'),
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < vehicleCategories.length; i++)
                ChoiceChip(
                  label: Text(pick(context, vehicleCategories[i].fr,
                      vehicleCategories[i].ar)),
                  selected: _category == i,
                  selectedColor: AppColors.navy,
                  labelStyle: TextStyle(
                      color: _category == i ? AppColors.white : AppColors.navy,
                      fontWeight: FontWeight.w700),
                  onSelected: (_) => setState(() => _category = i),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(tr(context, 'services'),
              style: const TextStyle(fontWeight: FontWeight.w700)),
          for (var i = 0; i < autoServices.length; i++) ...[
            if (autoServices[i].group.fr != lastGroup)
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Text(
                  pick(context, (lastGroup = autoServices[i].group.fr),
                      autoServices[i].group.ar),
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
            Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: CheckboxListTile(
                value: _selected.contains(i),
                activeColor: AppColors.orange,
                onChanged: (v) => setState(
                    () => v! ? _selected.add(i) : _selected.remove(i)),
                title: Text(pick(context, autoServices[i].name.fr,
                    autoServices[i].name.ar)),
                secondary: Text(formatPrice(autoServices[i].prices[_category]),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: TotalBar(
        caption: '${_selected.length} ${tr(context, 'servicesCount')}',
        total: _total,
        buttonLabel: tr(context, 'next'),
        onPressed: _next,
      ),
    );
  }
}

/// Barre du bas : total + bouton principal.
class TotalBar extends StatelessWidget {
  final String caption;
  final int total;
  final String buttonLabel;
  final VoidCallback onPressed;
  const TotalBar(
      {super.key,
      required this.caption,
      required this.total,
      required this.buttonLabel,
      required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: const BoxDecoration(
            color: AppColors.white,
            border: Border(top: BorderSide(color: AppColors.border))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                    child: Text(caption,
                        style: const TextStyle(color: AppColors.muted))),
                Text(formatPrice(total),
                    style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy)),
              ],
            ),
            const SizedBox(height: 10),
            ElevatedButton(onPressed: onPressed, child: Text(buttonLabel)),
          ],
        ),
      ),
    );
  }
}
