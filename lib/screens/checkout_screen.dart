import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../l10n.dart';
import '../location.dart';
import '../orders.dart';
import '../theme.dart';
import 'done_screen.dart';

enum PaymentMethod { cash, airtel, moov }

/// Recapitulatif : date, repere, mode de paiement, confirmation.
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
  DateTime? _date;
  final _landmark = TextEditingController();
  PaymentMethod _payment = PaymentMethod.cash;
  bool _sending = false;

  int get _total => widget.lines.fold(0, (s, l) => s + l.total);

  @override
  void dispose() {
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
    final date = _date;
    if (date == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${tr(context, 'date')} : ${tr(context, 'required')}')));
      return;
    }
    final title = tr(context, 'orderSent');
    final body = tr(context, 'orderSentBody');
    final error = tr(context, 'sendError');
    final langue = Localizations.localeOf(context).languageCode;
    setState(() => _sending = true);
    try {
      await OrderService.sendOrder(
        service: widget.service,
        lines: widget.lines,
        date: date,
        landmark: _landmark.text.trim(),
        payment: const {
          PaymentMethod.cash: 'especes',
          PaymentMethod.airtel: 'airtel',
          PaymentMethod.moov: 'moov',
        }[_payment]!,
        location: widget.location,
        langue: langue,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => DoneScreen(title: title, body: body)),
        (r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final d = _date;
    final dateText = d == null
        ? tr(context, 'pickDate')
        : '${MaterialLocalizations.of(context).formatFullDate(d)} · '
            '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(d))}';
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'checkout'))),
      body: ListView(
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
          TextField(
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
                  child: Text(tr(context, 'confirm'))),
            ],
          ),
        ),
      ),
    );
  }
}
