import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../icons.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import '../ui.dart';
import 'loyalty_screen.dart';
import '../motion.dart';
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
        autoServices[i].prices[_vehicle],
        code: autoCode(autoServices[i].id, _vehicle),
      ),
  ];

  void _next() {
    if (_selected.isEmpty) return needSelection(context);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          category: Category.auto,
          service: 'AMANA AUTO DETAILING',
          lines: _lines,
          details: {'vehicule': vehicleCategories[_vehicle].fr},
          location: widget.location,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Pricing.of(Category.auto, _lines);
    return Scaffold(
      appBar: AppBar(title: Text(L(context, categoryLabels[Category.auto]!))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipCarousel(
            height: 170,
            clips: [
              (
                Clips.mousse,
                pick(context, 'Lavage mousse complet', 'غسيل كامل بالرغوة'),
              ),
              (
                Clips.polissage,
                pick(context, 'Polissage brillant', 'تلميع لامع'),
              ),
              (
                Clips.interieurAuto,
                pick(context, 'Intérieur comme neuf', 'داخلية كالجديدة'),
              ),
            ],
          ),
          LoyaltyBanner(location: widget.location),
          const SizedBox(height: 4),
          Text(
            tr(context, 'vehicle'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < vehicleCategories.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _vehicle = i),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _vehicle == i
                              ? const Color(0xFFE8EEF7)
                              : AppColors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _vehicle == i
                                ? AppColors.navy
                                : AppColors.border,
                            width: _vehicle == i ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            ServiceIcon(vehicleIcons[i], size: 40),
                            const SizedBox(height: 6),
                            Text(
                              L(context, vehicleCategories[i]),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4E8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              pick(
                context,
                'Réduction automatique : 3 prestations −6 %, 4 prestations −10 %, 5 et plus −15 %.',
                'خصم تلقائي: 3 خدمات −6٪، 4 خدمات −10٪، 5 فأكثر −15٪.',
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tr(context, 'services'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          for (var i = 0; i < autoServices.length; i++)
            Card(
              margin: const EdgeInsets.only(top: 6),
              child: ListTile(
                contentPadding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                onTap: () => setState(
                  () => _selected.contains(i)
                      ? _selected.remove(i)
                      : _selected.add(i),
                ),
                leading: ServiceIcon.of(autoServices[i].id, size: 40),
                title: Text(
                  L(context, autoServices[i].name),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (autoServices[i].description != null)
                      Text(L(context, autoServices[i].description!)),
                    Text(
                      formatPrice(autoServices[i].prices[_vehicle]),
                      style: priceStyleSmall,
                    ),
                  ],
                ),
                trailing: Checkbox(
                  value: _selected.contains(i),
                  activeColor: AppColors.orange,
                  onChanged: (v) => setState(
                    () => v! ? _selected.add(i) : _selected.remove(i),
                  ),
                ),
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
                  total: p.total,
                ),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: TotalBar(
        caption: p.discountPercent > 0
            ? pick(
                context,
                '${_selected.length} prestations · −${p.discountPercent} %',
                '${_selected.length} خدمات · −${p.discountPercent}٪',
              )
            : '${_selected.length} ${tr(context, 'servicesCount')}',
        total: p.total,
        buttonLabel: tr(context, 'next'),
        onPressed: _next,
      ),
    );
  }
}
