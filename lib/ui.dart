import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'catalog.dart';
import 'company.dart';
import 'finance.dart';
import 'l10n.dart';
import 'models.dart';
import 'theme.dart';

String L(BuildContext context, Label l) => pick(context, l.fr, l.ar);

String statusText(BuildContext context, Object? s) {
  final l = statusLabels[s];
  return l == null ? '$s' : L(context, l);
}

Color statusColor(Object? s) => switch (s) {
  'nouvelle' || 'attente_affectation' => AppColors.orange,
  'affectee' || 'acceptee' => AppColors.navy,
  'en_route' || 'arrivee' || 'en_cours' => const Color(0xFF2E7BCF),
  'terminee' => const Color(0xFF2E7D4F),
  'absent' => const Color(0xFFB71C1C),
  _ => AppColors.muted,
};

class StatusChip extends StatelessWidget {
  final Object? status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: statusColor(status),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      statusText(context, status),
      style: const TextStyle(
        color: AppColors.white,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

String formatDateTime(BuildContext context, Object? v) {
  final d = asDate(v);
  if (d == null) return '—';
  final l = MaterialLocalizations.of(context);
  // Date seule (sans heure) : le client choisit un jour, l'heure de passage
  // est donnee ensuite par l'equipe.
  if (d.hour == 0 && d.minute == 0) return l.formatShortDate(d);
  return '${l.formatShortDate(d)} · ${l.formatTimeOfDay(TimeOfDay.fromDateTime(d))}';
}

/// Quand : jour souhaite par le client (facultatif) et heure de passage
/// annoncee par l'equipe (facultative).
String whenText(BuildContext context, Map<String, dynamic> o) {
  final parts = <String>[];
  final wish = '${o['jourSouhaite'] ?? ''}';
  if (wish.isNotEmpty) {
    parts.add(wish);
  } else if (asDate(o['dateIntervention']) != null) {
    parts.add(formatDateTime(context, o['dateIntervention']));
  }
  final h = '${o['heurePassage'] ?? ''}';
  if (h.isNotEmpty) {
    parts.add(pick(context, 'passage à $h', 'المرور الساعة $h'));
  }
  return parts.isEmpty
      ? pick(context, 'Jour à convenir', 'اليوم يُتفق عليه')
      : parts.join(' · ');
}

String formatDay(BuildContext context, Object? v) {
  final d = asDate(v);
  return d == null ? '—' : MaterialLocalizations.of(context).formatShortDate(d);
}

Future<void> openUri(BuildContext context, Uri uri) async {
  bool ok = false;
  try {
    ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(uri.toString())));
  }
}

/// Numero au format international +235 pour les appels et WhatsApp.
String intlPhone(String raw) {
  var p = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  if (p.startsWith('00')) p = '+${p.substring(2)}';
  if (!p.startsWith('+')) p = '+235$p';
  return p;
}

Future<void> callPhone(BuildContext context, String phone) =>
    openUri(context, Uri(scheme: 'tel', path: intlPhone(phone)));

Future<void> openWhatsApp(
  BuildContext context,
  String phone, [
  String text = '',
]) => openUri(
  context,
  Uri.parse(
    'https://wa.me/${intlPhone(phone).replaceAll('+', '')}'
    '${text.isEmpty ? '' : '?text=${Uri.encodeComponent(text)}'}',
  ),
);

Future<void> openRoute(BuildContext context, Map<String, dynamic>? pos) async {
  if (pos == null) return;
  await openUri(
    context,
    Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${pos['lat']},${pos['lng']}',
    ),
  );
}

/// Ligne libelle / valeur dans une fiche.
Widget infoRow(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 130,
        child: Text(label, style: const TextStyle(color: AppColors.muted)),
      ),
      Expanded(
        child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    ],
  ),
);

Widget sectionTitle(String text) => Padding(
  padding: const EdgeInsets.only(top: 16, bottom: 8),
  child: Text(
    text,
    style: const TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w700,
      color: AppColors.navy,
    ),
  ),
);

