import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../catalog.dart';
import '../day_choice.dart';
import '../l10n.dart';
import '../location.dart';
import '../models.dart';
import '../orders.dart';
import '../quartiers.dart';
import 'place_picker.dart';
import '../theme.dart';
import '../ui.dart';
import 'done_screen.dart';
import 'searching_screen.dart';
import 'gps_screen.dart';

/// Finalisation : date, adresse (quartier, adresse, repere), paiement.
class CheckoutScreen extends StatefulWidget {
  final Category category;
  final String service;
  final List<OrderLine> lines;
  final bool quote;

  /// Devis avec un montant estime (locaux au m²) : affiche le calcul.
  final bool estimate;
  final bool showDataPlan;
  final Map<String, dynamic> details;
  final ClientLocation? location;

  /// Commande saisie par la direction pour un client qui a telephone.
  final Map<String, dynamic>? phoneClient;

  /// Offre fidelite (71) : champs de l'achat, ou lavage a decompter.
  final Map<String, dynamic> extra;
  final DocumentReference<Map<String, dynamic>>? useLoyalty;
  final bool loyaltyEngine;
  const CheckoutScreen({
    super.key,
    required this.category,
    required this.service,
    required this.lines,
    this.quote = false,
    this.estimate = false,
    this.showDataPlan = false,
    this.details = const {},
    this.location,
    this.phoneClient,
    this.extra = const {},
    this.useLoyalty,
    this.loyaltyEngine = false,
  });

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  DayChoice? _day;
  final _otherDay = TextEditingController();
  final _address = TextEditingController();
  final _landmark = TextEditingController();
  String? _quartierId;
  String _quartier = '';
  String _payment = 'especes';
  bool _sending = false;

  /// Le client est-il sur le lieu de la prestation ? 'ici' ou 'autre'.
  String? _place;

  /// Meilleure position precise prise sur place (remarque 41).
  ClientLocation? _here;

  Map<String, dynamic>? get _phone =>
      widget.phoneClient ?? AppScope.read(context).phoneClient;

  Map<String, dynamic> get _client =>
      _phone ?? AppScope.read(context).client ?? const {};

  @override
  void initState() {
    super.initState();
    final c = _client;
    _quartierId = c['quartierId'] as String?;
    _quartier = '${c['quartier'] ?? ''}';
    // Affine la position en silence pendant que le client remplit.
    if (_phone == null) SilentFix.start(ask: false);
  }

  @override
  void dispose() {
    _address.dispose();
    _otherDay.dispose();
    _landmark.dispose();
    super.dispose();
  }

