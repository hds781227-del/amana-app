import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../icons.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import '../ui.dart';
import '../motion.dart';
import 'checkout_screen.dart';
import 'premises_screen.dart';
import 'quote_screen.dart';
import 'total_bar.dart';

/// Un tapis : type, longueur et largeur.
class _Rug {
  AreaService type = rugServices.first;
  final length = TextEditingController();
  final width = TextEditingController();

  double _v(TextEditingController c) =>
      double.tryParse(c.text.replaceAll(',', '.').trim()) ?? 0;
  double get area => rugArea(_v(length), _v(width));
  int get price => areaPrice(type, area);
}

/// AMANA NADIF : canapes et matelas choisis dans une liste de tailles,
/// salle a manger, tapis par longueur x largeur, apres chantier sur devis.
class NadifScreen extends StatefulWidget {
  final ClientLocation? location;
  const NadifScreen({super.key, this.location});

  @override
  State<NadifScreen> createState() => _NadifScreenState();
}

class _NadifScreenState extends State<NadifScreen> {
  /// Nombre choisi pour chaque taille de salon / matelas (remarque 50).
  final _qty = <String, int>{};
  final _rugs = <_Rug>[];
  int _dining = 0;
  final _sofaNote = TextEditingController();

  @override
  void dispose() {
    _sofaNote.dispose();
    for (final r in _rugs) {
      r.length.dispose();
      r.width.dispose();
    }
    super.dispose();
  }