/// Detail des montants : lignes, sous-total, reduction, total.
class PricingTable extends StatelessWidget {
  final List<Map<String, dynamic>> lines;
  final int subtotal;
  final int discountPercent;
  final int discount;
  final int total;
  const PricingTable({
    super.key,
    required this.lines,
    required this.subtotal,
    required this.discountPercent,
    required this.discount,
    required this.total,
  });

  factory PricingTable.fromOrder(Map<String, dynamic> o) => PricingTable(
    lines: ((o['lignes'] as List?) ?? const []).cast<Map<String, dynamic>>(),
    subtotal:
        (o['sousTotal'] as num?)?.toInt() ?? (o['total'] as num?)?.toInt() ?? 0,
    discountPercent: (o['reductionPct'] as num?)?.toInt() ?? 0,
    discount: (o['reduction'] as num?)?.toInt() ?? 0,
    total: (o['total'] as num?)?.toInt() ?? 0,
  );

  @override
  Widget build(BuildContext context) {
    Widget row(String a, String b, {bool bold = false, Color? color}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  a,
                  style: TextStyle(
                    fontWeight: bold ? FontWeight.w700 : null,
                    color: color,
                  ),
                ),
              ),
              Text(
                b,
                style: TextStyle(
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                  fontSize: bold ? 18 : null,
                  color: color ?? AppColors.navy,
                ),
              ),
            ],
          ),
        );
    return Column(
      children: [
        for (final l in lines)
          row(
            (l['quantite'] ?? 1) != 1
                ? '${l['quantite']} × ${l['libelle']}'
                : '${l['libelle']}',
            formatPrice(
              ((l['quantite'] ?? 1) as num).toInt() *
                  ((l['prixUnitaire'] ?? 0) as num).toInt(),
            ),
          ),
        if (discountPercent > 0) ...[
          const Divider(),
          row(
            pick(context, 'Total avant réduction', 'المجموع قبل الخصم'),
            formatPrice(subtotal),
          ),
          row(
            pick(
              context,
              'Réduction $discountPercent %',
              'خصم $discountPercent٪',
            ),
            '− ${formatPrice(discount)}',
            color: const Color(0xFF2E7D32),
          ),
        ],
        const Divider(),
        row(
          pick(context, 'Montant à payer', 'المبلغ المطلوب'),
          formatPrice(total),
          bold: true,
        ),
      ],
    );
  }
}

/// Montant a afficher pour une commande : prix, devis confirme,
/// estimation (locaux au m²) ou « sur devis ».
String amountText(BuildContext context, Map<String, dynamic> o) {
  if (o['surDevis'] == true && o['montantDevis'] == null) {
    final est = (o['total'] as num?)?.toInt() ?? 0;
    return est > 0
        ? pick(
            context,
            'Estimation ${formatPrice(est)} (à confirmer)',
            'تقدير ${formatPrice(est)} (للتأكيد)',
          )
        : tr(context, 'onQuote');
  }
  return formatPrice(billable(o));
}

/// Bloc des montants d'une commande, y compris devis et estimation.
Widget orderAmounts(BuildContext context, Map<String, dynamic> o) {
  if (o['surDevis'] != true) return PricingTable.fromOrder(o);
  final est = (o['total'] as num?)?.toInt() ?? 0;
  final quote = (o['montantDevis'] as num?)?.toInt();
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (est > 0) ...[
        Text(
          pick(context, 'Estimation', 'تقدير'),
          style: const TextStyle(color: AppColors.muted),
        ),
        PricingTable.fromOrder(o),
        const SizedBox(height: 8),
      ],
      infoRow(
        pick(context, 'Montant confirmé', 'المبلغ المؤكد'),
        quote == null
            ? pick(context, 'À confirmer après la visite', 'يؤكد بعد الزيارة')
            : formatPrice(quote),
      ),
    ],
  );
}

