import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../icons.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import '../ui.dart';
import 'checkout_screen.dart';
import 'total_bar.dart';

/// Texte du forfait data mensuel, affiche avant et pendant la commande.
String dataPlanNote(BuildContext context) => pick(
  context,
  'Après l\'installation, la localisation en temps réel demande un forfait data de ${formatPrice(gpsMonthlyDataPlan)} par mois, payé directement par le client. Ce forfait ne fait pas partie du prix d\'installation.',
  'بعد التركيب، يتطلب التتبع المباشر باقة إنترنت بقيمة ${formatPrice(gpsMonthlyDataPlan)} شهريًا يدفعها العميل مباشرة. هذه الباقة ليست جزءًا من سعر التركيب.',
);

class DataPlanNote extends StatelessWidget {
  const DataPlanNote({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF4E8),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, color: AppColors.orange),
        const SizedBox(width: 10),
        Expanded(child: Text(dataPlanNote(context))),
      ],
    ),
  );
}

/// AMANA SECURITE : installation de GPS (auto, moto, capteur de carburant
/// pour camions). Camera et diagnostic sont dans AUTRES SERVICES.
class GpsScreen extends StatefulWidget {
  final ClientLocation? location;
  const GpsScreen({super.key, this.location});

  @override
  State<GpsScreen> createState() => _GpsScreenState();
}

class _GpsScreenState extends State<GpsScreen> {
  final List<int> _qty = List.filled(gpsServices.length, 0);
  final _truck = {
    'marque': TextEditingController(),
    'immatriculation': TextEditingController(),
    'reservoirLitres': TextEditingController(),
    'reservoirType': TextEditingController(),
  };

  int get _truckIndex => gpsServices.indexWhere((s) => s.id == 'gpsCamion');
  bool get _needsPlan => [
    for (var i = 0; i < gpsServices.length; i++)
      if (_qty[i] > 0 && gpsServices[i].needsDataPlan) i,
  ].isNotEmpty;

  List<OrderLine> get _lines => [
    for (var i = 0; i < gpsServices.length; i++)
      if (_qty[i] > 0)
        OrderLine(gpsServices[i].name.fr, _qty[i], gpsServices[i].price),
  ];

  @override
  void dispose() {
    for (final c in _truck.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _next() {
    final lines = _lines;
    if (lines.isEmpty) return needSelection(context);
    if (_qty[_truckIndex] > 0 &&
        _truck.values.any((c) => c.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pick(
              context,
              'Complétez les informations du véhicule',
              'أكمل معلومات المركبة',
            ),
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          category: Category.gps,
          service: 'AMANA SÉCURITÉ GPS',
          lines: lines,
          showDataPlan: _needsPlan,
          details: {
            if (_needsPlan) 'forfaitDataMensuelClient': gpsMonthlyDataPlan,
            if (_qty[_truckIndex] > 0)
              'camion': {
                for (final e in _truck.entries) e.key: e.value.text.trim(),
              },
          },
          location: widget.location,
        ),
      ),
    );
  }

  Future<void> _choose(List<String> ids, String title) async {
    final i = await showModalBottomSheet<int>(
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
            for (var i = 0; i < gpsServices.length; i++)
              if (ids.contains(gpsServices[i].id))
                ListTile(
                  leading: ServiceIcon.of(gpsServices[i].id, size: 36),
                  title: Text(L(context, gpsServices[i].name)),
                  subtitle: gpsServices[i].needsDataPlan
                      ? Text(
                          pick(
                            context,
                            '+ forfait data ${formatPrice(gpsMonthlyDataPlan)}/mois payé par le client',
                            '+ باقة ${formatPrice(gpsMonthlyDataPlan)} شهريًا يدفعها العميل',
                          ),
                        )
                      : null,
                  trailing: Text(
                    formatPrice(gpsServices[i].price),
                    style: priceStyleSmall,
                  ),
                  onTap: () => Navigator.pop(c, i),
                ),
          ],
        ),
      ),
    );
    if (i != null) setState(() => _qty[i] = _qty[i] == 0 ? 1 : _qty[i]);
  }

  Widget _addButton(String label, List<String> ids, String title) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: OutlinedButton.icon(
      onPressed: () => _choose(ids, title),
      icon: const Icon(Icons.add),
      label: Text(label),
    ),
  );

  Widget _itemCard(int i) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
      child: Row(
        children: [
          ServiceIcon.of(gpsServices[i].id, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  L(context, gpsServices[i].name),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                Text(
                  '${formatPrice(gpsServices[i].price)} ${L(context, gpsServices[i].unit)}',
                  style: priceStyleSmall,
                ),
                if (gpsServices[i].id == 'camera')
                  Text(
                    pick(
                      context,
                      'Accès à distance depuis un téléphone Android, selon compatibilité et réseau.',
                      'وصول عن بعد من هاتف أندرويد حسب التوافق والشبكة.',
                    ),
                    style: const TextStyle(fontSize: 12),
                  ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              _qty[i] == 1 ? Icons.delete_outline : Icons.remove_circle_outline,
            ),
            onPressed: () => setState(() => _qty[i]--),
          ),
          Text(
            '${_qty[i]}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle, color: AppColors.orange),
            onPressed: () => setState(() => _qty[i]++),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final total = Pricing.of(Category.gps, _lines).total;
    InputDecoration dec(String fr, String ar) =>
        InputDecoration(labelText: pick(context, fr, ar));
    return Scaffold(
      appBar: AppBar(title: Text(L(context, categoryLabels[Category.gps]!))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const DataPlanNote(),
          const SizedBox(height: 10),
          sectionTitle(pick(context, 'Installation de GPS', 'تركيب GPS')),
          for (var i = 0; i < gpsServices.length; i++)
            if (_qty[i] > 0 && gpsTrackerIds.contains(gpsServices[i].id))
              _itemCard(i),
          _addButton(
            pick(context, 'Choisir un GPS', 'اختيار GPS'),
            gpsTrackerIds,
            pick(context, 'Type de GPS', 'نوع GPS'),
          ),
          if (_qty[_truckIndex] > 0) ...[
            sectionTitle(
              pick(
                context,
                'Informations du véhicule et du réservoir',
                'معلومات المركبة والخزان',
              ),
            ),
            TextField(
              controller: _truck['marque'],
              decoration: dec(
                'Marque et modèle du véhicule',
                'نوع وطراز المركبة',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _truck['immatriculation'],
              decoration: dec('Immatriculation', 'رقم اللوحة'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _truck['reservoirLitres'],
              keyboardType: TextInputType.number,
              decoration: dec(
                'Capacité du réservoir (litres)',
                'سعة الخزان (لتر)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _truck['reservoirType'],
              decoration: dec('Type et forme du réservoir', 'نوع وشكل الخزان'),
            ),
          ],
        ],
      ),
      bottomNavigationBar: TotalBar(
        caption: pick(context, 'Prix d\'installation', 'سعر التركيب'),
        total: total,
        buttonLabel: tr(context, 'next'),
        onPressed: _next,
      ),
    );
  }
}
