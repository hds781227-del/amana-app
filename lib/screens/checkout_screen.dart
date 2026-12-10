import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../client_profile.dart';
import '../l10n.dart';
import '../location.dart';
import '../orders.dart';
import '../theme.dart';
import 'done_screen.dart';

enum PaymentMethod { cash, airtel, moov }

const _paymentCodes = {
  PaymentMethod.cash: 'especes',
  PaymentMethod.airtel: 'airtel',
  PaymentMethod.moov: 'moov',
};

/// Recapitulatif : client, date, repere, mode de paiement, confirmation.
class CheckoutScreen extends StatefulWidget {
  final String service;
  final List<OrderLine> lines;
  final ClientLocation? location;
  const CheckoutScreen(
      {super.key, required this.service, required this.lines, this.location});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  DateTime? _date;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _landmark = TextEditingController();
  PaymentMethod _payment = PaymentMethod.cash;
  bool _sending = false;

  int get _total => widget.lines.fold(0, (s, l) => s + l.total);

  @override
  void initState() {
    super.initState();
    ClientProfile.load().then((p) {
      if (!mounted) return;
      if (_name.text.isEmpty) _name.text = p.$1;
      if (_phone.text.isEmpty) _phone.text = p.$2;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _landmark.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final day = await showDatePicker(
        context: context,
        firstDate: now,
        lastDate: now.add(const Duration(days: 60)),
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
    final date = _date;
    if (date == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${tr(context, 'date')} : ${tr(context, 'required')}')));
      return;
    }
    final texts = (
      sent: (tr(context, 'orderSent'), tr(context, 'orderSentBody')),
      queued: (tr(context, 'orderQueued'), tr(context, 'orderQueuedBody')),
      error: tr(context, 'sendError'),
    );
    final langue = Localizations.localeOf(context).languageCode;
    final name = _name.text.trim(), phone = _phone.text.trim();
    setState(() => _sending = true);
    SendStatus status;
    try {
      await ClientProfile.save(name, phone);
      status = await OrderService.sendOrder(
        service: widget.service,
        lines: widget.lines,
        date: date,
        name: name,
        phone: phone,
        landmark: _landmark.text.trim(),
        payment: _paymentCodes[_payment]!,
        location: widget.location,
        langue: langue,
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${texts.error} (${e.code})')));
      return;
    }
    if (!mounted) return;
    final (title, body) =
        status == SendStatus.sent ? texts.sent : texts.queued;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => DoneScreen(title: title, body: body)),
        (r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final d = _date;
    final loc = MaterialLocalizations.of(context);
    final dateText = d == null
        ? tr(context, 'pickDate')
        : '${loc.formatFullDate(d)} · '
            '${loc.formatTimeOfDay(TimeOfDay.fromDateTime(d))}';
    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? tr(context, 'required') : null;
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
                            fontWeight: FontWeight.w700,
                            color: AppColors.navy)),
                    const Divider(),
                    for (final l in widget.lines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          Expanded(
                              child: Text(l.quantity > 1
                                  ? '${l.quantity} × ${l.label}'
                                  : l.label)),
                          Text(formatPrice(l.total)),
                        ]),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
                controller: _name,
                validator: required,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr(context, 'name'))),
            const SizedBox(height: 12),
            TextFormField(
                controller: _phone,
                validator: required,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: tr(context, 'phone'))),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.event, color: AppColors.orange),
                title: Text(tr(context, 'date')),
                subtitle: Text(dateText),
                onTap: _pickDate,
              ),
            ),
            const SizedBox(height: 12),
            if (widget.location != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                    '${tr(context, 'yourPosition')} : ${widget.location}',
                    style: const TextStyle(color: AppColors.muted)),
              ),
            TextFormField(
              controller: _landmark,
              decoration: InputDecoration(labelText: tr(context, 'landmark')),
            ),
            const SizedBox(height: 16),
            Text(tr(context, 'payment'),
                style: const TextStyle(fontWeight: FontWeight.w700)),
            RadioGroup<PaymentMethod>(
              groupValue: _payment,
              onChanged: (v) => setState(() => _payment = v ?? _payment),
              child: Column(children: [
                for (final (m, key) in const [
                  (PaymentMethod.cash, 'cash'),
                  (PaymentMethod.airtel, 'airtel'),
                  (PaymentMethod.moov, 'moov'),
                ])
                  RadioListTile<PaymentMethod>(
                    value: m,
                    activeColor: AppColors.orange,
                    title: Text(tr(context, key)),
                  ),
              ]),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                Expanded(child: Text(tr(context, 'total'))),
                Text(formatPrice(_total),
                    style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy)),
              ]),
              const SizedBox(height: 10),
              ElevatedButton(
                  onPressed: _sending ? null : _confirm,
                  child: _sending
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: AppColors.white))
                      : Text(tr(context, 'confirm'))),
            ],
          ),
        ),
      ),
    );
  }
}