/// Bandeau "Nettoyage professionnel" bien visible (14/12).
class ProCleaningBanner extends StatelessWidget {
  const ProCleaningBanner({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
    decoration: BoxDecoration(
      color: AppColors.navy,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        Text(
          pick(context, 'NETTOYAGE PROFESSIONNEL', 'تنظيف احترافي'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 24,
            letterSpacing: 0.5,
            fontWeight: FontWeight.w900,
            color: AppColors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          pick(
            context,
            'Canapés · Matelas · Tapis · Bureaux · Auto detailing',
            'الكنب · المراتب · السجاد · المكاتب · تنظيف السيارات',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.orange,
          ),
        ),
      ],
    ),
  );
}

/// "60 05 79 78" pour l'affichage.
String localPhone(String p) {
  final d = p.replaceAll(RegExp(r'\D'), '');
  final local = d.startsWith('235') && d.length > 8 ? d.substring(3) : d;
  return [
    for (var i = 0; i < local.length; i += 2)
      local.substring(i, i + 2 > local.length ? local.length : i + 2),
  ].join(' ');
}

/// Nos 3 numeros, chacun avec Appeler et WhatsApp (remarque 55).
Future<void> showContacts(BuildContext context, [String text = '']) =>
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                pick(ctx, 'Nous contacter', 'اتصل بنا'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 8),
              for (final p in CompanyInfo.current.phones)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          localPhone(p),
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton.filled(
                        tooltip: pick(ctx, 'Appeler', 'اتصال'),
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.navy,
                        ),
                        onPressed: () => callPhone(ctx, p),
                        icon: const Icon(Icons.phone),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'WhatsApp',
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFF25D366),
                        ),
                        onPressed: () => openWhatsApp(ctx, p, text),
                        icon: const Icon(Icons.chat),
                      ),
                    ],
                  ),
                ),
              const Divider(height: 20),
              const FindUsButtons(),
            ],
          ),
        ),
      ),
    );

/// Bouton retour sur l'ecran principal (remarque 64) : un appui affiche
/// « Appuyez encore pour quitter », un second appui (2 s) ferme l'appli.
/// Sur les autres pages, retour = page precedente (comportement normal).
class DoubleBackToExit extends StatefulWidget {
  final Widget child;
  const DoubleBackToExit({super.key, required this.child});

  @override
  State<DoubleBackToExit> createState() => _DoubleBackToExitState();
}

class _DoubleBackToExitState extends State<DoubleBackToExit> {
  DateTime? _last;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) return;
      final now = DateTime.now();
      if (_last != null &&
          now.difference(_last!) < const Duration(seconds: 2)) {
        SystemNavigator.pop();
        return;
      }
      _last = now;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(
              pick(
                context,
                'Appuyez encore sur retour pour quitter',
                'اضغط مرة أخرى للخروج',
              ),
            ),
          ),
        );
    },
    child: widget.child,
  );
}

/// « Nous trouver » (itineraire Google Maps) et notre page TikTok
/// (remarques 70 et 72). Adresse et liens modifiables par la direction.
class FindUsButtons extends StatelessWidget {
  const FindUsButtons({super.key});

  @override
  Widget build(BuildContext context) => CompanyBuilder(
    builder: (context, c) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  foregroundColor: AppColors.navy,
                ),
                onPressed: () => openUri(context, Uri.parse(c.mapsUrl)),
                icon: const Icon(Icons.place, color: AppColors.orange),
                label: Text(pick(context, 'Nous trouver', 'موقعنا')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  foregroundColor: Colors.black,
                ),
                onPressed: () => openUri(context, Uri.parse(c.tiktok)),
                icon: const Icon(Icons.music_note),
                label: Text(pick(context, 'Nos vidéos TikTok', 'فيديوهاتنا')),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            c.address,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
        ),
      ],
    ),
  );
}
