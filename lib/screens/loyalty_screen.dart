import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../finance.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import '../motion.dart';
import '../ui.dart';
import 'checkout_screen.dart';

/// « Offres fidélité » auto detailing (remarque 71, 18/12) : Essentiel et
/// Premium, meme prix pour tous les vehicules. L'achat est le 1er lavage.
class LoyaltyScreen extends StatefulWidget {
  final ClientLocation? location;
  const LoyaltyScreen({super.key, this.location});

  @override
  State<LoyaltyScreen> createState() => _LoyaltyScreenState();
}

class _LoyaltyScreenState extends State<LoyaltyScreen> {
  int _vehicle = 0;

  Future<void> _buy(LoyaltyOffer o) async {
    var engineNow = false;
    if (o.engine > 0) {
      final r = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(pick(ctx, 'Nettoyage moteur', 'تنظيف المحرك')),
          content: Text(
            pick(
              ctx,
              'Voulez-vous le nettoyage moteur dès ce premier lavage ?',
              'هل تريد تنظيف المحرك من الغسلة الأولى؟',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(pick(ctx, 'Plus tard', 'لاحقًا')),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(pick(ctx, 'Oui', 'نعم')),
            ),
          ],
        ),
      );
      if (r == null) return;
      engineNow = r;
    }
    if (!mounted) return;
    final name = L(context, o.name);
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          category: Category.auto,
          service: 'OFFRE FIDÉLITÉ · ${o.name.fr}',
          lines: [
            OrderLine(
              '$name (1er lavage sur ${o.washes})',
              1,
              o.price,
              code: o.code,
            ),
          ],
          details: {
            'vehicule': vehicleCategories[_vehicle].fr,
            if (engineNow) 'moteur': 'Nettoyage moteur à ce lavage',
          },
          location: widget.location,
          extra: {
            'abonnement': {
              'type': o.type,
              'lavages': o.washes,
              'moteur': o.engine,
            },
            'lavagesUtilises': 1,
            'moteurUtilise': engineNow ? 1 : 0,
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(pick(context, 'Offres fidélité', 'عروض الوفاء')),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          pick(
            context,
            'Abonnez-vous et payez moins : même prix pour tous les véhicules. '
                'Le premier lavage se fait dès votre commande, puis vous '
                'demandez les suivants depuis « Mes commandes » (valable $loyaltyDays jours).',
            'اشترك وادفع أقل: نفس السعر لجميع السيارات. الغسلة الأولى عند الطلب، '
                'ثم تطلب الباقي من «طلباتي» (صالح $loyaltyDays يومًا).',
          ),
          style: const TextStyle(color: AppColors.muted),
        ),
        sectionTitle(pick(context, 'Votre véhicule', 'سيارتك')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < vehicleCategories.length; i++)
              ChoiceChip(
                label: Text(L(context, vehicleCategories[i])),
                selected: _vehicle == i,
                onSelected: (_) => setState(() => _vehicle = i),
              ),
          ],
        ),
        const SizedBox(height: 12),
        for (final (i, o) in loyaltyOffers.indexed)
          AppearIn(
            delay: Duration(milliseconds: 120 * i),
            child: _OfferCard(offer: o, onBuy: () => _buy(o)),
          ),
      ],
    ),
  );
}

class _OfferCard extends StatelessWidget {
  final LoyaltyOffer offer;
  final VoidCallback onBuy;
  const _OfferCard({required this.offer, required this.onBuy});

