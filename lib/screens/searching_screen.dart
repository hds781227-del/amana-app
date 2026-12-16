import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../ratings.dart';
import '../live_trip.dart';
import '../finance.dart';
import '../l10n.dart';
import '../map_view.dart';
import '../orders.dart';
import '../theme.dart';
import '../ui.dart';
import 'my_orders_screen.dart';
import 'search_beep.dart';

/// Statuts ou le client attend encore qu'une equipe accepte.
const waitingStatuses = {'nouvelle', 'attente_affectation', 'affectee'};

/// Apres ce delai sans equipe, on rassure le client (remarque 37).
const busyNoticeAfter = Duration(minutes: 10);

/// Cercles qui s'agrandissent autour de la position du client, en boucle,
/// tant que la commande attend une equipe.
class SearchingRipple extends StatefulWidget {
  final Map<String, dynamic>? position;
  final double height;
  const SearchingRipple({super.key, this.position, this.height = 300});

  @override
  State<SearchingRipple> createState() => _SearchingRippleState();
}

class _SearchingRippleState extends State<SearchingRipple>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.position;
    final hasPos = p != null && p['lat'] is num && p['lng'] is num;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: widget.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasPos)
              IgnorePointer(
                child: AmanaMap(
                  lat: (p['lat'] as num).toDouble(),
                  lng: (p['lng'] as num).toDouble(),
                  zoom: 16,
                  interactive: false,
                ),
              )
            else
              Container(color: const Color(0xFFEAF0F7)),
            AnimatedBuilder(
              animation: _c,
              builder: (_, _) => CustomPaint(painter: _RipplePainter(_c.value)),
            ),
            const Center(
              child: Icon(Icons.location_on, color: AppColors.orange, size: 54),
            ),
          ],
        ),
      ),
    );
  }
}

class _RipplePainter extends CustomPainter {
  final double t;
  _RipplePainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxR = math.min(size.width, size.height) * 0.48;
    for (var i = 0; i < 3; i++) {
      final v = (t + i / 3) % 1.0;
      final paint = Paint()
        ..color = AppColors.navy.withValues(alpha: (1 - v) * 0.35)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(center, 18 + v * maxR, paint);
      canvas.drawCircle(
        center,
        18 + v * maxR,
        Paint()
          ..color = AppColors.orange.withValues(alpha: (1 - v) * 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.t != t;
}

/// Juste apres la commande : "Recherche d'une equipe..." en boucle, puis
/// confirmation des qu'une equipe accepte (remarque 37).
class SearchingScreen extends StatelessWidget {
  final String orderId;
  final bool queued;
  const SearchingScreen({
    super.key,
    required this.orderId,
    this.queued = false,
  });

  @override
  Widget build(BuildContext context) {
    final ref = OrderService.orders.doc(orderId);
    final opened = DateTime.now();
    return Scaffold(
      appBar: AppBar(
        title: Text(orderId),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            tooltip: tr(context, 'backHome'),
            icon: const Icon(Icons.home),
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: ref.snapshots(),
        builder: (context, snap) {
          final o = snap.data?.data();
          final st = '${o?['statut'] ?? 'nouvelle'}';
          final waiting = o == null || waitingStatuses.contains(st);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (waiting) ...[
                // Remarque 58 : confirmation claire de l'envoi.
                if (!queued && snap.data?.metadata.hasPendingWrites == false)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF2E7D4F)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.check_circle,
                          color: Color(0xFF2E7D4F),
                          size: 34,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            o?['surDevis'] == true
                                ? pick(
                                    context,
                                    'Demande envoyée !',
                                    'تم إرسال الطلب!',
                                  )
                                : pick(
                                    context,
                                    'Commande envoyée !',
                                    'تم إرسال الطلب!',
                                  ),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF2E7D4F),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                SearchingRipple(
                  position: o?['position'] as Map<String, dynamic>?,
                ),
                const SizedBox(height: 16),
                Text(
                  o?['surDevis'] == true
                      ? pick(
                          context,
                          'Recherche d\'un technicien disponible…',
                          'جارٍ البحث عن فني متاح…',
                        )
                      : pick(
                          context,
                          'Recherche d\'une équipe disponible…',
                          'جارٍ البحث عن فريق متاح…',
                        ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  queued || snap.data?.metadata.hasPendingWrites == true
                      ? pick(
                          context,
                          'Votre commande est enregistrée sur le téléphone et partira dès que la connexion revient.',
                          'طلبك محفوظ على الهاتف وسيُرسل فور عودة الاتصال.',
                        )
                      : _late(o, opened)
                      ? pick(
                          context,
                          'Nos équipes sont occupées pour le moment. La direction vous rappelle très vite.',
                          'فرقنا مشغولة حاليًا. ستتصل بك الإدارة قريبًا جدًا.',
                        )
                      : pick(
                          context,
                          'Vous serez prévenu dès qu\'une équipe accepte votre commande.',
                          'سيتم إعلامك فور قبول فريق لطلبك.',
                        ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: AppColors.muted),
                ),
                const SearchBeep(),
              ] else ...[
                const SizedBox(height: 12),
                const Icon(
                  Icons.check_circle,
                  color: Color(0xFF2E7D4F),
                  size: 96,
                ),
                const SizedBox(height: 8),
                ClientStatusBanner(o),
                LiveTripCard(orderId: orderId, order: o),
                RateTeamCard(orderId: orderId, order: o),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.navy,
                      ),
                      onPressed: () => showContacts(
                        context,
                        'Commande ${o?['numero'] ?? orderId}',
                      ),
                      icon: const Icon(Icons.phone),
                      label: Text(tr(context, 'call')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                      ),
                      onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(
                          builder: (_) => const MyOrdersScreen(),
                        ),
                        (r) => r.isFirst,
                      ),
                      child: Text(pick(context, 'Mes commandes', 'طلباتي')),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  static bool _late(Map<String, dynamic>? o, DateTime opened) {
    final since = asDate(o?['creeLe']) ?? opened;
    return DateTime.now().difference(since) > busyNoticeAfter;
  }
}
