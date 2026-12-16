import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../catalog.dart';
import '../icons.dart';
import '../l10n.dart';
import '../location.dart';
import '../quartier_detect.dart';
import '../quartiers.dart';
import '../models.dart';
import '../theme.dart';
import '../ui.dart';
import 'auto_screen.dart';
import 'gps_screen.dart';
import 'my_orders_screen.dart';
import 'nadif_screen.dart';
import 'other_services_screen.dart';
import 'register_screen.dart';
import '../staff/staff_login.dart';

/// Accueil client : position, quatre categories, contact.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  ClientLocation? _location;
  DetectedQuartier? _detected;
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
    } catch (_) {}
    DetectedQuartier? det;
    if (loc != null) {
      try {
        det = await detectQuartier(loc, await QuartierService.active().first);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _location = loc;
      _detected = det;
      _locating = false;
    });
  }

  void _open(Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  void _settings() {
    final state = AppScope.read(context);
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                tr(context, 'language'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            for (final (code, label) in const [
              ('fr', 'Français'),
              ('ar', 'العربية'),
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
              leading: const Icon(Icons.person_outline),
              title: Text(pick(context, 'Mon profil', 'ملفي')),
              onTap: () {
                Navigator.pop(ctx);
                _open(const RegisterScreen(edit: true));
              },
            ),
            ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text(
                pick(
                  context,
                  'Espace équipes et direction',
                  'فضاء الفرق والإدارة',
                ),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _open(const StaffLoginScreen());
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: Text(
                pick(context, 'Se déconnecter', 'تسجيل الخروج'),
                style: const TextStyle(color: Colors.red),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (d) => AlertDialog(
                    title: Text(
                      pick(context, 'Se déconnecter ?', 'تسجيل الخروج؟'),
                    ),
                    content: Text(
                      pick(
                        context,
                        'Vos commandes restent enregistrées chez AMANA NADIF. '
                            'Mais sans SMS, ce compte est lié à ce téléphone : '
                            'en revenant, vous vous réinscrirez et vous ne verrez plus '
                            "l'historique de vos anciennes commandes dans l'appli.",
                        'تبقى طلباتك مسجلة لدى أمانة نظيف. لكن هذا الحساب مرتبط بهذا الهاتف: '
                            'عند العودة ستسجل من جديد ولن ترى سجل طلباتك السابقة في التطبيق.',
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(d, false),
                        child: Text(pick(context, 'Annuler', 'إلغاء')),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(d, true),
                        child: Text(
                          pick(context, 'Se déconnecter', 'تسجيل الخروج'),
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                );
                if (ok == true) await state.signOut();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final client = state.client ?? const {};
    final loc = _location;
    Widget cat(Category c, String sub, Widget screen) => Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        onTap: () => _open(screen),
        leading: ServiceIcon(categoryIcons[c]!, size: 54),
        title: Text(
          L(context, categoryLabels[c]!),
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.navy,
          ),
        ),
        subtitle: Text(sub),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'AMANA NADIF',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: pick(context, 'Mes commandes', 'طلباتي'),
            icon: const Icon(Icons.receipt_long),
            onPressed: () => _open(const MyOrdersScreen()),
          ),
          IconButton(
            tooltip: tr(context, 'settings'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: _settings,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            pick(
              context,
              'Bonjour ${client['nom'] ?? ''}',
              'مرحبًا ${client['nom'] ?? ''}',
            ),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 8),
          const ProCleaningBanner(),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.my_location, color: AppColors.orange),
              title: Text(
                _locating
                    ? tr(context, 'locating')
                    : loc == null
                    ? pick(
                        context,
                        'Position non disponible : vous pourrez saisir votre adresse',
                        'الموقع غير متاح: يمكنك إدخال عنوانك',
                      )
                    : tr(context, 'yourPosition'),
                style: const TextStyle(fontSize: 13, color: AppColors.muted),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loc == null
                        ? '${client['quartier'] ?? ''}, $defaultCity'
                        : pick(
                            context,
                            'Position GPS : $loc${loc.accuracy == null ? '' : ' (± ${loc.accuracy!.round()} m)'}',
                            'الموقع: $loc${loc.accuracy == null ? '' : ' (± ${loc.accuracy!.round()} م)'}',
                          ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.navy,
                    ),
                  ),
                  if (loc != null)
                    Text(
                      _detected != null
                          ? pick(
                              context,
                              'Quartier : ${_detected!.nom} · nos équipes viennent à ces coordonnées',
                              'الحي: ${_detected!.nom} · فرقنا تأتي إلى هذه الإحداثيات',
                            )
                          : pick(
                              context,
                              'Nos équipes viennent exactement à ces coordonnées',
                              'فرقنا تأتي بالضبط إلى هذه الإحداثيات',
                            ),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                ],
              ),
              trailing: _locating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : IconButton(
                      tooltip: tr(context, 'retry'),
                      icon: const Icon(Icons.refresh),
                      onPressed: _locate,
                    ),
            ),
          ),
          sectionTitle(tr(context, 'ourServices')),
          cat(
            Category.nadif,
            pick(
              context,
              'Nettoyage professionnel : salons, matelas, tapis, bureaux, restaurants, après chantier',
              'تنظيف احترافي: صالونات، مراتب، سجاد، مكاتب، مطاعم، بعد البناء',
            ),
            NadifScreen(location: loc),
          ),
          cat(
            Category.auto,
            pick(
              context,
              'Nettoyage professionnel du véhicule · Lavage complet · Polissage · Rénovation des phares',
              'تنظيف احترافي للمركبة · غسيل كامل · تلميع · تجديد المصابيح',
            ),
            AutoScreen(location: loc),
          ),
          cat(
            Category.gps,
            pick(context, 'Installation de GPS', 'تركيب GPS'),
            GpsScreen(location: loc),
          ),
          cat(
            Category.autres,
            pick(
              context,
              'Installation de caméras de surveillance, diagnostic automobile, autres demandes',
              'تركيب كاميرات المراقبة، تشخيص السيارات، طلبات أخرى',
            ),
            OtherServicesScreen(location: loc),
          ),
          sectionTitle(pick(context, 'Nous contacter', 'اتصل بنا')),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.navy,
                  ),
                  onPressed: () => callPhone(context, companyPhones.first),
                  icon: const Icon(Icons.phone),
                  label: Text(tr(context, 'call')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366),
                  ),
                  onPressed: () => openWhatsApp(context, companyWhatsApp),
                  icon: const Icon(Icons.chat),
                  label: const Text('WhatsApp'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              tr(context, 'slogan'),
              style: const TextStyle(
                color: AppColors.orange,
                fontWeight: FontWeight.w700,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
