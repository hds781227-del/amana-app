import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../icons.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import '../ui.dart';
import 'checkout_screen.dart';
import 'premises_screen.dart';
import 'quote_screen.dart';
import 'total_bar.dart';

/// Une ligne choisie dans une liste de tailles (canape, matelas).
class _SizedItem {
  SizeOption? size;
  int qty = 1;
  final label = TextEditingController();
}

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
  final _sofas = <_SizedItem>[];
  final _mattresses = <_SizedItem>[];
  final _rugs = <_Rug>[];
  int _dining = 0;
  final _sofaNote = TextEditingController();

  @override
  void dispose() {
    _sofaNote.dispose();
    for (final i in [..._sofas, ..._mattresses]) {
      i.label.dispose();
    }
    for (final r in _rugs) {
      r.length.dispose();
      r.width.dispose();
    }
    super.dispose();
  }

  List<OrderLine> get _lines => [
    for (final s in _sofas)
      if (s.size?.price != null)
        OrderLine(
          s.label.text.trim().isEmpty
              ? s.size!.name.fr
              : '${s.size!.name.fr} – ${s.label.text.trim()}',
          s.qty,
          s.size!.price!,
        ),
    for (final m in _mattresses)
      if (m.size?.price != null)
        OrderLine(m.size!.name.fr, m.qty, m.size!.price!),
    if (_dining > 0)
      OrderLine(diningService.name.fr, _dining, diningService.price),
    for (final r in _rugs)
      if (r.area > 0)
        OrderLine(
          '${r.type.name.fr} (${r.length.text.trim()} m × ${r.width.text.trim()} m = ${r.area} m²)',
          1,
          r.price,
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
              'Description des canapés': _sofaNote.text.trim(),
          },
          location: widget.location,
        ),
      ),
    );
  }

  /// Liste deroulante des tailles. Une taille sans prix ouvre le devis.
  Future<SizeOption?> _pickSize(
    List<SizeOption> options,
    String title,
    String iconId,
  ) => showModalBottomSheet<SizeOption>(
    context: context,
    builder: (c) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            title: Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.navy,
              ),
            ),
          ),
          for (final o in options)
            ListTile(
              leading: ServiceIcon.of(iconId, size: 36),
              title: Text(L(context, o.name)),
              subtitle: o.detail == null ? null : Text(L(context, o.detail!)),
              trailing: Text(
                o.price == null
                    ? tr(context, 'onQuote')
                    : formatPrice(o.price!),
                style: priceStyleSmall,
              ),
              onTap: () => Navigator.pop(c, o),
            ),
        ],
      ),
    ),
  );

  Future<void> _add(
    List<_SizedItem> list,
    List<SizeOption> options,
    String title,
    String iconId,
  ) async {
    final o = await _pickSize(options, title, iconId);
    if (o == null || !mounted) return;
    if (o.price == null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => QuoteScreen.generic(
            category: Category.nadif,
            service: o.name.fr,
            location: widget.location,
          ),
        ),
      );
      return;
    }
    setState(() => list.add(_SizedItem()..size = o));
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

  Widget _sizedCard(
    List<_SizedItem> list,
    _SizedItem item,
    int index,
    List<SizeOption> options,
    String title,
    String iconId, {
    bool withLabel = false,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ServiceIcon.of(iconId, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final o = await _pickSize(
                        [
                          for (final x in options)
                            if (x.price != null) x,
                        ],
                        title,
                        iconId,
                      );
                      if (o != null) setState(() => item.size = o);
                    },
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            L(context, item.size!.name),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.navy,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.arrow_drop_down,
                          color: AppColors.navy,
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: pick(context, 'Retirer', 'إزالة'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => setState(() => list.removeAt(index)),
                ),
              ],
            ),
            if (item.size!.detail != null)
              Text(
                L(context, item.size!.detail!),
                style: const TextStyle(color: AppColors.muted),
              ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${formatPrice(item.size!.price!)} × ${item.qty} = ${formatPrice(item.size!.price! * item.qty)}',
                    style: priceStyleSmall,
                  ),
                ),
                _stepper(item.qty, (v) => setState(() => item.qty = v)),
              ],
            ),
            if (withLabel)
              TextField(
                controller: item.label,
                decoration: InputDecoration(
                  isDense: true,
                  labelText: pick(
                    context,
                    'Nom du salon (facultatif) : salon femmes, salon hommes…',
                    'اسم الصالون (اختياري): صالون النساء، صالون الرجال…',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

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
    final sofaTitle = pick(
      context,
      'Nombre de pièces du salon',
      'عدد قطع الصالون',
    );
    final mattressTitle = pick(context, 'Taille du matelas', 'حجم المرتبة');
    return Scaffold(
      appBar: AppBar(title: Text(L(context, categoryLabels[Category.nadif]!))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section(
            'canape',
            pick(
              context,
              'Nettoyage des salons (canapés)',
              'تنظيف الصالونات (الكنب)',
            ),
          ),
          for (var i = 0; i < _sofas.length; i++)
            _sizedCard(
              _sofas,
              _sofas[i],
              i,
              sofaSizes,
              sofaTitle,
              'canape',
              withLabel: true,
            ),
          _addButton(
            _sofas.isEmpty
                ? pick(context, 'Choisir un salon', 'اختيار صالون')
                : pick(context, 'Ajouter un autre salon', 'إضافة صالون آخر'),
            () => _add(_sofas, sofaSizes, sofaTitle, 'canape'),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: TextField(
              controller: _sofaNote,
              maxLines: 3,
              maxLength: 300,
              decoration: InputDecoration(
                labelText: pick(
                  context,
                  'Décrivez vos canapés (facultatif)',
                  'صف الكنب الخاص بك (اختياري)',
                ),
                hintText: pick(
                  context,
                  'Ex. : 3 pièces, 2 grands et 1 petit, tissu beige',
                  'مثال: 3 قطع، 2 كبيرة و1 صغيرة، قماش بيج',
                ),
                alignLabelWithHint: true,
              ),
            ),
          ),
          _section(
            'matelas',
            pick(context, 'Nettoyage des matelas', 'تنظيف المراتب'),
          ),
          for (var i = 0; i < _mattresses.length; i++)
            _sizedCard(
              _mattresses,
              _mattresses[i],
              i,
              mattressSizes,
              mattressTitle,
              'matelas',
            ),
          _addButton(
            pick(context, 'Choisir un matelas', 'اختيار مرتبة'),
            () => _add(_mattresses, mattressSizes, mattressTitle, 'matelas'),
          ),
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
