import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../theme.dart';

/// Petit bip regulier pendant « Recherche d'une équipe… » (remarque 46) :
/// toutes les 3 secondes, seulement quand l'ecran est visible, pendant
/// 10 minutes au plus. Le client peut le couper.
class SearchBeep extends StatefulWidget {
  const SearchBeep({super.key});

  static const every = Duration(seconds: 3);
  static const maxDuration = Duration(minutes: 10);

  @override
  State<SearchBeep> createState() => _SearchBeepState();
}

class _SearchBeepState extends State<SearchBeep> with WidgetsBindingObserver {
  static bool _muted = false; // garde le choix pendant la session
  final _player = AudioPlayer();
  final _start = DateTime.now();
  Timer? _timer;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _player.setReleaseMode(ReleaseMode.stop);
    _player.setVolume(0.6);
    // Le bip ne coupe pas la musique ou un appel en cours.
    _player.setAudioContext(
      AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
    );
    _beep();
    _timer = Timer.periodic(SearchBeep.every, (_) => _beep());
  }

  void _beep() {
    if (_muted || !_visible) return;
    if (DateTime.now().difference(_start) > SearchBeep.maxDuration) {
      _timer?.cancel();
      return;
    }
    _player.play(AssetSource('bip.wav')).catchError((_) {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) =>
      _visible = s == AppLifecycleState.resumed;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton.icon(
      onPressed: () => setState(() => _muted = !_muted),
      icon: Icon(
        _muted ? Icons.volume_off : Icons.volume_up,
        color: AppColors.muted,
      ),
      label: Text(
        _muted
            ? pick(context, 'Remettre le bip', 'إعادة الصوت')
            : pick(context, 'Couper le bip', 'إيقاف الصوت'),
        style: const TextStyle(color: AppColors.muted),
      ),
    ),
  );
}
