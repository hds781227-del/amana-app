import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

/// Relance la connexion a Firebase apres un souci de reseau.
Future<void> refreshConnection() async {
  final db = FirebaseFirestore.instance;
  try {
    await db.disableNetwork();
  } catch (_) {}
  try {
    await db.enableNetwork();
  } catch (_) {}
}

/// Bouton « Actualiser » pour les espaces equipe et direction.
class RefreshButton extends StatefulWidget {
  final VoidCallback onRefreshed;
  const RefreshButton({super.key, required this.onRefreshed});

  @override
  State<RefreshButton> createState() => _RefreshButtonState();
}

class _RefreshButtonState extends State<RefreshButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext _) => IconButton(
    tooltip: pick(context, 'Actualiser', 'تحديث'),
    icon: _busy
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
        : const Icon(Icons.refresh),
    onPressed: _busy
        ? null
        : () async {
            setState(() => _busy = true);
            await refreshConnection();
            widget.onRefreshed();
            if (!mounted) return;
            setState(() => _busy = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                duration: const Duration(seconds: 2),
                content: Text(
                  pick(context, 'Données actualisées', 'تم تحديث البيانات'),
                ),
              ),
            );
          },
  );
}

/// Bandeau rouge quand le telephone n'a plus de reseau.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<List<ConnectivityResult>>(
    stream: Connectivity().onConnectivityChanged,
    builder: (context, snap) {
      final r = snap.data;
      final offline =
          r != null &&
          (r.isEmpty || r.every((e) => e == ConnectivityResult.none));
      if (!offline) return const SizedBox.shrink();
      return Material(
        color: Colors.red.shade700,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              const Icon(Icons.wifi_off, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  pick(
                    context,
                    'Hors connexion : les changements seront envoyés au retour du réseau.',
                    'لا يوجد اتصال: سيتم إرسال التغييرات عند عودة الشبكة.',
                  ),
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Version des regles Firestore attendue par cette version de l'appli
/// (a changer a chaque fois que firestore.rules change).
const rulesVersion = '1.7.2';

/// Bandeau rouge si la direction n'a pas encore publie les regles Firestore
/// de cette version (1.6.0). Les regles publiees autorisent la lecture de
/// `reglesVersion/{version}` ; avec d'anciennes regles, c'est refuse.
class RulesCheckBanner extends StatefulWidget {
  final bool direction;
  const RulesCheckBanner({super.key, this.direction = false});

  @override
  State<RulesCheckBanner> createState() => _RulesCheckBannerState();
}

class _RulesCheckBannerState extends State<RulesCheckBanner> {
  static bool? _old; // memorise pendant la session
  Timer? _again;

  @override
  void initState() {
    super.initState();
    if (_old == null) _check();
    // Tant que les regles sont anciennes : on reverifie toutes les 2 min
    // (le bandeau disparait des la publication, analyse 62e).
    _again = Timer.periodic(const Duration(minutes: 2), (_) {
      if (_old == true) _check();
    });
  }

  @override
  void dispose() {
    _again?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    try {
      await FirebaseFirestore.instance
          .doc('reglesVersion/$rulesVersion')
          .get(const GetOptions(source: Source.server));
      _old = false;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') _old = true;
    } catch (_) {}
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_old != true) return const SizedBox.shrink();
    return Material(
      color: const Color(0xFFB71C1C),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            const Icon(Icons.gpp_maybe, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.direction
                    ? 'Règles Firebase pas à jour : publiez les nouvelles règles '
                          '(version $rulesVersion) dans la console Firebase, sinon certaines actions seront refusées.'
                    : pick(
                        context,
                        'L\'appli attend une mise à jour de la direction (règles Firebase). Prévenez la direction.',
                        'التطبيق ينتظر تحديثاً من الإدارة (قواعد Firebase). أبلغ الإدارة.',
                      ),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
