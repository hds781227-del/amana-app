import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import '../ui.dart';
import 'checkout_screen.dart';
import 'quote_screen.dart';
import 'total_bar.dart';

/// AMANA NADIF : canapes, salle a manger, matelas, tapis au m2,
/// et nettoyage apres chantier sur devis.
class NadifScreen extends StatefulWidget {
  final ClientLocation? location;
  const NadifScreen({super.key, this.location});

  @override
  State<NadifScreen> createState() => _NadifScreenState();
}

class _NadifScreenState extends State<NadifScreen> {
  final List<int> _qty = List.filled(nadifUnitServices.length, 0);
  final _m2 = [TextEditingController(), TextEditingController()];

  double _area(int i) =>
      double.tryParse(_m2[i].text.replaceAll(',', '.')) ?? 0;

  List<OrderLine> get _lines => [
        for (var i = 0; i < nadifUnitServices.length; i++)
          if (_qty[i] > 0)
            OrderLine(nadifUnitServices[i].name.fr, _qty[i],
                nadifUnitServices[i].price),
        for (var i = 0; i < rugServices.length; i++)
          if (_area(i) > 0)
            OrderLine('${rugServices[i].name.fr} (${_area(i)} m²)', 1,
                areaPrice(rugServices[i], _area(i))),
      ];

  @override
  void dispose() {
    for (final c in _m2) {
      c.dispose();
    }
    super.dispose();
  }

  void _next() {
    final lines = _lines;
    if (lines.isEmpty) return needSelection(context);
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => CheckoutScreen(
            category: Category.nadif,
            service: 'AMANA NADIF',
            lines: lines,
            location: widget.location)));
  }

  @override
  Widget build(BuildContext context) {
    final pricing = Pricing.of(Category.nadif, _lines);
    return Scaffold(
      appBar: AppBar(title: Text(L(context, categoryLabels[Category.nadif]!))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (var i = 0; i < nadifUnitServices.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(L(context, nadifUnitServices[i].name),
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy)),
                        Text(formatPrice(nadifUnitServices[i].price),
                            style: const TextStyle(color: AppColors.muted)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: _qty[i] == 0 ? null : () => setState(() => _qty[i]--),
                  ),
                  Text('${_qty[i]}',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                  IconButton(
                    icon: const Icon(Icons.add_circle, color: AppColors.orange),
                    onPressed: () => setState(() => _qty[i]++),
                  ),
                ]),
              ),
            ),
          sectionTitle(tr(context, 'rugs')),
          for (var i = 0; i < rugServices.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(L(context, rugServices[i].name),
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy)),
                        Text(
                            '${formatPrice(rugServices[i].pricePerM2)} ${tr(context, 'perM2')}',
                            style: const TextStyle(color: AppColors.muted)),
                        if (_area(i) > 0)
                          Text(formatPrice(areaPrice(rugServices[i], _area(i))),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.orange)),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 110,
                    child: TextField(
                      controller: _m2[i],
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                          labelText: pick(context, 'Surface', 'المساحة'),
                          suffixText: 'm²'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ]),
              ),
            ),
          sectionTitle(pick(context, 'Sur devis', 'حسب عرض السعر')),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(12),
              leading: const Icon(Icons.home_work_outlined,
                  color: AppColors.orange, size: 32),
              title: Text(
                  pick(context, 'Nettoyage après chantier – maison et villa',
                      'التنظيف بعد البناء – منزل وفيلا'),
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: AppColors.navy)),
              subtitle: Text(pick(
                  context,
                  'Carreaux, fenêtres, chambres, salons et autres espaces. Visite d\'évaluation puis devis.',
                  'البلاط والنوافذ والغرف والصالونات ومساحات أخرى. زيارة تقييم ثم عرض سعر.')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => QuoteScreen.chantier(location: widget.location))),
            ),
          ),
        ],
      ),
      bottomNavigationBar: TotalBar(
        caption: L(context, categoryLabels[Category.nadif]!),
        total: pricing.total,
        buttonLabel: tr(context, 'next'),
        onPressed: _next,
      ),
    );
  }
}
