import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import 'checkout_screen.dart';

/// Nom du service pour une demande libre (AUTRES SERVICES).
const freeRequestService = 'Autre demande (description libre)';

/// Demande de devis. Pour l'apres chantier, recueille les dimensions
/// demandees par le cahier des charges. Aucun prix automatique.
class QuoteScreen extends StatefulWidget {
  final Category category;
  final String service;
  final bool chantier;
  final ClientLocation? location;
  const QuoteScreen.chantier({super.key, this.location})
    : category = Category.nadif,
      service = 'Nettoyage après chantier – maison et villa',
      chantier = true;
  const QuoteScreen.generic({
    super.key,
    required this.category,
    required this.service,
    this.location,
  }) : chantier = false;

  @override
  State<QuoteScreen> createState() => _QuoteScreenState();
}

class _QuoteScreenState extends State<QuoteScreen> {
  final _form = GlobalKey<FormState>();
  final _c = <String, TextEditingController>{
    for (final k in [
      'terrainLongueur',
      'terrainLargeur',
      'superficie',
      'maisonDimensions',
      'chambres',
      'salons',
      'autresEspaces',
      'precisions',
    ])
      k: TextEditingController(),
  };

  double _n(String k) => double.tryParse(_c[k]!.text.replaceAll(',', '.')) ?? 0;

  void _updateArea() {
    final a = _n('terrainLongueur') * _n('terrainLargeur');
    if (a > 0) _c['superficie']!.text = a.toStringAsFixed(a % 1 == 0 ? 0 : 1);
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _next() {
    if (!_form.currentState!.validate()) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          category: widget.category,
          service: widget.service,
          lines: const [],
          quote: true,
          details: {
            for (final e in _c.entries)
              if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
          },
          location: widget.location,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? tr(context, 'required') : null;
    Widget field(
      String key,
      String fr,
      String ar, {
      bool number = false,
      bool req = false,
      int lines = 1,
      VoidCallback? onChanged,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: _c[key],
        validator: req ? required : null,
        maxLines: lines,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : null,
        onChanged: onChanged == null ? null : (_) => onChanged(),
        decoration: InputDecoration(labelText: pick(context, fr, ar)),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(widget.service)),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              pick(
                context,
                'Prestation sur devis : la direction organise une visite d\'évaluation avec un technicien, puis vous transmet le devis.',
                'خدمة حسب عرض السعر: تنظم الإدارة زيارة تقييم مع فني ثم ترسل لك العرض.',
              ),
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            if (widget.chantier) ...[
              Row(
                children: [
                  Expanded(
                    child: field(
                      'terrainLongueur',
                      'Longueur du terrain (m)',
                      'طول الأرض (م)',
                      number: true,
                      req: true,
                      onChanged: _updateArea,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: field(
                      'terrainLargeur',
                      'Largeur du terrain (m)',
                      'عرض الأرض (م)',
                      number: true,
                      req: true,
                      onChanged: _updateArea,
                    ),
                  ),
                ],
              ),
              field(
                'superficie',
                'Superficie totale (m²)',
                'المساحة الإجمالية (م²)',
                number: true,
                req: true,
              ),
              Text(
                pick(
                  context,
                  'Exemples : 15 × 20 m, 15 × 30 m, 20 × 40 m',
                  'أمثلة: 15 × 20 م، 15 × 30 م، 20 × 40 م',
                ),
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              const SizedBox(height: 12),
              field(
                'maisonDimensions',
                'Dimensions de la maison',
                'أبعاد المنزل',
                req: true,
              ),
              Row(
                children: [
                  Expanded(
                    child: field(
                      'chambres',
                      'Nombre de chambres',
                      'عدد الغرف',
                      number: true,
                      req: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: field(
                      'salons',
                      'Nombre de salons',
                      'عدد الصالونات',
                      number: true,
                      req: true,
                    ),
                  ),
                ],
              ),
              field(
                'autresEspaces',
                'Autres espaces à nettoyer',
                'مساحات أخرى للتنظيف',
                lines: 2,
              ),
            ],
            widget.service == freeRequestService
                ? field(
                    'precisions',
                    'Décrivez le service souhaité',
                    'صف الخدمة المطلوبة',
                    lines: 5,
                    req: true,
                  )
                : field(
                    'precisions',
                    'Précisions complémentaires',
                    'تفاصيل إضافية',
                    lines: 3,
                    req: !widget.chantier,
                  ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ElevatedButton(
            onPressed: _next,
            child: Text(pick(context, 'Continuer', 'متابعة')),
          ),
        ),
      ),
    );
  }
}
