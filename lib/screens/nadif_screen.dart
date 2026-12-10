import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import 'auto_screen.dart' show TotalBar;
import 'checkout_screen.dart';

/// Amana Nadif : canapes, matelas, salle a manger et tapis au m2.
class NadifScreen extends StatefulWidget {
  final ClientLocation? location;
  const NadifScreen({super.key, this.location});

  @override
  State<NadifScreen> createState() => _NadifScreenState();
}

class _NadifScreenState extends State<NadifScreen> {
  final List<int> _qty = List.filled(nadifServices.length, 0);
  final _length = TextEditingController();
  final _width = TextEditingController();

  double _parse(TextEditingController c) =>
      double.tryParse(c.text.replaceAll(',', '.')) ?? 0;

  int get _rug => rugPrice(_parse(_length), _parse(_width));

  int get _total {
    var t = _rug;
    for (var i = 0; i < nadifServices.length; i++) {
      t += _qty[i] * nadifServices[i].price;
    }
    return t;
  }

  @override
  void dispose() {
    _length.dispose();
    _width.dispose();
    super.dispose();
  }

  void _next() {
    final lines = <OrderLine>[
      for (var i = 0; i < nadifServices.length; i++)
        if (_qty[i] > 0)
          OrderLine(nadifServices[i].name.fr, _qty[i], nadifServices[i].price),
      if (_rug > 0)
        OrderLine(
            'Tapis ${_parse(_length)} m x ${_parse(_width)} m', 1, _rug),
    ];
    if (lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr(context, 'nothingSelected'))));
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => CheckoutScreen(
            service: 'Amana Nadif', lines: lines, location: widget.location)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Amana Nadif')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (var i = 0; i < nadifServices.length; i++)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              pick(context, nadifServices[i].name.fr,
                                  nadifServices[i].name.ar),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.navy)),
                          Text(formatPrice(nadifServices[i].price),
                              style: const TextStyle(color: AppColors.muted)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: _qty[i] == 0
                          ? null
                          : () => setState(() => _qty[i]--),
                    ),
                    Text('${_qty[i]}',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    IconButton(
                      icon: const Icon(Icons.add_circle,
                          color: AppColors.orange),
                      onPressed: () => setState(() => _qty[i]++),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      '${tr(context, 'rugs')} · ${formatPrice(rugPricePerM2)} ${tr(context, 'perM2')}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, color: AppColors.navy)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _length,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                              labelText: tr(context, 'length')),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _width,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              InputDecoration(labelText: tr(context, 'width')),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  if (_rug > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(formatPrice(_rug),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.orange)),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: TotalBar(
        caption: 'Amana Nadif',
        total: _total,
        buttonLabel: tr(context, 'next'),
        onPressed: _next,
      ),
    );
  }
}
