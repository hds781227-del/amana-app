import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Animations legeres : les elements apparaissent en douceur, les icones
/// arrivent avec un petit rebond, quelques boutons « respirent », et les
/// fenetres s'ouvrent/se ferment en glissant (remarques du 18 et 19/12).
/// Pas de video dans l'appli (retirees le 19/12 a la demande de la direction).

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

/// Ouverture / fermeture des fenetres (19/12) : la nouvelle page glisse
/// depuis le cote et apparait en fondu ; a la fermeture, elle repart du
/// meme cote. La page du dessous recule legerement.
class AmanaPageTransitionsBuilder extends PageTransitionsBuilder {
  const AmanaPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 380);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final inCurve = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final outCurve = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
    );
    return SlideTransition(
      position: Tween(
        begin: Offset.zero,
        end: Offset(rtl ? 0.08 : -0.08, 0),
      ).animate(outCurve),
      child: SlideTransition(
        position: Tween(
          begin: Offset(rtl ? -0.25 : 0.25, 0),
          end: Offset.zero,
        ).animate(inCurve),
        child: FadeTransition(opacity: inCurve, child: child),
      ),
    );
  }
}

const amanaPageTransitions = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: AmanaPageTransitionsBuilder(),
    TargetPlatform.iOS: AmanaPageTransitionsBuilder(),
    TargetPlatform.windows: AmanaPageTransitionsBuilder(),
    TargetPlatform.macOS: AmanaPageTransitionsBuilder(),
    TargetPlatform.linux: AmanaPageTransitionsBuilder(),
    TargetPlatform.fuchsia: AmanaPageTransitionsBuilder(),
  },
);

/// Petit rebond a l'apparition d'une icone (une seule fois).
class IconPop extends StatelessWidget {
  final Widget child;
  const IconPop({super.key, required this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 700),
    curve: Curves.elasticOut,
    builder: (_, v, c) => Transform.rotate(
      angle: (1 - v) * -0.35,
      child: Transform.scale(scale: 0.55 + 0.45 * v, child: c),
    ),
    child: child,
  );
}
