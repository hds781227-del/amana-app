import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../icons.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import '../ui.dart';
import '../motion.dart';
import 'checkout_screen.dart';
import 'total_bar.dart';

class _Room {
  PremisesType type = premisesTypes.first;
  final length = TextEditingController();
  final width = TextEditingController();
  bool? answer;

  double _v(TextEditingController c) =>
      double.tryParse(c.text.replaceAll(',', '.').trim()) ?? 0;
  double get area => rugArea(_v(length), _v(width));
  int get price => premisesPrice(area);
}

/// Nettoyage professionnel des locaux : bureaux, restaurants, salles de
/// conference... Surface x 2 500 FCFA/m². Le montant est une estimation :
/// un technicien verifie sur place, la direction confirme le montant exact.
class PremisesScreen extends StatefulWidget {
  final ClientLocation? location;
  const PremisesScreen({super.key, this.location});

  @override
  State<PremisesScreen> createState() => _PremisesScreenState();
}

class _PremisesScreenState extends State<PremisesScreen> {
  final _rooms = <_Room>[_Room()];

  @override
  void dispose() {
    for (final r in _rooms) {
      r.length.dispose();
      r.width.dispose();
    }
    super.dispose();
  }

  List<OrderLine> get _lines => [
    for (final r in _rooms)
      if (r.area > 0)
        OrderLine(
          'Nettoyage ${r.type.name.fr.toLowerCase()} (${r.length.text.trim()} m × ${r.width.text.trim()} m = ${r.area} m²)',
          1,
          r.price,
          code: 'locaux',
          m2: r.area,
        ),
  ];

  void _next() {
    final lines = _lines;
    if (lines.isEmpty) return needSelection(context);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          category: Category.nadif,
          service: 'Nettoyage professionnel des locaux',
          lines: lines,
          quote: true,
          estimate: true,
          details: {
            'locaux': [
              for (final r in _rooms)
                if (r.area > 0)
                  {
                    'type': r.type.name.fr,
                    'longueur': r.length.text.trim(),
                    'largeur': r.width.text.trim(),
                    'surface': r.area,
                    if (r.type.question != null)
                      r.type.question!.fr: r.answer == null
                          ? 'non précisé'
                          : (r.answer! ? 'oui' : 'non'),
                  },
            ],
          },
          location: widget.location,
        ),
      ),
    );
  }

  Widget _card(_Room r, int index) {
    InputDecoration dec(String l) =>
        InputDecoration(isDense: true, labelText: l, suffixText: 'm');
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ServiceIcon.of(r.type.id, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButton<PremisesType>(
                    value: r.type,
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    items: [
                      for (final t in premisesTypes)
                        DropdownMenuItem(
                          value: t,
                          child: Row(
                            children: [
                              ServiceIcon.of(t.id, size: 26),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  L(context, t.name),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.navy,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() {
                      r.type = v ?? r.type;
                      r.answer = null;
                    }),
                  ),
                ),
                if (_rooms.length > 1)
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => setState(() => _rooms.removeAt(index)),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: r.length,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: dec(pick(context, 'Longueur', 'الطول')),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('×'),
                  ),
                  Expanded(
                    child: TextField(
                      controller: r.width,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: dec(pick(context, 'Largeur', 'العرض')),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
            ),
            if (r.type.question != null) ...[
              const SizedBox(height: 8),
              Text(L(context, r.type.question!)),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(pick(context, 'Oui', 'نعم')),
                    selected: r.answer == true,
                    onSelected: (_) => setState(() => r.answer = true),
                  ),
                  ChoiceChip(
                    label: Text(pick(context, 'Non', 'لا')),
                    selected: r.answer == false,
                    onSelected: (_) => setState(() => r.answer = false),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Text(
              r.area > 0
                  ? '${pick(context, 'Surface', 'المساحة')} : ${r.area} m² × ${formatPrice(premisesPricePerM2)} = ${formatPrice(r.price)}'
                  : pick(
                      context,
                      'Saisissez la longueur et la largeur',
                      'أدخل الطول والعرض',
                    ),
              style: r.area > 0
                  ? priceStyle
                  : const TextStyle(color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = Pricing.of(Category.nadif, _lines).total;
    return Scaffold(
      appBar: AppBar(
        title: Text(pick(context, 'Nettoyage des locaux', 'تنظيف المحلات')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipBanner(
            Clips.cour,
            title: pick(
              context,
              'Avant / après : nos chantiers',
              'قبل / بعد: أعمالنا',
            ),
            height: 160,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              pick(
                context,
                'Tarif : ${formatPrice(premisesPricePerM2)} par m². Le montant affiché est une estimation : un technicien passe vérifier, puis nous vous confirmons le montant exact.',
                'السعر: ${formatPrice(premisesPricePerM2)} للمتر المربع. المبلغ المعروض تقديري: يزور الفني المكان ثم نؤكد لك المبلغ النهائي.',
              ),
            ),
          ),
          for (var i = 0; i < _rooms.length; i++) _card(_rooms[i], i),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: () => setState(() => _rooms.add(_Room())),
              icon: const Icon(Icons.add),
              label: Text(
                pick(context, 'Ajouter un autre local', 'إضافة محل آخر'),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
      bottomNavigationBar: TotalBar(
        caption: pick(context, 'Estimation', 'تقدير'),
        total: total,
        buttonLabel: tr(context, 'next'),
        onPressed: _next,
      ),
    );
  }
}
