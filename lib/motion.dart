import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import 'theme.dart';

/// Animations legeres (remarque 69, 18/12) : les elements apparaissent en
/// douceur, quelques icones « respirent », et de courts extraits des videos
/// AMANA (3 a 5 s, sans son) tournent en boucle.

/// Apparition : fondu + leger glissement vers le haut.
class AppearIn extends StatefulWidget {
  final Widget child;
  final Duration delay;
  const AppearIn({super.key, required this.child, this.delay = Duration.zero});

  @override
  State<AppearIn> createState() => _AppearInState();
}

class _AppearInState extends State<AppearIn>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(widget.delay, () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.12),
          end: Offset.zero,
        ).animate(a),
        child: widget.child,
      ),
    );
  }
}

/// Icone qui « respire » doucement (attire l'oeil sans gener).
class Pulse extends StatefulWidget {
  final Widget child;
  const Pulse({super.key, required this.child});

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: Tween(
      begin: 0.92,
      end: 1.08,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
    child: widget.child,
  );
}

/// Extraits video AMANA (assets/clips) : 3 a 5 s, sans son, en boucle.
class Clips {
  static const canape = 'assets/clips/canape.mp4';
  static const tapis = 'assets/clips/tapis.mp4';
  static const cour = 'assets/clips/cour-avant-apres.mp4';
  static const vitres = 'assets/clips/vitres.mp4';
  static const polissage = 'assets/clips/polissage.mp4';
  static const interieurAuto = 'assets/clips/interieur-auto.mp4';
  static const mousse = 'assets/clips/lavage-mousse.mp4';
}

/// Video courte en boucle, muette, avec un titre par-dessus. En cas de
/// souci (vieux telephone), on montre simplement un fond de couleur.
class ClipBanner extends StatefulWidget {
  final String asset;
  final String? title;
  final double height;
  final VoidCallback? onTap;
  const ClipBanner(
    this.asset, {
    super.key,
    this.title,
    this.height = 180,
    this.onTap,
  });

  @override
  State<ClipBanner> createState() => _ClipBannerState();
}

class _ClipBannerState extends State<ClipBanner> {
  VideoPlayerController? _v;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    final v = _v = VideoPlayerController.asset(
      widget.asset,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    v
        .initialize()
        .then((_) async {
          await v.setVolume(0);
          await v.setLooping(true);
          await v.play();
          if (mounted) setState(() => _ready = true);
        })
        .catchError((Object _) {});
  }

  @override
  void dispose() {
    _v?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = _v;
    return GestureDetector(
      onTap: widget.onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: widget.height,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: AppColors.navy),
              if (_ready && v != null)
                FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(
                    width: v.value.size.width,
                    height: v.value.size.height,
                    child: VideoPlayer(v),
                  ),
                ),
              if (widget.title != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 24, 14, 12),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xCC12345A)],
                      ),
                    ),
                    child: Text(
                      widget.title!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Plusieurs extraits qui se succedent (accueil), avec fondu enchaine.
class ClipCarousel extends StatefulWidget {
  final List<(String, String)> clips; // (asset, titre)
  final double height;
  const ClipCarousel({super.key, required this.clips, this.height = 200});

  @override
  State<ClipCarousel> createState() => _ClipCarouselState();
}

class _ClipCarouselState extends State<ClipCarousel> {
  int _i = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() => _i = (_i + 1) % widget.clips.length);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.clips[_i];
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 600),
      child: ClipBanner(
        c.$1,
        key: ValueKey(_i),
        title: c.$2,
        height: widget.height,
      ),
    );
  }
}
