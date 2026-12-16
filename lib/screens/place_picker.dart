import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../location.dart';
import '../theme.dart';

/// Precision visee pour la position du client (remarque 41) : un
/// telephone dehors donne souvent 5 a 10 m ; dans une maison 30 a 100 m.
const goodAccuracy = 15.0;

/// Prend la position precise du client sur le lieu de la prestation, en
/// montrant ce qui se passe (1.7.0). [onChanged] recoit la meilleure
/// position obtenue (ou null).
class PrecisePosition extends StatefulWidget {
  final ValueChanged<ClientLocation?> onChanged;
  const PrecisePosition({super.key, required this.onChanged});

  @override
  State<PrecisePosition> createState() => _PrecisePositionState();
}

class _PrecisePositionState extends State<PrecisePosition>
    with WidgetsBindingObserver {
  PositionProblem _problem = PositionProblem.none;
  ClientLocation? _best;
  bool _running = false;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // Retour des reglages : on reessaie tout seul.
    if (s == AppLifecycleState.resumed && _problem != PositionProblem.none) {
      _start();
    }
  }

  Future<void> _start() async {
    _sub?.cancel();
    setState(() {
      _running = true;
      _problem = PositionProblem.none;
    });
    final problem = await positionProblem();
    if (!mounted) return;
    if (problem != PositionProblem.none) {
      setState(() {
        _problem = problem;
        _running = false;
      });
      return;
    }
    _sub = preciseLocation().listen(
      (p) {
        if (!mounted) return;
        setState(() => _best = p);
        widget.onChanged(p);
      },
      onDone: () {
        if (mounted) setState(() => _running = false);
      },
      onError: (_) {
        if (mounted) setState(() => _running = false);
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    super.dispose();
  }

  Widget _box(
    Color bg,
    IconData icon,
    Color fg,
    String title,
    String? text, {
    List<Widget> actions = const [],
  }) => Card(
    color: bg,
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: fg),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: fg,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          if (text != null) ...[const SizedBox(height: 4), Text(text)],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(spacing: 8, children: actions),
          ],
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final retry = TextButton.icon(
      onPressed: _start,
      icon: const Icon(Icons.refresh),
      label: Text(tr(context, 'retry')),
    );
    const red = Color(0xFFC62828);
    switch (_problem) {
      case PositionProblem.serviceOff:
        return _box(
          const Color(0xFFFDECEA),
          Icons.location_off,
          red,
          pick(context, 'La localisation est coupée', 'تحديد الموقع متوقف'),
          pick(
            context,
            'Activez-la pour que l\'équipe vous trouve.',
            'فعّله ليجدك الفريق.',
          ),
          actions: [
            FilledButton(
              onPressed: Geolocator.openLocationSettings,
              child: Text(pick(context, 'Activer', 'تفعيل')),
            ),
            retry,
          ],
        );
      case PositionProblem.denied:
      case PositionProblem.reduced:
        return _box(
          const Color(0xFFFDECEA),
          Icons.gps_off,
          red,
          pick(
            context,
            'Autorisez la « position exacte »',
            'اسمح بـ « الموقع الدقيق »',
          ),
          pick(
            context,
            'Dans Autorisations > Position, choisissez « Autoriser » et activez « Utiliser la position exacte ».',
            'في الأذونات > الموقع، اختر « السماح » وفعّل « استخدام الموقع الدقيق ».',
          ),
          actions: [
            FilledButton(
              onPressed: Geolocator.openAppSettings,
              child: Text(
                pick(context, 'Ouvrir les réglages', 'فتح الإعدادات'),
              ),
            ),
            retry,
          ],
        );
      case PositionProblem.none:
    }
    final b = _best;
    final acc = b?.accuracy?.round();
    if (_running) {
      return _box(
        const Color(0xFFEFF4FA),
        Icons.my_location,
        AppColors.navy,
        pick(
          context,
          'Recherche de votre position…${acc == null ? '' : ' (± $acc m)'}',
          'جارٍ تحديد موقعك…${acc == null ? '' : ' (± $acc م)'}',
        ),
        pick(
          context,
          'Pour que l\'équipe vous trouve facilement. Restez de préférence dehors ou près d\'une fenêtre.',
          'ليجدك الفريق بسهولة. يُفضّل البقاء في الخارج أو قرب نافذة.',
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(top: 4),
            child: SizedBox(width: 160, child: LinearProgressIndicator()),
          ),
        ],
      );
    }
    if (b == null) {
      return _box(
        const Color(0xFFFFF3E0),
        Icons.location_searching,
        const Color(0xFFE65100),
        pick(context, 'Position introuvable', 'تعذّر تحديد الموقع'),
        pick(
          context,
          'Sortez dehors puis réessayez. Sinon, l\'équipe vous appellera pour se repérer.',
          'اخرج ثم أعد المحاولة. وإلا سيتصل بك الفريق.',
        ),
        actions: [retry],
      );
    }
    if (acc != null && acc <= goodAccuracy) {
      return _box(
        const Color(0xFFE8F5E9),
        Icons.check_circle,
        const Color(0xFF2E7D32),
        pick(
          context,
          'Position précise enregistrée (± $acc m)',
          'تم تسجيل موقع دقيق (± $acc م)',
        ),
        null,
      );
    }
    return _box(
      const Color(0xFFFFF3E0),
      Icons.warning_amber_rounded,
      const Color(0xFFE65100),
      pick(
        context,
        'Position approximative (± ${acc ?? '?'} m)',
        'موقع تقريبي (± ${acc ?? '?'} م)',
      ),
      pick(
        context,
        'Approchez-vous d\'une fenêtre ou sortez dehors, puis touchez Réessayer. Sinon, l\'équipe vous appellera.',
        'اقترب من نافذة أو اخرج ثم اضغط إعادة المحاولة. وإلا سيتصل بك الفريق.',
      ),
      actions: [retry],
    );
  }
}
