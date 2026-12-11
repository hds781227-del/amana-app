import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../finance.dart';
import '../l10n.dart';
import '../models.dart';
import '../orders.dart';
import '../theme.dart';
import '../ui.dart';

/// Espace client : ses propres commandes uniquement.
class MyOrdersScreen extends StatelessWidget {
  const MyOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = AppScope.of(context).uid ?? '';
    return Scaffold(
      appBar: AppBar(title: Text(pick(context, 'Mes commandes', 'طلباتي'))),
      body: StreamBuilder<List<Doc>>(
        stream: OrderService.forClient(uid),
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data!;
          if (docs.isEmpty) return Center(child: Text(tr(context, 'noOrders')));
          return ListView(padding: const EdgeInsets.all(12), children: [
            for (final d in docs)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text('${d['numero']} · ${d['service']}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, color: AppColors.navy)),
                  subtitle: Text(formatDateTime(context, d['dateIntervention'])),
                  trailing: StatusChip(d['statut']),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ClientOrderScreen(doc: d))),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

class ClientOrderScreen extends StatelessWidget {
  final Doc doc;
  const ClientOrderScreen({super.key, required this.doc});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: doc.reference.snapshots(),
      builder: (context, snap) {
        final o = snap.data?.data() ?? doc.data();
        final due = billable(o);
        final paid = (o['montantPaye'] as num?)?.toInt() ?? 0;
        final ps = paymentStatusLabels[o['statutPaiement']] ??
            paymentStatusLabels['non_paye']!;
        return Scaffold(
          appBar: AppBar(title: Text('${o['numero']}')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(children: [
                  Row(children: [
                    Expanded(
                        child: Text('${o['service']}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy))),
                    StatusChip(o['statut']),
                  ]),
                  const SizedBox(height: 8),
                  infoRow(tr(context, 'date'),
                      formatDateTime(context, o['dateIntervention'])),
                  infoRow(pick(context, 'Quartier', 'الحي'), '${o['quartier'] ?? ''}'),
                  if ((o['equipe'] ?? '') != '')
                    infoRow(pick(context, 'Équipe', 'الفريق'), '${o['equipe']}'),
                ]),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: o['surDevis'] == true
                    ? infoRow(
                        pick(context, 'Devis', 'عرض السعر'),
                        o['montantDevis'] == null
                            ? pick(context, 'En préparation', 'قيد الإعداد')
                            : formatPrice((o['montantDevis'] as num).toInt()))
                    : PricingTable.fromOrder(o),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(children: [
                  infoRow(tr(context, 'payment'), L(context, ps)),
                  infoRow(pick(context, 'Montant payé', 'المبلغ المدفوع'),
                      formatPrice(paid)),
                  infoRow(pick(context, 'Reste à payer', 'المتبقي'),
                      formatPrice((due - paid).clamp(0, 1 << 31))),
                ]),
              ),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.navy),
                  onPressed: () => callPhone(context, companyPhones.first),
                  icon: const Icon(Icons.phone),
                  label: Text(tr(context, 'call')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF25D366)),
                  onPressed: () => openWhatsApp(context, companyWhatsApp,
                      'Commande ${o['numero']}'),
                  icon: const Icon(Icons.chat),
                  label: const Text('WhatsApp'),
                ),
              ),
            ]),
          ]),
        );
      },
    );
  }
}
