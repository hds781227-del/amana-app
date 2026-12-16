import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../icons.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import '../ui.dart';
import 'checkout_screen.dart';
import 'quote_screen.dart';
import 'total_bar.dart';

/// AUTRES SERVICES : camera de surveillance et diagnostic automobile
/// (prix officiels), services ajoutes par la direction (collection
/// services) et demande libre.
class OtherServicesScreen extends StatefulWidget {
  final ClientLocation? location;
  const OtherServicesScreen({super.key, this.location});

  @override
  State<OtherServicesScreen> createState() => _OtherServicesScreenState();
}

class _OtherServicesScreenState extends State<OtherServicesScreen> {
  final _qty = <String, int>{for (final id in otherBuiltInIds) id: 0};

  GpsService _svc(String id) => gpsServices.firstWhere((s) => s.id == id);

  List<OrderLine> get _lines => [
    for (final id in otherBuiltInIds)
      if (_qty[id]! > 0) OrderLine(
          _svc(id).name.fr,
          _qty[id]!,
          _svc(id).price,
          code: id,
        ),
  ];

  void _next() {
    final lines = _lines;
    if (lines.isEmpty) return needSelection(context);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          category: Category.autres,
          service: lines.map((l) => l.label).join(' + '),
          lines: lines,
          location: widget.location,
        ),
      ),
    );
  }

  Widget _builtIn(String id) {
    final s = _svc(id);
    final q = _qty[id]!;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Row(
          children: [
            ServiceIcon.of(id),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    L(context, s.name),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  Text(
                    '${formatPrice(s.price)} ${L(context, s.unit)}',
                    style: priceStyleSmall,
                  ),
                  if (id == 'camera')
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
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: q == 0 ? null : () => setState(() => _qty[id] = q - 1),
            ),
            Text(
              '$q',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle, color: AppColors.orange),
              onPressed: () => setState(() => _qty[id] = q + 1),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = Pricing.of(Category.autres, _lines).total;
    final location = widget.location;
    return Scaffold(
      appBar: AppBar(title: Text(L(context, categoryLabels[Category.autres]!))),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('services')
            .where('disponible', isEqualTo: true)
            .snapshots(),
        builder: (context, snap) {
          final docs = snap.data?.docs ?? const [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final id in otherBuiltInIds) _builtIn(id),
              const SizedBox(height: 8),
              for (final d in docs)
                Builder(
                  builder: (context) {
                    final s = d.data();
                    final price = (s['prix'] as num?)?.toInt();
                    final quote = s['surDevis'] == true || price == null;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(12),
                        leading: ServiceIcon(categoryIcons[Category.autres]!),
                        title: Text(
                          '${s['nom']}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy,
                          ),
                        ),
                        subtitle: Text(
                          [
                            if ((s['description'] ?? '').toString().isNotEmpty)
                              '${s['description']}',
                            if ((s['conditions'] ?? '').toString().isNotEmpty)
                              '${s['conditions']}',
                          ].join('\n'),
                        ),
                        trailing: Text(
                          quote ? tr(context, 'onQuote') : formatPrice(price),
                          style: priceStyleSmall,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => quote
                                ? QuoteScreen.generic(
                                    category: Category.autres,
                                    service: '${s['nom']}',
                                    location: location,
                                  )
                                : CheckoutScreen(
                                    category: Category.autres,
                                    service: '${s['nom']}',
                                    lines: [
                                      OrderLine(
                                        '${s['nom']}',
                                        1,
                                        price,
                                        code: 'svc_${d.id}',
                                      ),
                                    ],
                                    location: location,
                                  ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              Card(
                color: const Color(0xFFFFF4E8),
                margin: const EdgeInsets.only(top: 8),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  leading: ServiceIcon.of('demandeLibre'),
                  title: Text(
                    pick(
                      context,
                      'Autre demande : décrivez le service souhaité',
                      'طلب آخر: صف الخدمة التي تريدها',
                    ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  subtitle: Text(
                    pick(
                      context,
                      'Votre demande arrive à la direction, qui vous rappelle avec un prix.',
                      'يصل طلبك إلى الإدارة التي تتصل بك مع السعر.',
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => QuoteScreen.generic(
                        category: Category.autres,
                        service: freeRequestService,
                        location: location,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
      bottomNavigationBar: _lines.isEmpty
          ? null
          : TotalBar(
              caption: L(context, categoryLabels[Category.autres]!),
              total: total,
              buttonLabel: tr(context, 'next'),
              onPressed: _next,
            ),
    );
  }
}
