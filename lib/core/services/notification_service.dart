import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import '../models/charge_snapshot.dart';

const kUnplugTimerNotificationId = 1;
const kSessionCompleteNotificationId = 2;
const kChargingNotificationId = 3;
const kChargingNotificationTitle = 'Charging in progress';

String formatDuration(int minutes) {
  final hours = minutes ~/ 60;
  final mins = minutes % 60;
  return hours > 0 ? '${hours}h ${mins}min' : '${mins}min';
}

String chargingNotificationText(ChargeSnapshot snapshot, double batterySoc,
    {DateTime? unplugAt}) {
  final remaining = unplugAt?.difference(DateTime.now());
  final seconds = (remaining?.inSeconds ?? 0) % 60;
  return [
    '${snapshot.energyKwh.toStringAsFixed(1)} kWh',
    formatDuration(snapshot.durationMinutes),
    '${snapshot.powerKw.toStringAsFixed(1)} kW',
    '🏠🔋 ${batterySoc.toInt()}%',
    if (remaining != null && !remaining.isNegative)
      'Unplug in ${remaining.inMinutes}:${seconds.toString().padLeft(2, '0')}',
  ].join(' · ');
}

class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();

  late final Future<void> ready = _init();

  Future<void> _init() async {
    tz.initializeTimeZones();
    final tzInfo = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
    const android = AndroidInitializationSettings('@drawable/ic_notification');
    await _plugin.initialize(
      settings: const InitializationSettings(android: android),
    );
  }

  Future<void> requestPermission() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  Future<void> scheduleUnplugTimer(Duration duration) async {
    await ready;
    final scheduledTime = tz.TZDateTime.now(tz.local).add(duration);
    await _plugin.zonedSchedule(
      id: kUnplugTimerNotificationId,
      title: 'Time to unplug!',
      body: 'Check your charge.',
      scheduledDate: scheduledTime,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'unplug_reminder',
          'Unplug Reminder',
          icon: '@drawable/ic_notification',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  Future<void> cancelUnplugTimer() async {
    await ready;
    await _plugin.cancel(id: kUnplugTimerNotificationId);
  }

  Future<void> showSessionComplete({
    required double energyKwh,
    required int durationMinutes,
  }) async {
    await ready;
    await _plugin.show(
      id: kSessionCompleteNotificationId,
      title: 'Charging complete',
      body: '${energyKwh.toStringAsFixed(1)} kWh · ${formatDuration(durationMinutes)}',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'session_complete',
          'Session Complete',
          icon: '@drawable/ic_notification',
          importance: Importance.defaultImportance,
        ),
      ),
    );
  }
}
