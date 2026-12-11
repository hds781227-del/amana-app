import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import '../ui.dart';
import 'checkout_screen.dart';
import 'total_bar.dart';

/// AMANA AUTO DETAILING : vehicule, prestations, reduction automatique.
class AutoScreen extends StatefulWidget {
  final ClientLocation? location;
  const AutoScreen({super.key, this.location});

  @override
  State<AutoScreen> createState() => _AutoScreenState();
}

class _AutoScreenState extends State<AutoScreen> {
  int _vehicle = 0;
  final Set<int> _selected = {};

  List<OrderLine> get _lines => [
        for (final i in _selected.toList()..sort())
          OrderLine(
              '${autoServices[i].name.fr} (${vehicleCategories[_vehicle].fr})',
              1,
              autoServices[i].prices[_vehicle]),
      ];

  void _next() {
    if (_selected.isEmpty) return needSelection(context);
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => CheckoutScreen(
            category: Category.auto,
            service: 'AMANA AUTO DETAILING',
            lines: _lines,
            details: {'vehicule': vehicleCategories[_vehicle].fr},
            location: widget.location)));
  }

  @override
  Widget build(BuildContext context) {
    final p = Pricing.of(Category.auto, _lines);
    return Scaffold(
      appBar: AppBar(title: Text(L(context, categoryLabels[Category.auto]!))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(tr(context, 'vehicle'),
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var i = 0; i < vehicleCategories.length; i++)
              ChoiceChip(
                label: Text(L(context, vehicleCategories[i])),
                selected: _vehicle == i,
                selectedColor: AppColors.navy,
                labelStyle: TextStyle(
                    color: _vehicle == i ? AppColors.white : AppColors.navy,
                    fontWeight: FontWeight.w700),
                onSelected: (_) => setState(() => _vehicle = i),
              ),
          ]),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: const Color(0xFFFFF4E8),
                borderRadius: BorderRadius.circular(12)),
            child: Text(pick(
                context,
                'Réduction automatique : 2 prestations −6 %, 3 prestations −10 %, 4 et plus −15 %.',
                'خصم تلقائي: خدمتان −6٪، ثلاث خدمات −10٪، أربع فأكثر −15٪.')),
          ),
          const SizedBox(height: 8),
          Text(tr(context, 'services'),
              style: const TextStyle(fontWeight: FontWeight.w700)),
          for (var i = 0; i < autoServices.length; i++)
            Card(
              margin: const EdgeInsets.only(top: 6),
              child: CheckboxListTile(
                value: _selected.contains(i),
                activeColor: AppColors.orange,
                onChanged: (v) =>
                    setState(() => v! ? _selected.add(i) : _selected.remove(i)),
                title: Text(L(context, autoServices[i].name),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: autoServices[i].description == null
                    ? null
                    : Text(L(context, autoServices[i].description!)),
                secondary: Text(formatPrice(autoServices[i].prices[_vehicle]),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          if (_selected.isNotEmpty) ...[
            sectionTitle(pick(context, 'Récapitulatif', 'الملخص')),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: PricingTable(
                    lines: [for (final l in _lines) l.toMap()],
                    subtotal: p.subtotal,
                    discountPercent: p.discountPercent,
                    discount: p.discount,
                    total: p.total),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: TotalBar(
        caption: p.discountPercent > 0
            ? pick(context, '${_selected.length} prestations · −${p.discountPercent} %',
                '${_selected.length} خدمات · −${p.discountPercent}٪')
            : '${_selected.length} ${tr(context, 'servicesCount')}',
        total: p.total,
        buttonLabel: tr(context, 'next'),
        onPressed: _next,
      ),
    );
  }
}
