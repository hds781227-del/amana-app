import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../catalog.dart';
import '../day_choice.dart';
import '../l10n.dart';
import '../location.dart';
import '../models.dart';
import '../orders.dart';
import '../quartier_detect.dart';
import '../quartiers.dart';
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

  /// Quartier ou se trouve le telephone, et choix du client si different.
  DetectedQuartier? _detected;
  bool _detecting = false;
  String? _place; // 'ici' ou 'autre'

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
    final loc = widget.location;
    if (loc != null && _phone == null) {
      _detecting = true;
      QuartierService.active().first
          .then((list) => detectQuartier(loc, list))
          .then((d) {
            if (mounted) {
              setState(() {
                _detected = d;
                _detecting = false;
              });
            }
          })
          .catchError((_) {
            if (mounted) setState(() => _detecting = false);
          });
    }
  }

  bool get _mismatch =>
      _detected != null &&
      normalizeName(_detected!.nom) != normalizeName(_quartier);

  /// Position envoyee pour l'intervention : seulement si la prestation a
  /// lieu la ou se trouve le telephone.
  ClientLocation? get _interventionLocation =>
      _phone != null || _place == 'autre' ? null : widget.location;

  void _chooseHere() => setState(() {
    _place = 'ici';
    if (_detected != null) {
      _quartier = _detected!.nom;
      _quartierId = _detected!.id;
    }
  });

  @override
  void dispose() {
    _address.dispose();
    _otherDay.dispose();
    _landmark.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (!_form.currentState!.validate()) return;
    if (_mismatch && _place == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pick(
              context,
              'Indiquez où a lieu la prestation : ici ou à une autre adresse.',
              'حدد مكان الخدمة: هنا أو في عنوان آخر.',
            ),
          ),
        ),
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
    // Position fraiche et precise au moment d'envoyer (remarque 39).
    ClientLocation? fresh;
    if (_phone == null) {
      try {
        fresh = await detectLocation(ask: false)
            .timeout(const Duration(seconds: 25), onTimeout: () => null);
      } catch (_) {}
    }
    final phonePos = fresh ?? widget.location;
    final where = _phone != null || _place == 'autre' ? null : phonePos;
    try {
      final (status, numero) = await OrderService.create(
        client: _client,
        byDirection: _phone != null,
        detectedQuartier: _detected?.nom,
        place: _place ?? (_phone != null ? 'telephone' : 'ici'),
        clientPosition: phonePos,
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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$error (${e.code})')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pricing = Pricing.of(widget.category, widget.lines);
    final noGps = _interventionLocation == null;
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
            if (_detecting)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  pick(
                    context,
                    'Vérification de votre quartier…',
                    'جارٍ التحقق من حيّك…',
                  ),
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
            if (_detected != null && !_mismatch && _place == null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  pick(
                    context,
                    '✓ Position GPS confirmée : ${_detected!.nom}',
                    '✓ تم تأكيد الموقع: ${_detected!.nom}',
                  ),
                  style: const TextStyle(
                    color: Color(0xFF2E7D4F),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (_mismatch || _place != null && _detected != null)
              Card(
                color: const Color(0xFFFFF3E0),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pick(
                          context,
                          'Votre téléphone est à : ${_detected!.nom}',
                          'هاتفك موجود في: ${_detected!.nom}',
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy,
                        ),
                      ),
                      Text(
                        pick(context, 'La prestation a lieu :', 'مكان الخدمة:'),
                      ),
                      RadioGroup<String>(
                        groupValue: _place,
                        onChanged: (v) => v == 'ici'
                            ? _chooseHere()
                            : setState(() => _place = v),
                        child: Column(
                          children: [
                            RadioListTile<String>(
                              value: 'ici',
                              dense: true,
                              activeColor: AppColors.orange,
                              title: Text(
                                pick(
                                  context,
                                  'Ici (${_detected!.nom})',
                                  'هنا (${_detected!.nom})',
                                ),
                              ),
                              subtitle: Text(
                                pick(
                                  context,
                                  "L'équipe viendra à ma position GPS",
                                  'سيأتي الفريق إلى موقعي',
                                ),
                              ),
                            ),
                            RadioListTile<String>(
                              value: 'autre',
                              dense: true,
                              activeColor: AppColors.orange,
                              title: Text(
                                pick(
                                  context,
                                  'À une autre adresse',
                                  'في عنوان آخر',
                                ),
                              ),
                              subtitle: Text(
                                pick(
                                  context,
                                  'Ex. : je suis au bureau, la prestation est à la maison',
                                  'مثال: أنا في المكتب والخدمة في المنزل',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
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
            if (!noGps)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '${tr(context, 'yourPosition')} : $_interventionLocation',
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
            TextFormField(
              controller: _address,
              validator: (v) => noGps && (v == null || v.trim().isEmpty)
                  ? pick(
                      context,
                      'Sans GPS, l\'adresse est obligatoire',
                      'بدون GPS العنوان إلزامي',
                    )
                  : null,
              decoration: InputDecoration(
                labelText: pick(
                  context,
                  'Adresse (rue, maison…)',
                  'العنوان (الشارع، المنزل…)',
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _landmark,
              validator: (v) => noGps && (v == null || v.trim().isEmpty)
                  ? pick(
                      context,
                      'Sans GPS, un repère est obligatoire',
                      'بدون GPS العلامة المميزة إلزامية',
                    )
                  : null,
              decoration: InputDecoration(labelText: tr(context, 'landmark')),
            ),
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
