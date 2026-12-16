import 'dart:io' show Platform;

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import 'background.dart';
import 'l10n.dart';
import 'location.dart';
import 'notifications.dart';
import 'theme.dart';

/// Verification de la sonnerie (1.7.0, remarque 45) pour les equipes et la
/// direction : notifications autorisees, ecoute active, economie de
/// batterie desactivee, et bouton « Tester la sonnerie ».
class AlarmCheckCard extends StatefulWidget {
  const AlarmCheckCard({super.key});

  @override
  State<AlarmCheckCard> createState() => _AlarmCheckCardState();
}

class _AlarmCheckCardState extends State<AlarmCheckCard>
    with WidgetsBindingObserver {
  bool? _notif, _service, _battery;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    if (!Platform.isAndroid) return;
    bool? n, sv, b;
    try {
      n =
          await FlutterForegroundTask.checkNotificationPermission() ==
          NotificationPermission.granted;
    } catch (_) {}
    try {
      sv = await BackgroundWatch.running;
    } catch (_) {}
    try {
      b = await FlutterForegroundTask.isIgnoringBatteryOptimizations;
    } catch (_) {}
    if (mounted) {
      setState(() {
        _notif = n;
        _service = sv;
        _battery = b;
      });
    }
  }

  Widget _issue(String text, String button, Future<void> Function() fix) =>
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: Color(0xFFC62828), size: 20),
            const SizedBox(width: 6),
            Expanded(child: Text(text)),
            TextButton(
              onPressed: () async {
                await fix();
                await Future.delayed(const Duration(seconds: 1));
                _check();
              },
              child: Text(button),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (!Platform.isAndroid) return const SizedBox.shrink();
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final ok = _notif != false && _service != false && _battery != false;
    return Card(
      color: ok ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  ok ? Icons.notifications_active : Icons.notifications_off,
                  color: ok ? const Color(0xFF2E7D32) : const Color(0xFFE65100),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ok
                        ? pick(context, 'Sonnerie active', 'الرنين مفعّل')
                        : pick(
                            context,
                            'La sonnerie risque de ne pas marcher',
                            'قد لا يعمل الرنين',
                          ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppColors.navy,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => Notifier.testRing(ar),
                  icon: const Icon(Icons.volume_up),
                  label: Text(pick(context, 'Tester', 'تجربة')),
                ),
              ],
            ),
            if (_notif == false)
              _issue(
                pick(context, 'Notifications bloquées', 'الإشعارات محظورة'),
                pick(context, 'Autoriser', 'سماح'),
                () => FlutterForegroundTask.requestNotificationPermission(),
              ),
            if (_service == false)
              _issue(
                pick(
                  context,
                  'Écoute des commandes arrêtée',
                  'الاستماع للطلبات متوقف',
                ),
                pick(context, 'Relancer', 'إعادة التشغيل'),
                () async => Notifier.restart(),
              ),
            if (_battery == false)
              _issue(
                pick(
                  context,
                  'L\'économie de batterie peut couper la sonnerie',
                  'توفير البطارية قد يوقف الرنين',
                ),
                pick(context, 'Corriger', 'إصلاح'),
                () => FlutterForegroundTask.requestIgnoreBatteryOptimization(),
              ),
          ],
        ),
      ),
    );
  }
}

/// Equipes : la direction doit voir la position EXACTE (remarque 47).
/// Bandeau rouge si la localisation est coupee, refusee ou approximative.
class TeamLocationCheck extends StatefulWidget {
  const TeamLocationCheck({super.key});

  @override
  State<TeamLocationCheck> createState() => _TeamLocationCheckState();
}

class _TeamLocationCheckState extends State<TeamLocationCheck>
    with WidgetsBindingObserver {
  PositionProblem _p = PositionProblem.none;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final p = await positionProblem(ask: false);
    if (mounted) setState(() => _p = p);
  }

  @override
  Widget build(BuildContext context) {
    if (_p == PositionProblem.none) return const SizedBox.shrink();
    final off = _p == PositionProblem.serviceOff;
    return Card(
      color: const Color(0xFFFDECEA),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              off
                  ? pick(context, 'Localisation coupée', 'تحديد الموقع متوقف')
                  : pick(
                      context,
                      'Activez la « position exacte »',
                      'فعّل « الموقع الدقيق »',
                    ),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: Color(0xFFC62828),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              pick(
                context,
                'La direction doit voir où se trouve l\'équipe. Dans Autorisations > Position : « Autoriser » et « Utiliser la position exacte ».',
                'يجب أن ترى الإدارة مكان الفريق. في الأذونات > الموقع: « السماح » و« استخدام الموقع الدقيق ».',
              ),
            ),
            const SizedBox(height: 6),
            FilledButton(
              onPressed: off
                  ? Geolocator.openLocationSettings
                  : Geolocator.openAppSettings,
              child: Text(
                pick(context, 'Ouvrir les réglages', 'فتح الإعدادات'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