  void _say(String fr, String ar) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(pick(context, fr, ar))));
  }

  Future<void> _confirm() async {
    if (!_form.currentState!.validate()) return;
    if (widget.lines.length > maxOrderLines) {
      _say(
        'Pas plus de $maxOrderLines prestations par commande : '
            'faites une deuxième commande pour le reste.',
        'لا أكثر من $maxOrderLines خدمة في الطلب الواحد: '
            'قدّم طلبًا ثانيًا للباقي.',
      );
      return;
    }
    final sentTitle = widget.quote
        ? tr(context, 'quoteSent')
        : tr(context, 'orderSent');
    final sentBody = widget.quote
        ? tr(context, 'quoteSentBody')
        : tr(context, 'orderSentBody');
    final queued = (tr(context, 'orderQueued'), tr(context, 'orderQueuedBody'));
    final error = tr(context, 'sendError');
    final langue = Localizations.localeOf(context).languageCode;
    setState(() => _sending = true);
    // Position du telephone (remarque 57) : celle prise sur place, sinon
    // celle affinee en silence ; rien si le client dit que c'est ailleurs.
    final where = _phone != null || _place == 'autre'
        ? null
        : (_place == 'ici' ? _here : null) ?? SilentFix.fresh;
    try {
      final (status, numero) = await OrderService.create(
        client: _client,
        byDirection: _phone != null,
        detectedQuartier: null,
        place: _place ?? (_phone != null ? 'telephone' : 'inconnu'),
        clientPosition: where,
        category: widget.category,
        service: widget.service,
        lines: widget.lines,
        quote: widget.quote,
        details: widget.details,
        date: _day?.date,
        wishedDay: _day == null
            ? null
            : _day!.id == 'autre'
            ? (_otherDay.text.trim().isEmpty ? null : _otherDay.text.trim())
            : _day!.fr,
        quartier: _quartier,
        quartierId: _quartierId,
        address: _address.text.trim(),
        landmark: _landmark.text.trim(),
        payment: _payment,
        location: where,
        langue: langue,
        extra: widget.extra,
        useLoyalty: widget.useLoyalty,
        loyaltyEngine: widget.loyaltyEngine,
      );
      if (!mounted) return;
      final (title, body) = status == SendStatus.sent
          ? (sentTitle, sentBody)
          : queued;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => _phone != null
              ? DoneScreen(title: title, body: '$numero\n\n$body')
              : SearchingScreen(
                  orderId: numero,
                  queued: status != SendStatus.sent,
                ),
        ),
        (r) => r.isFirst,
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      if (e.code == 'permission-denied' && _phone == null) {
        // Refus du serveur : deux commandes trop rapprochees, ou prix
        // differents de ceux de la direction (appli pas a jour).
        _say(
          'Commande refusée. Patientez 30 secondes puis réessayez. '
              'Si cela continue, mettez l\'application à jour.',
          'رُفض الطلب. انتظر 30 ثانية ثم أعد المحاولة. '
              'إذا استمر ذلك، حدّث التطبيق.',
        );
        return;
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$error (${e.code})')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pricing = Pricing.of(widget.category, widget.lines);
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'checkout'))),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.service,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (widget.quote && !widget.estimate)
                      Text(
                        pick(
                          context,
                          'Prix sur devis après visite d\'évaluation',
                          'السعر حسب العرض بعد زيارة التقييم',
                        ),
                      )
                    else ...[
                      if (widget.estimate)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            pick(
                              context,
                              'Estimation : le montant exact sera confirmé après la visite du technicien.',
                              'تقدير: يتم تأكيد المبلغ النهائي بعد زيارة الفني.',
                            ),
                            style: const TextStyle(color: AppColors.muted),
                          ),
                        ),
                      PricingTable(
                        lines: [for (final l in widget.lines) l.toMap()],
                        subtotal: pricing.subtotal,
                        discountPercent: pricing.discountPercent,
                        discount: pricing.discount,
                        total: pricing.total,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (widget.showDataPlan) ...[
              const SizedBox(height: 10),
              const DataPlanNote(),
            ],
            sectionTitle(
              widget.quote
                  ? pick(
                      context,
                      'Jour souhaité pour la visite (facultatif)',
                      'اليوم المفضل للزيارة (اختياري)',
                    )
                  : pick(
                      context,
                      'Jour souhaité (facultatif)',
                      'اليوم المفضل (اختياري)',
                    ),
            ),
            DropdownButtonFormField<String>(
              initialValue: _day?.id,
              isExpanded: true,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.event, color: AppColors.orange),
                hintText: pick(context, 'Choisir un jour', 'اختر يومًا'),
              ),
              items: [
                for (final c in dayChoices(DateTime.now()))
                  DropdownMenuItem(
                    value: c.id,
                    child: Text(pick(context, c.fr, c.ar)),
                  ),
              ],
              onChanged: (v) => setState(
                () =>
                    _day = dayChoices(DateTime.now())
                        .where((c) => c.id == v)
                        .firstOrNull,
              ),
            ),
            if (_day?.id == 'autre')
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextField(
                  controller: _otherDay,
                  maxLength: 80,
                  decoration: InputDecoration(
                    labelText: pick(context, 'Quel jour ?', 'أي يوم؟'),
                    hintText: pick(
                      context,
                      'Ex. : samedi prochain, fin du mois…',
                      'مثال: السبت القادم، نهاية الشهر…',
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                pick(
                  context,
                  'L\'heure de passage vous sera communiquée par notre équipe.',
                  'سيبلغك فريقنا بموعد المرور.',
                ),
                style: const TextStyle(color: AppColors.muted),
              ),
            ),
            sectionTitle(
              pick(context, 'Adresse d\'intervention', 'عنوان التدخل'),
            ),
            StreamBuilder<List<Map<String, dynamic>>>(
              stream: QuartierService.active(),
              builder: (context, snap) {
                final list = snap.data ?? const [];
                final known = list.any((q) => q['id'] == _quartierId);
                return DropdownButtonFormField<String>(
                  initialValue: known ? _quartierId : null,
                  isExpanded: true,
                  hint: Text(_quartier),
                  decoration: InputDecoration(
                    labelText: pick(context, 'Quartier', 'الحي'),
                  ),
                  items: [
                    for (final q in list)
                      DropdownMenuItem(
                        value: q['id'] as String,
                        child: Text('${q['nom']}'),
                      ),
                  ],
                  validator: (_) =>
                      _quartier.isEmpty ? tr(context, 'required') : null,
                  onChanged: (v) => setState(() {
                    _quartierId = v;
                    _quartier =
                        '${list.firstWhere((q) => q['id'] == v)['nom']}';
                  }),
                );
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              maxLines: 2,
              minLines: 1,
              maxLength: 300,
              decoration: InputDecoration(
                labelText: pick(
                  context,
                  'Adresse d\'intervention (facultatif)',
                  'عنوان التدخل (اختياري)',
                ),
                hintText: pick(
                  context,
                  'Ex. : à la maison, rue de l\'école, portail bleu',
                  'مثال: في المنزل، شارع المدرسة، البوابة الزرقاء',
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _landmark,
              maxLength: 300,
              decoration: InputDecoration(labelText: tr(context, 'landmark')),
            ),
            if (_phone == null) ...[
              const SizedBox(height: 16),
              Text(
                pick(
                  context,
                  'Êtes-vous en ce moment sur le lieu de la prestation ? (facultatif)',
                  'هل أنت الآن في مكان الخدمة؟ (اختياري)',
                ),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy,
                ),
              ),
              RadioGroup<String>(
                groupValue: _place,
                onChanged: (v) => setState(() {
                  _place = v;
                  if (v != 'ici') _here = null;
                }),
                child: Column(
                  children: [
                    RadioListTile<String>(
                      value: 'ici',
                      activeColor: AppColors.orange,
                      title: Text(
                        pick(context, 'Oui, j\'y suis', 'نعم، أنا هناك'),
                      ),
                      subtitle: Text(
                        pick(
                          context,
                          'Nous enregistrons votre position pour que l\'équipe vous trouve.',
                          'نسجل موقعك ليجدك الفريق.',
                        ),
                      ),
                    ),
                    RadioListTile<String>(
                      value: 'autre',
                      activeColor: AppColors.orange,
                      title: Text(
                        pick(
                          context,
                          'Non, c\'est ailleurs',
                          'لا، في مكان آخر',
                        ),
                      ),
                      subtitle: Text(
                        pick(
                          context,
                          'L\'équipe vous appellera pour se repérer.',
                          'سيتصل بك الفريق لتحديد المكان.',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_place == 'ici') PrecisePosition(onChanged: (p) => _here = p),
            ],
            if (!widget.quote) ...[
              sectionTitle(tr(context, 'payment')),
              RadioGroup<String>(
                groupValue: _payment,
                onChanged: (v) => setState(() => _payment = v ?? _payment),
                child: Column(
                  children: [
                    for (final e in paymentModes.entries)
                      RadioListTile<String>(
                        value: e.key,
                        activeColor: AppColors.orange,
                        title: Text(L(context, e.value)),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ElevatedButton(
            onPressed: _sending ? null : _confirm,
            child: _sending
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.white,
                    ),
                  )
                : Text(
                    widget.quote
                        ? tr(context, 'requestQuote')
                        : tr(context, 'confirm'),
                  ),
          ),
        ),
      ),
    );
  }
}
