import 'package:material_ui/material_ui.dart';

import '../catalog.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import 'auto_screen.dart' show TotalBar;
import 'checkout_screen.dart';

/// Installation GPS voiture ou moto.
class GpsScreen extends StatefulWidget {
  final ClientLocation? location;
  const GpsScreen({super.key, this.location});

  @override
  State<GpsScreen> createState() => _GpsScreenState();
}

class _GpsScreenState extends State<GpsScreen> {
  int _choice = 0;

  @override
  Widget build(BuildContext context) {
    final s = gpsServices[_choice];
    return Scaffold(
      appBar: AppBar(title: Text(pick(context, 'Installation GPS', 'تركيب GPS'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          RadioGroup<int>(
            groupValue: _choice,
            onChanged: (v) => setState(() => _choice = v ?? 0),
            child: Column(
              children: [
                for (var i = 0; i < gpsServices.length; i++)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: RadioListTile<int>(
                      value: i,
                      activeColor: AppColors.orange,
                      title: Text(pick(context, gpsServices[i].name.fr,
                          gpsServices[i].name.ar)),
                      secondary: Text(formatPrice(gpsServices[i].price),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: const Color(0xFFFFF4E8),
                borderRadius: BorderRadius.circular(12)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, color: AppColors.orange),
                const SizedBox(width: 10),
                Expanded(child: Text(tr(context, 'gpsNote'))),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: TotalBar(
        caption: pick(context, s.name.fr, s.name.ar),
        total: s.price,
        buttonLabel: tr(context, 'next'),
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => CheckoutScreen(
                service: 'Installation GPS',
                lines: [OrderLine(s.name.fr, 1, s.price)],
                location: widget.location))),
      ),
    );
  }
}