  @override
  Widget build(BuildContext context) {
    final premium = offer.engine > 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: premium ? AppColors.orange : AppColors.navy,
          width: 2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  premium ? Icons.workspace_premium : Icons.local_car_wash,
                  color: premium ? AppColors.orange : AppColors.navy,
                  size: 34,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    L(context, offer.name),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.orange,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '-${formatPrice(offer.usualPrice - offer.price)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              L(context, offer.content),
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  formatPrice(offer.price),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  formatPrice(offer.usualPrice),
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppColors.muted,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
                Text(
                  pick(context, ' / mois', ' / شهر'),
                  style: const TextStyle(color: AppColors.muted),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: onBuy,
              child: Text(
                pick(context, 'Je prends cette offre', 'أختار هذا العرض'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bandeau « Offres fidélité » (accueil et auto detailing).
class LoyaltyBanner extends StatelessWidget {
  final ClientLocation? location;
  const LoyaltyBanner({super.key, this.location});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Material(
      color: AppColors.orange,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => LoyaltyScreen(location: location)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Pulse(
                child: Icon(Icons.card_giftcard, color: Colors.white, size: 36),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pick(context, 'OFFRES FIDÉLITÉ', 'عروض الوفاء'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      pick(
                        context,
                        '4 lavages auto : 15 000 F au lieu de 20 000',
                        '4 غسلات: 15 000 بدل 20 000',
                      ),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Sur la commande d'achat : lavages restants et bouton « Demander un
/// lavage » (compteur des 4 lavages, valide par Alazia le 18/12).
class LoyaltyCard extends StatelessWidget {
  final DocumentReference<Map<String, dynamic>> ref;
  final Map<String, dynamic> order;
  const LoyaltyCard({super.key, required this.ref, required this.order});

  @override
  Widget build(BuildContext context) {
    final abo = order['abonnement'];
    if (abo is! Map) return const SizedBox.shrink();
    final s = loyaltyStatus(order, DateTime.now());
    final until = s.until;
    return Card(
      color: const Color(0xFFFFF3E0),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              pick(context, 'Votre offre fidélité', 'عرض الوفاء الخاص بك'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < s.washes; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(
                      i < s.used ? Icons.check_circle : Icons.local_car_wash,
                      color: i < s.used
                          ? const Color(0xFF2E7D4F)
                          : AppColors.orange,
                      size: 32,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              pick(
                context,
                'Lavages restants : ${s.washesLeft} sur ${s.washes}'
                    '${s.engine > 0 ? ' · moteur : ${s.engineLeft} restant' : ''}',
                'الغسلات المتبقية: ${s.washesLeft} من ${s.washes}'
                    '${s.engine > 0 ? ' · المحرك: ${s.engineLeft}' : ''}',
              ),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            if (until != null)
              Text(
                pick(
                  context,
                  'Valable jusqu\'au ${until.day}/${until.month}/${until.year}',
                  'صالح حتى ${until.day}/${until.month}/${until.year}',
                ),
                style: const TextStyle(color: AppColors.muted),
              ),
            if (s.canUse) ...[
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: () => _ask(context, s),
                icon: const Icon(Icons.local_car_wash),
                label: Text(pick(context, 'Demander un lavage', 'اطلب غسلة')),
              ),
            ] else if (s.expired)
              Text(
                pick(context, 'Offre terminée.', 'انتهى العرض.'),
                style: const TextStyle(color: AppColors.muted),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _ask(BuildContext context, LoyaltyState s) async {
    var engine = false;
    if (s.engineLeft > 0) {
      final r = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(pick(ctx, 'Nettoyage moteur', 'تنظيف المحرك')),
          content: Text(
            pick(
              ctx,
              'Ajouter le nettoyage moteur de votre offre à ce lavage ?',
              'إضافة تنظيف المحرك إلى هذه الغسلة؟',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(pick(ctx, 'Non', 'لا')),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(pick(ctx, 'Oui', 'نعم')),
            ),
          ],
        ),
      );
      if (r == null) return;
      engine = r;
    }
    if (!context.mounted) return;
    final n = s.used + 1;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          category: Category.auto,
          service: 'OFFRE FIDÉLITÉ · lavage $n sur ${s.washes}',
          lines: [
            OrderLine(
              'Lavage $n sur ${s.washes} (offre fidélité, déjà payé)'
              '${engine ? ' + moteur' : ''}',
              1,
              0,
              code: engine ? 'abo_lavage_moteur' : 'abo_lavage',
            ),
          ],
          details: {
            'vehicule': '${(order['details'] as Map?)?['vehicule'] ?? ''}',
            'offre': ref.id,
          },
          useLoyalty: ref,
          loyaltyEngine: engine,
        ),
      ),
    );
  }
}

class LoyaltyState {
  final int washes, used, engine, engineUsed;
  final DateTime? until;
  final bool expired;
  const LoyaltyState(
    this.washes,
    this.used,
    this.engine,
    this.engineUsed,
    this.until,
    this.expired,
  );
  int get washesLeft => (washes - used).clamp(0, washes);
  int get engineLeft => (engine - engineUsed).clamp(0, engine);
  bool get canUse => !expired && washesLeft > 0;
}

/// Compteur d'une offre fidelite a la date [now].
LoyaltyState loyaltyStatus(Map<String, dynamic> o, DateTime now) {
  final abo = o['abonnement'] as Map? ?? const {};
  int n(Object? v) => (v as num?)?.toInt() ?? 0;
  final created = asDate(o['creeLe']);
  final until = created?.add(const Duration(days: loyaltyDays));
  final expired =
      o['statut'] == 'annulee' || (until != null && now.isAfter(until));
  return LoyaltyState(
    n(abo['lavages']),
    n(o['lavagesUtilises']),
    n(abo['moteur']),
    n(o['moteurUtilise']),
    until,
    expired,
  );
}
