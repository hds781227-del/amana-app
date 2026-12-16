import 'package:material_ui/material_ui.dart';

import '../ratings.dart';
import '../live_trip.dart';
import '../app_state.dart';
import '../finance.dart';
import '../l10n.dart';
import '../models.dart';
import '../orders.dart';
import '../theme.dart';
import '../ui.dart';
import 'searching_screen.dart';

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
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              for (final d in docs)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    title: Text(
                      '${d.f('numero')} · ${d.f('service')}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                    subtitle: Text(whenText(context, d.data())),
                    trailing: StatusChip(d.f('statut')),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ClientOrderScreen(doc: d),
                      ),
                    ),
                  ),
                ),
            ],
          );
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
        final ps =
            paymentStatusLabels[o['statutPaiement']] ??
            paymentStatusLabels['non_paye']!;
        return Scaffold(
          appBar: AppBar(title: Text('${o['numero']}')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (waitingStatuses.contains(o['statut'])) ...[
                SearchingRipple(
                  position: o['position'] as Map<String, dynamic>?,
                  height: 200,
                ),
                const SizedBox(height: 8),
              ],
              ClientStatusBanner(o),
              LiveTripCard(orderId: doc.id, order: o),
              RateTeamCard(orderId: doc.id, order: o),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${o['service']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                              ),
                            ),
                          ),
                          StatusChip(o['statut']),
                        ],
                      ),
                      const SizedBox(height: 8),
                      infoRow(tr(context, 'date'), whenText(context, o)),
                      infoRow(
                        pick(context, 'Quartier', 'الحي'),
                        '${o['quartier'] ?? ''}',
                      ),
                      if ((o['equipe'] ?? '') != '')
                        infoRow(
                          pick(context, 'Équipe', 'الفريق'),
                          '${o['equipe']}',
                        ),
                    ],
                  ),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: orderAmounts(context, o),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      infoRow(tr(context, 'payment'), L(context, ps)),
                      infoRow(
                        pick(context, 'Montant payé', 'المبلغ المدفوع'),
                        formatPrice(paid),
                      ),
                      infoRow(
                        pick(context, 'Reste à payer', 'المتبقي'),
                        formatPrice((due - paid).clamp(0, 1 << 31)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.navy,
                      ),
                      onPressed: () => callPhone(context, companyPhones.first),
                      icon: const Icon(Icons.phone),
                      label: Text(tr(context, 'call')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                      ),
                      onPressed: () => openWhatsApp(
                        context,
                        companyWhatsApp,
                        'Commande ${o['numero']}',
                      ),
                      icon: const Icon(Icons.chat),
                      label: const Text('WhatsApp'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Bandeau clair pour le client : sa commande est-elle acceptee ? (14/12)
class ClientStatusBanner extends StatelessWidget {
  final Map<String, dynamic> o;
  const ClientStatusBanner(this.o, {super.key});

  @override
  Widget build(BuildContext context) {
    final st = '${o['statut']}';
    final team = '${o['equipe'] ?? ''}';
    final h = '${o['heurePassage'] ?? ''}';
    final time = h.isEmpty
        ? pick(
            context,
            'L\'équipe vous appellera pour l\'heure de passage.',
            'سيتصل بك الفريق لتحديد موعد المرور.',
          )
        : pick(context, 'Passage prévu à $h.', 'المرور المتوقع الساعة $h.');
    final (Color bg, IconData icon, String title, String body) = switch (st) {
      'nouvelle' || 'attente_affectation' => (
        const Color(0xFFFFF3E0),
        Icons.hourglass_top,
        pick(context, 'Commande reçue', 'تم استلام الطلب'),
        pick(
          context,
          'En attente d\'acceptation par une équipe. Vous serez prévenu dès qu\'elle est acceptée.',
          'بانتظار قبول فريق. سيتم إعلامك فور قبوله.',
        ),
      ),
      'affectee' => (
        const Color(0xFFFFF3E0),
        Icons.hourglass_top,
        pick(
          context,
          'Commande confiée à l\'équipe $team',
          'الطلب مُسند إلى الفريق $team',
        ),
        pick(
          context,
          'En attente de confirmation par l\'équipe.',
          'بانتظار تأكيد الفريق.',
        ),
      ),
      'acceptee' => (
        const Color(0xFFE8F5E9),
        Icons.check_circle,
        pick(context, 'Commande acceptée ✔', 'تم قبول الطلب ✔'),
        '${pick(context, 'Équipe $team.', 'الفريق $team.')} $time',
      ),
      'en_route' => (
        const Color(0xFFE8F5E9),
        Icons.directions_car,
        pick(context, 'L\'équipe est en route', 'الفريق في الطريق'),
        '${pick(context, 'Équipe $team.', 'الفريق $team.')} $time',
      ),
      'arrivee' || 'en_cours' => (
        const Color(0xFFE8F5E9),
        Icons.cleaning_services,
        pick(context, 'Prestation en cours', 'الخدمة جارية'),
        pick(context, 'L\'équipe $team est chez vous.', 'الفريق $team عندك.'),
      ),
      'absent' => (
        const Color(0xFFFFEBEE),
        Icons.person_off,
        pick(context, 'L\'équipe ne vous a pas trouvé', 'لم يجدك الفريق'),
        pick(
          context,
          'La direction va vous rappeler pour convenir d\'un nouveau passage.',
          'ستتصل بك الإدارة لتحديد موعد جديد.',
        ),
      ),
      'terminee' => (
        const Color(0xFFE3F2FD),
        Icons.task_alt,
        pick(context, 'Prestation terminée', 'انتهت الخدمة'),
        pick(context, 'Merci de votre confiance !', 'شكرًا لثقتكم!'),
      ),
      _ => (const Color(0xFFECEFF1), Icons.info, statusText(context, st), ''),
    };
    return Card(
      color: bg,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.navy, size: 34),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                  if (body.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(body, style: const TextStyle(fontSize: 16)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
