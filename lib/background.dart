import 'dart:io' show Platform;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';

import 'alarm.dart';
import 'client_watch.dart';
import 'firebase_options.dart';
import 'live_trip.dart';
import 'team/team_tracker.dart';

/// Service Android permanent (gratuit, decision du 14/12) : garde l'ecoute
/// des nouvelles commandes meme quand l'appli est fermee, pour les comptes
/// equipe et direction. Une petite notification fixe le signale.
class BackgroundWatch {
  /// Position des equipes (et rappel de sonnerie une fois sur deux).
  static const positionEvery = Duration(minutes: 1);

  static bool get supported => Platform.isAndroid;

  static Future<bool> get running async =>
      supported && await FlutterForegroundTask.isRunningService;

  static Future<bool> start({
    required String role,
    String? team,
    bool ar = false,
  }) async {
    if (!supported) return false;
    try {
      // Meme telephone utilise avant comme client (ou autre equipe) :
      // on repart d'un service neuf, avec la bonne ecoute et le GPS
      // (analyse 62b).
      final before = await FlutterForegroundTask.getData<String>(key: 'role');
      final beforeTeam = await FlutterForegroundTask.getData<String>(
        key: 'team',
      );
      if (await FlutterForegroundTask.isRunningService &&
          (before != role || (beforeTeam ?? '') != (team ?? ''))) {
        await FlutterForegroundTask.stopService();
      }
      FlutterForegroundTask.init(
        androidNotificationOptions: AndroidNotificationOptions(
          channelId: 'service_ecoute',
          channelName: 'Écoute des commandes',
          channelDescription:
              'AMANA NADIF reste à l\'écoute des nouvelles commandes',
          channelImportance: NotificationChannelImportance.LOW,
          priority: NotificationPriority.LOW,
          onlyAlertOnce: true,
        ),
        iosNotificationOptions: const IOSNotificationOptions(
          showNotification: false,
          playSound: false,
        ),
        foregroundTaskOptions: ForegroundTaskOptions(
          eventAction: ForegroundTaskEventAction.repeat(
            positionEvery.inMilliseconds,
          ),
          autoRunOnBoot: true,
          autoRunOnMyPackageReplaced: true,
          allowWakeLock: true,
          allowWifiLock: true,
        ),
      );
      await FlutterForegroundTask.saveData(key: 'role', value: role);
      await FlutterForegroundTask.saveData(key: 'team', value: team ?? '');
      await FlutterForegroundTask.saveData(key: 'ar', value: ar);
      final client = role == 'client';
      final title = client
          ? (ar
                ? 'أمانة نظيف – متابعة طلبك'
                : 'AMANA NADIF – suivi de votre commande')
          : (ar
                ? 'أمانة نظيف – في انتظار الطلبات'
                : 'AMANA NADIF – à l\'écoute des commandes');
      final text = client
          ? (ar
                ? 'سنُعلمك عند قبول طلبك'
                : 'Vous serez prévenu dès qu\'une équipe accepte')
          : (ar
                ? 'سيرن الهاتف عند وصول طلب جديد'
                : 'Le téléphone sonnera à chaque nouvelle commande');
      final ServiceRequestResult r;
      if (await FlutterForegroundTask.isRunningService) {
        r = await FlutterForegroundTask.restartService();
      } else {
        // Equipes : aussi la position (si la localisation est autorisee).
        var location = false;
        if (role == 'team') {
          try {
            var p = await Geolocator.checkPermission();
            if (p == LocationPermission.denied) {
              p = await Geolocator.requestPermission();
            }
            location =
                p == LocationPermission.whileInUse ||
                p == LocationPermission.always;
          } catch (_) {}
        }
        r = await FlutterForegroundTask.startService(
          serviceId: 4242,
          serviceTypes: [
            ForegroundServiceTypes.remoteMessaging,
            if (location) ForegroundServiceTypes.location,
          ],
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
  PositionSender? _position;
  LiveTrip? _trip;
  ClientWatch? _client;
  int _tick = 0;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      final role =
          await FlutterForegroundTask.getData<String>(key: 'role') ?? '';
      if (role != 'team' && role != 'direction' && role != 'client') {
        await FlutterForegroundTask.stopService();
        return;
      }
      final team = await FlutterForegroundTask.getData<String>(key: 'team');
      final ar = await FlutterForegroundTask.getData<bool>(key: 'ar') ?? false;
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      if (role == 'client') {
        // Client : suivi de ses commandes, arret quand plus rien n'est en cours.
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid == null) {
          await FlutterForegroundTask.stopService();
          return;
        }
        _client = ClientWatch(
          plugin,
          uid: uid,
          ar: ar,
          onIdle: () {
            FlutterForegroundTask.stopService();
          },
        )..start();
        return;
      }
      await OrderAlarm.createChannel(plugin);
      _alarm = OrderAlarm(
        plugin,
        role: role,
        team: (team ?? '').isEmpty ? null : team,
        ar: ar,
      )..start(ownTimer: false);
      if (role == 'team' && (team ?? '').isNotEmpty) {
        _position = PositionSender(team!)..start();
        _trip = LiveTrip(team)..start();
        await _position!.send(force: true);
      }
    } catch (_) {}
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    _tick++;
    if (_tick.isEven) _alarm?.remind(); // toutes les 2 minutes
    _position?.send();
  }

  @override
  void onNotificationPressed() => FlutterForegroundTask.launchApp();

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    _alarm?.stop();
    _position?.stop();
    _trip?.stop();
    _client?.stop();
  }
}
