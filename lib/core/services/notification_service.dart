import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;

const kUnplugTimerNotificationId = 1;
const kSessionCompleteNotificationId = 2;
const _foregroundNotificationId = 3;

class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();

  Future<void> init() async {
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

  Future<void> cancelUnplugTimer() =>
      _plugin.cancel(id: kUnplugTimerNotificationId);

  Future<void> showSessionComplete({
    required double energyKwh,
    required int durationMinutes,
  }) async {
    final hours = durationMinutes ~/ 60;
    final mins = durationMinutes % 60;
    final durationStr = hours > 0 ? '${hours}h ${mins}min' : '${mins}min';
    await _plugin.show(
      id: kSessionCompleteNotificationId,
      title: 'Charging complete',
      body: '${energyKwh.toStringAsFixed(1)} kWh · $durationStr',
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

  Future<void> updateForegroundNotification({
    required double energyKwh,
    required int durationMinutes,
    required double powerKw,
    required double batterySoc,
    DateTime? unplugAt,
  }) async {
    final hours = durationMinutes ~/ 60;
    final mins = durationMinutes % 60;
    final durationStr = hours > 0 ? '${hours}h ${mins}min' : '${mins}min';
    String body =
        '${energyKwh.toStringAsFixed(1)} kWh · $durationStr · ${powerKw.toStringAsFixed(1)} kW · 🏠🔋 ${batterySoc.toInt()}%';
    if (unplugAt != null) {
      final remaining = unplugAt.difference(DateTime.now());
      if (!remaining.isNegative) {
        final rm = remaining.inMinutes;
        final rs = remaining.inSeconds % 60;
        body += ' · Unplug in $rm:${rs.toString().padLeft(2, '0')}';
      }
    }
    await _plugin.show(
      id: _foregroundNotificationId,
      title: 'Charging in progress',
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'charging_active',
          'Active Charging',
          icon: '@drawable/ic_notification',
          importance: Importance.low,
          ongoing: true,
        ),
      ),
    );
  }

  Future<void> cancelForegroundNotification() =>
      _plugin.cancel(id: _foregroundNotificationId);
}
