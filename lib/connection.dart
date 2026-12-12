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
                    strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.refresh),
        onPressed: _busy
            ? null
            : () async {
                setState(() => _busy = true);
                await refreshConnection();
                widget.onRefreshed();
                if (!mounted) return;
                setState(() => _busy = false);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    duration: const Duration(seconds: 2),
                    content: Text(pick(context, 'Données actualisées',
                        'تم تحديث البيانات'))));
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
              r != null && (r.isEmpty || r.every((e) => e == ConnectivityResult.none));
          if (!offline) return const SizedBox.shrink();
          return Material(
            color: Colors.red.shade700,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(children: [
                const Icon(Icons.wifi_off, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                      pick(
                          context,
                          'Hors connexion : les changements seront envoyés au retour du réseau.',
                          'لا يوجد اتصال: سيتم إرسال التغييرات عند عودة الشبكة.'),
                      style: const TextStyle(color: Colors.white, fontSize: 12)),
                ),
              ]),
            ),
          );
        },
      );
}
