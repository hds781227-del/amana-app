import 'package:material_ui/material_ui.dart';

import '../admin/admin_login.dart';
import '../app_state.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import 'auto_screen.dart';
import 'chantier_screen.dart';
import 'gps_screen.dart';
import 'nadif_screen.dart';

/// Accueil client : position detectee + les quatre univers de services.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ClientLocation? _location;
  bool _locating = true;

  @override
  void initState() {
    super.initState();
    _locate();
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    ClientLocation? loc;
    try {
      loc = await detectLocation();
    } catch (_) {
      loc = null;
    }
    if (!mounted) return;
    setState(() {
      _location = loc;
      _locating = false;
    });
  }

  void _open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  void _showSettings() {
    final state = AppScope.of(context);
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(tr(context, 'language'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            for (final (code, label) in const [
              ('fr', 'Français'),
              ('ar', 'العربية')
            ])
              ListTile(
                title: Text(label),
                trailing: state.lang == code
                    ? const Icon(Icons.check, color: AppColors.orange)
                    : null,
                onTap: () {
                  state.setLanguage(code);
                  Navigator.pop(ctx);
                },
              ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined,
                  color: AppColors.navy),
              title: Text(tr(context, 'admin')),
              onTap: () {
                Navigator.pop(ctx);
                openAdmin(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = _location;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 96,
        title: Text(tr(context, 'homeTitle'),
            maxLines: 2,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: tr(context, 'settings'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: _showSettings,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.my_location, color: AppColors.orange),
              title: Text(
                _locating
                    ? tr(context, 'locating')
                    : loc == null
                        ? tr(context, 'locationOff')
                        : tr(context, 'yourPosition'),
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              subtitle: loc == null
                  ? null
                  : Text(loc.toString(),
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navy)),
              trailing: _locating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : IconButton(
                      tooltip: tr(context, 'retry'),
                      icon: const Icon(Icons.refresh),
                      onPressed: _locate),
            ),
          ),
          const SizedBox(height: 20),
          Text(tr(context, 'ourServices'),
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navy)),
          const SizedBox(height: 10),
          _ServiceCard(
            icon: Icons.directions_car,
            color: AppColors.navy,
            title: 'Auto detailing',
            subtitle: pick(context, 'Intérieur, extérieur, moteur, châssis',
                'داخلي، خارجي، محرك، هيكل'),
            onTap: () => _open(AutoScreen(location: loc)),
          ),
          _ServiceCard(
            icon: Icons.weekend,
            color: AppColors.orange,
            title: 'Amana Nadif',
            subtitle: pick(context, 'Canapés, matelas, salle à manger, tapis',
                'كنب، مراتب، طاولة طعام، سجاد'),
            onTap: () => _open(NadifScreen(location: loc)),
          ),
          _ServiceCard(
            icon: Icons.apartment,
            color: AppColors.muted,
            title: pick(context, 'Nettoyage de chantier', 'تنظيف الورشات'),
            subtitle: tr(context, 'onQuote'),
            onTap: () => _open(ChantierScreen(location: loc)),
          ),
          _ServiceCard(
            icon: Icons.gps_fixed,
            color: AppColors.navy,
            title: pick(context, 'Installation GPS', 'تركيب GPS'),
            subtitle: pick(context, 'Voiture et moto', 'سيارة ودراجة نارية'),
            onTap: () => _open(GpsScreen(location: loc)),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(tr(context, 'slogan'),
                style: const TextStyle(
                    color: AppColors.orange,
                    fontWeight: FontWeight.w700,
                    fontStyle: FontStyle.italic)),
          ),
        ],
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _ServiceCard(
      {required this.icon,
      required this.color,
      required this.title,
      required this.subtitle,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        onTap: onTap,
        leading: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: AppColors.white, size: 28),
        ),
        title: Text(title,
            style: const TextStyle(
                fontWeight: FontWeight.w700, color: AppColors.navy)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}
