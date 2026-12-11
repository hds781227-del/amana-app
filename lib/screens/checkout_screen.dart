import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../catalog.dart';
import '../l10n.dart';
import '../location.dart';
import '../models.dart';
import '../orders.dart';
import '../quartiers.dart';
import '../theme.dart';
import '../ui.dart';
import 'done_screen.dart';
import 'gps_screen.dart';

/// Finalisation : date, adresse (quartier, adresse, repere), paiement.
class CheckoutScreen extends StatefulWidget {
  final Category category;
  final String service;
  final List<OrderLine> lines;
  final bool quote;
  final bool showDataPlan;
  final Map<String, dynamic> details;
  final ClientLocation? location;
  const CheckoutScreen(
      {super.key,
      required this.category,
      required this.service,
      required this.lines,
      this.quote = false,
      this.showDataPlan = false,
      this.details = const {},
      this.location});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  DateTime? _date;
  final _address = TextEditingController();
  final _landmark = TextEditingController();
  String? _quartierId;
  String _quartier = '';
  String _payment = 'especes';
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final c = AppScope.read(context).client ?? const {};
    _quartierId = c['quartierId'] as String?;
    _quartier = '${c['quartier'] ?? ''}';
  }

  @override
  void dispose() {
    _address.dispose();
    _landmark.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final day = await showDatePicker(
        context: context,
        firstDate: now,
        lastDate: now.add(const Duration(days: 90)),
        initialDate: now);
    if (day == null || !mounted) return;
    final time = await showTimePicker(
        context: context, initialTime: const TimeOfDay(hour: 9, minute: 0));
    if (time == null) return;
    setState(() => _date =
        DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  Future<void> _confirm() async {
    if (!_form.currentState!.validate()) return;
    if (_date == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${tr(context, 'date')} : ${tr(context, 'required')}')));
      return;
    }
    final state = AppScope.read(context);
    final sentTitle = widget.quote ? tr(context, 'quoteSent') : tr(context, 'orderSent');
    final sentBody =
        widget.quote ? tr(context, 'quoteSentBody') : tr(context, 'orderSentBody');
    final queued = (tr(context, 'orderQueued'), tr(context, 'orderQueuedBody'));
    final error = tr(context, 'sendError');
    final langue = Localizations.localeOf(context).languageCode;
    setState(() => _sending = true);
    try {
      final (status, numero) = await OrderService.create(
        client: state.client ?? const {},
        category: widget.category,
        service: widget.service,
        lines: widget.lines,
        quote: widget.quote,
        details: widget.details,
        date: _date,
        quartier: _quartier,
        quartierId: _quartierId,
        address: _address.text.trim(),
        landmark: _landmark.text.trim(),
        payment: _payment,
        location: widget.location,
        langue: langue,
      );
      if (!mounted) return;
      final (title, body) =
          status == SendStatus.sent ? (sentTitle, sentBody) : queued;
      Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
              builder: (_) => DoneScreen(title: title, body: '$numero\n\n$body')),
          (r) => r.isFirst);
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
    final d = _date;
    final noGps = widget.location == null;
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
                    Text(widget.service,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, color: AppColors.navy)),
                    const SizedBox(height: 6),
                    if (widget.quote)
                      Text(pick(context, 'Prix sur devis après visite d\'évaluation',
                          'السعر حسب العرض بعد زيارة التقييم'))
                    else
                      PricingTable(
                          lines: [for (final l in widget.lines) l.toMap()],
                          subtotal: pricing.subtotal,
                          discountPercent: pricing.discountPercent,
                          discount: pricing.discount,
                          total: pricing.total),
                  ],
                ),
              ),
            ),
            if (widget.showDataPlan) ...[
              const SizedBox(height: 10),
              const DataPlanNote(),
            ],
            sectionTitle(widget.quote
                ? pick(context, 'Date souhaitée pour la visite', 'الموعد المفضل للزيارة')
                : tr(context, 'date')),
            Card(
              child: ListTile(
                leading: const Icon(Icons.event, color: AppColors.orange),
                title: Text(d == null
                    ? tr(context, 'pickDate')
                    : formatDateTime(context, d)),
                onTap: _pickDate,
              ),
            ),
            sectionTitle(pick(context, 'Adresse d\'intervention', 'عنوان التدخل')),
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
                      labelText: pick(context, 'Quartier', 'الحي')),
                  items: [
                    for (final q in list)
                      DropdownMenuItem(
                          value: q['id'] as String, child: Text('${q['nom']}')),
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
                child: Text('${tr(context, 'yourPosition')} : ${widget.location}',
                    style: const TextStyle(color: AppColors.muted)),
              ),
            TextFormField(
              controller: _address,
              validator: (v) => noGps && (v == null || v.trim().isEmpty)
                  ? pick(context, 'Sans GPS, l\'adresse est obligatoire',
                      'بدون GPS العنوان إلزامي')
                  : null,
              decoration: InputDecoration(
                  labelText: pick(context, 'Adresse (rue, maison…)',
                      'العنوان (الشارع، المنزل…)')),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _landmark,
              decoration: InputDecoration(labelText: tr(context, 'landmark')),
            ),
            if (!widget.quote) ...[
              sectionTitle(tr(context, 'payment')),
              RadioGroup<String>(
                groupValue: _payment,
                onChanged: (v) => setState(() => _payment = v ?? _payment),
                child: Column(children: [
                  for (final e in paymentModes.entries)
                    RadioListTile<String>(
                      value: e.key,
                      activeColor: AppColors.orange,
                      title: Text(L(context, e.value)),
                    ),
                ]),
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
                          strokeWidth: 2.5, color: AppColors.white))
                  : Text(widget.quote
                      ? tr(context, 'requestQuote')
                      : tr(context, 'confirm'))),
        ),
      ),
    );
  }
}
