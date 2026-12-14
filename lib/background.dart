import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'alarm.dart';
import 'firebase_options.dart';

/// Service Android permanent (gratuit, decision du 14/12) : garde l'ecoute
/// des nouvelles commandes meme quand l'appli est fermee, pour les comptes
/// equipe et direction. Une petite notification fixe le signale.
class BackgroundWatch {
  static bool get supported => Platform.isAndroid;

  static Future<bool> start({required String role, String? team, bool ar = false}) async {
    if (!supported) return false;
    try {
      FlutterForegroundTask.init(
        androidNotificationOptions: AndroidNotificationOptions(
          channelId: 'service_ecoute',
          channelName: 'Écoute des commandes',
          channelDescription: 'AMANA NADIF reste à l\'écoute des nouvelles commandes',
          channelImportance: NotificationChannelImportance.LOW,
          priority: NotificationPriority.LOW,
          onlyAlertOnce: true,
        ),
        iosNotificationOptions: const IOSNotificationOptions(
            showNotification: false, playSound: false),
        foregroundTaskOptions: ForegroundTaskOptions(
          eventAction: ForegroundTaskEventAction.repeat(
              OrderAlarm.remindEvery.inMilliseconds),
          autoRunOnBoot: true,
          autoRunOnMyPackageReplaced: true,
          allowWakeLock: true,
          allowWifiLock: true,
        ),
      );
      await FlutterForegroundTask.saveData(key: 'role', value: role);
      await FlutterForegroundTask.saveData(key: 'team', value: team ?? '');
      await FlutterForegroundTask.saveData(key: 'ar', value: ar);
      final title = ar ? 'أمانة نظيف – في انتظار الطلبات' : 'AMANA NADIF – à l\'écoute des commandes';
      final text = ar
          ? 'سيرن الهاتف عند وصول طلب جديد'
          : 'Le téléphone sonnera à chaque nouvelle commande';
      final ServiceRequestResult r;
      if (await FlutterForegroundTask.isRunningService) {
        r = await FlutterForegroundTask.restartService();
      } else {
        r = await FlutterForegroundTask.startService(
          serviceId: 4242,
          serviceTypes: [ForegroundServiceTypes.remoteMessaging],
          notificationTitle: title,
          notificationText: text,
          callback: startWatchCallback,
        );
      }
      return r is ServiceRequestSuccess;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stop() async {
    if (!supported) return;
    try {
      await FlutterForegroundTask.saveData(key: 'role', value: '');
      if (await FlutterForegroundTask.isRunningService) {
        await FlutterForegroundTask.stopService();
      }
    } catch (_) {}
  }
}

@pragma('vm:entry-point')
void startWatchCallback() {
  FlutterForegroundTask.setTaskHandler(_WatchHandler());
}

class _WatchHandler extends TaskHandler {
  OrderAlarm? _alarm;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform);
      }
      final role = await FlutterForegroundTask.getData<String>(key: 'role') ?? '';
      if (role != 'team' && role != 'direction') {
        await FlutterForegroundTask.stopService();
        return;
      }
      final team = await FlutterForegroundTask.getData<String>(key: 'team');
      final ar = await FlutterForegroundTask.getData<bool>(key: 'ar') ?? false;
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.initialize(
          settings: const InitializationSettings(
              android: AndroidInitializationSettings('@mipmap/ic_launcher')));
      await OrderAlarm.createChannel(plugin);
      _alarm = OrderAlarm(plugin,
          role: role, team: (team ?? '').isEmpty ? null : team, ar: ar)
        ..start(ownTimer: false);
    } catch (_) {}
  }

  @override
  void onRepeatEvent(DateTime timestamp) => _alarm?.remind();

  @override
  void onNotificationPressed() => FlutterForegroundTask.launchApp();

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    _alarm?.stop();
  }
}