  List<OrderLine> get _lines => [
    for (final o in [...sofaSizes, ...mattressSizes])
      if (o.price != null && (_qty[o.id] ?? 0) > 0)
        OrderLine(o.name.fr, _qty[o.id]!, o.price!, code: o.id),
    if (_dining > 0)
      OrderLine(
        diningService.name.fr,
        _dining,
        diningService.price,
        code: diningService.id,
      ),
    for (final r in _rugs)
      if (r.area > 0)
        OrderLine(
          '${r.type.name.fr} (${r.length.text.trim()} m × ${r.width.text.trim()} m = ${r.area} m²)',
          1,
          r.price,
          code: r.type.id,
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
          service: 'AMANA NADIF',
          lines: lines,
          details: {
            if (_sofaNote.text.trim().isNotEmpty)
              'Précisions': _sofaNote.text.trim(),
          },
          location: widget.location,
        ),
      ),
    );
  }

  void _openQuote(SizeOption o) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => QuoteScreen.generic(
        category: Category.nadif,
        service: o.name.fr,
        location: widget.location,
      ),
    ),
  );

  /// Une ligne par taille : nom, prix et compteur − 0 + (remarque 50).
  /// Icone de la ligne : couleur differente par taille, et matelas
  /// dessine du plus petit au plus grand (remarque 52).
  Widget _rowIcon(SizeOption o, String iconId) {
    if (iconId == 'matelas') {
      final i = mattressSizes.indexOf(o);
      final n = mattressSizes.length;
      return ServiceIcon.mattress(
        n <= 1 ? 1 : i / (n - 1),
        size: 40,
        color: rowColors[(i + 2) % rowColors.length],
      );
    }
    final i = sofaSizes.indexOf(o);
    return ServiceIcon.of(
      iconId,
      size: 40,
      color: i < 0 ? null : rowColors[i % rowColors.length],
    );
  }

  Widget _sizeRow(SizeOption o, String iconId) {
    final n = _qty[o.id] ?? 0;
    final chosen = n > 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: chosen ? AppColors.orange : Colors.transparent,
          width: 2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Row(
          children: [
            _rowIcon(o, iconId),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    L(context, o.name),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  if (o.detail != null)
                    Text(
                      L(context, o.detail!),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  Text(
                    o.price == null
                        ? tr(context, 'onQuote')
                        : formatPrice(o.price!),
                    style: priceStyleSmall,
                  ),
                ],
              ),
            ),
            if (o.price == null)
              TextButton(
                onPressed: () => _openQuote(o),
                child: Text(pick(context, 'Demander', 'اطلب')),
              )
            else
              _stepper(n, (v) => setState(() => _qty[o.id] = v), min: 0),
          ],
        ),
      ),
    );
  }

  Widget _stepper(int value, ValueChanged<int> onChanged, {int min = 1}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        icon: const Icon(Icons.remove_circle_outline),
        onPressed: value <= min ? null : () => onChanged(value - 1),
      ),
      Text(
        '$value',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      IconButton(
        icon: const Icon(Icons.add_circle, color: AppColors.orange),
        onPressed: () => onChanged(value + 1),
      ),
    ],
  );

  Widget _rugCard(_Rug r, int index) {
    InputDecoration dec(String l) =>
        InputDecoration(isDense: true, labelText: l, suffixText: 'm');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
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
                  child: DropdownButton<AreaService>(
                    value: r.type,
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    items: [
                      for (final t in rugServices)
                        DropdownMenuItem(
                          value: t,
                          child: Text(
                            '${L(context, t.name)} – ${formatPrice(t.pricePerM2)} ${tr(context, 'perM2')}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                            ),
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => r.type = v ?? r.type),
                  ),
                ),
                IconButton(
                  tooltip: pick(context, 'Retirer', 'إزالة'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => setState(() => _rugs.removeAt(index)),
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
            const SizedBox(height: 8),
            Text(
              r.area > 0
                  ? '${pick(context, 'Surface', 'المساحة')} : ${r.area} m²  ·  ${formatPrice(r.price)}'
                  : pick(
                      context,
                      'Saisissez la longueur et la largeur du tapis',
                      'أدخل طول وعرض السجادة',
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

  Widget _section(String iconId, String title) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Row(
      children: [
        ServiceIcon.of(iconId, size: 30),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _addButton(String label, VoidCallback onTap) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: OutlinedButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.add),
      label: Text(label),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final pricing = Pricing.of(Category.nadif, _lines);
    return Scaffold(
      appBar: AppBar(title: Text(L(context, categoryLabels[Category.nadif]!))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipCarousel(
            height: 170,
            clips: [
              (
                Clips.canape,
                pick(context, 'Salons comme neufs', 'صالونات كالجديدة'),
              ),
              (
                Clips.tapis,
                pick(context, 'Tapis lavés en profondeur', 'سجاد مغسول بعمق'),
              ),
              (Clips.vitres, pick(context, 'Vitres impeccables', 'زجاج نظيف')),
            ],
          ),
          const SizedBox(height: 12),
          _section(
            'canape',
            pick(
              context,
              'Nettoyage des salons (canapés)',
              'تنظيف الصالونات (الكنب)',
            ),
          ),
          for (final o in sofaSizes) _sizeRow(o, 'canape'),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: TextField(
              controller: _sofaNote,
              maxLines: 3,
              maxLength: 300,
              decoration: InputDecoration(
                labelText: pick(
                  context,
                  'Précisions (facultatif)',
                  'تفاصيل (اختياري)',
                ),
                hintText: pick(
                  context,
                  'Ex. : salon en tissu beige, matelas taché…',
                  'مثال: صالون قماش بيج، مرتبة متسخة…',
                ),
                alignLabelWithHint: true,
              ),
            ),
          ),
          _section(
            'matelas',
            pick(context, 'Nettoyage des matelas', 'تنظيف المراتب'),
          ),
          for (final o in mattressSizes) _sizeRow(o, 'matelas'),
          _section('salle', L(context, diningService.name)),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      formatPrice(diningService.price),
                      style: priceStyleSmall,
                    ),
                  ),
                  _stepper(_dining, (v) => setState(() => _dining = v), min: 0),
                ],
              ),
            ),
          ),
          _section(
            'tapisLeger',
            pick(
              context,
              'Nettoyage des tapis et moquettes',
              'تنظيف السجاد والموكيت',
            ),
          ),
          for (var i = 0; i < _rugs.length; i++) _rugCard(_rugs[i], i),
          _addButton(
            _rugs.isEmpty
                ? pick(context, 'Ajouter un tapis', 'إضافة سجادة')
                : pick(context, 'Ajouter un autre tapis', 'إضافة سجادة أخرى'),
            () => setState(() => _rugs.add(_Rug())),
          ),
          _section(
            'locaux',
            pick(
              context,
              'Bureaux, restaurants et autres locaux',
              'المكاتب والمطاعم ومحلات أخرى',
            ),
          ),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(12),
              leading: ServiceIcon.of('locaux'),
              title: Text(
                pick(
                  context,
                  'Nettoyage professionnel des locaux',
                  'التنظيف الاحترافي للمحلات',
                ),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
              subtitle: Text(
                pick(
                  context,
                  'Bureaux, restaurants, salles de conférence, chambres… ${formatPrice(premisesPricePerM2)} / m², estimation puis visite du technicien.',
                  'مكاتب، مطاعم، قاعات مؤتمرات، غرف… ${formatPrice(premisesPricePerM2)} للمتر المربع، تقدير ثم زيارة الفني.',
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PremisesScreen(location: widget.location),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(12),
              leading: ServiceIcon.of('chantier'),
              title: Text(
                pick(
                  context,
                  'Nettoyage après chantier – maison et villa',
                  'التنظيف بعد البناء – منزل وفيلا',
                ),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
              subtitle: Text(
                pick(
                  context,
                  'Carreaux, fenêtres, chambres, salons et autres espaces. Visite d\'évaluation puis devis.',
                  'البلاط والنوافذ والغرف والصالونات ومساحات أخرى. زيارة تقييم ثم عرض سعر.',
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      QuoteScreen.chantier(location: widget.location),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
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
