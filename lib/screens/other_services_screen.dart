import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import '../ui.dart';
import 'checkout_screen.dart';
import 'quote_screen.dart';

/// AUTRES SERVICES : liste geree par la direction (collection services).
class OtherServicesScreen extends StatelessWidget {
  final ClientLocation? location;
  const OtherServicesScreen({super.key, this.location});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(L(context, categoryLabels[Category.autres]!))),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('services')
            .where('disponible', isEqualTo: true)
            .snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return Center(
                child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                  pick(context, 'Aucun autre service pour le moment.',
                      'لا توجد خدمات أخرى حاليًا.'),
                  textAlign: TextAlign.center),
            ));
          }
          return ListView(padding: const EdgeInsets.all(16), children: [
            for (final d in docs)
              Builder(builder: (context) {
                final s = d.data();
                final price = (s['prix'] as num?)?.toInt();
                final quote = s['surDevis'] == true || price == null;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(12),
                    title: Text('${s['nom']}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, color: AppColors.navy)),
                    subtitle: Text([
                      if ((s['description'] ?? '').toString().isNotEmpty)
                        '${s['description']}',
                      if ((s['conditions'] ?? '').toString().isNotEmpty)
                        '${s['conditions']}',
                    ].join('\n')),
                    trailing: Text(
                        quote ? tr(context, 'onQuote') : formatPrice(price),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => quote
                            ? QuoteScreen.generic(
                                category: Category.autres,
                                service: '${s['nom']}',
                                location: location)
                            : CheckoutScreen(
                                category: Category.autres,
                                service: '${s['nom']}',
                                lines: [OrderLine('${s['nom']}', 1, price)],
                                location: location))),
                  ),
                );
              }),
          ]);
        },
      ),
    );
  }
}
