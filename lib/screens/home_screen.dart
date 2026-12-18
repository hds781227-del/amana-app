import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../catalog.dart';
import '../icons.dart';
import '../l10n.dart';
import '../location.dart';
import '../theme.dart';
import '../ui.dart';
import 'loyalty_screen.dart';
import '../motion.dart';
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
  @override
  void initState() {
    super.initState();
    // Remarque 57 : position affinee en silence des l'ouverture.
    SilentFix.start();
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
    const ClientLocation? loc = null; // position prise a la commande (1.7.0)
    var n = 0;
    Widget cat(Category c, String sub, Widget screen) => AppearIn(
      delay: Duration(milliseconds: 200 + 90 * n++),
      child: Card(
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
          AppearIn(child: WelcomeGreeting(name: '${client['nom'] ?? ''}')),
          const SizedBox(height: 8),
          AppearIn(
            delay: const Duration(milliseconds: 120),
            child: ClipCarousel(
              height: 190,
              clips: [
                (
                  Clips.cour,
                  pick(context, 'Avant / après AMANA', 'قبل / بعد أمانة'),
                ),
                (
                  Clips.canape,
                  pick(context, 'Salons et matelas', 'صالونات ومراتب'),
                ),
                (
                  Clips.mousse,
                  pick(
                    context,
                    'Lavage auto à domicile',
                    'غسيل السيارات في المنزل',
                  ),
                ),
                (Clips.polissage, pick(context, 'Polissage', 'تلميع')),
              ],
            ),
          ),
          const LoyaltyBanner(),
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
                  onPressed: () => showContacts(context),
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
                  onPressed: () => showContacts(context),
                  icon: const Icon(Icons.chat),
                  label: const Text('WhatsApp'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const FindUsButtons(),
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

/// Phrase d'accueil du client (remarque 49, 16/12).
class WelcomeGreeting extends StatelessWidget {
  final String name;
  const WelcomeGreeting({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    final first = name.trim().split(RegExp(r'\s+')).first;
    return Card(
      color: AppColors.navy,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              pick(
                context,
                first.isEmpty ? 'Bonjour,' : 'Bonjour $first,',
                first.isEmpty ? 'مرحبًا،' : 'مرحبًا $first،',
              ),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              pick(
                context,
                'Heureux de vous retrouver ! Passez votre commande en quelques secondes, nous nous occupons du reste.',
                'سعداء بلقائك مجددًا! اطلب خدمتك في ثوانٍ، ونحن نتكفّل بالباقي.',
              ),
              style: const TextStyle(
                fontSize: 15,
                color: Colors.white,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
