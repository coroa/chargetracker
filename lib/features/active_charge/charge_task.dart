import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/config.dart';
import '../../core/models/charge_snapshot.dart';
import '../../core/services/chargepoint_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/sems_client.dart';
import '../sync/sync_job.dart';
import 'charge_session.dart';

enum TaskCommand { stop, sync }

enum TaskEvent { update, error, finished }

Future<void> _ensure(Future<ServiceRequestResult> request) async {
  if (await request case ServiceRequestFailure(:final error)) throw error;
}

Future<void> requestServicePermissions() async {
  final notifications = await FlutterForegroundTask.checkNotificationPermission();
  if (notifications != NotificationPermission.granted) {
    await FlutterForegroundTask.requestNotificationPermission();
  }
  if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
    await FlutterForegroundTask.requestIgnoreBatteryOptimization();
  }
}

Future<void> startChargeService(SharedPreferences prefs) {
  final intervalSecs =
      (prefs.getInt(kPrefPollingIntervalSeconds) ?? 30).clamp(15, 3600);
  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: 'charging_active',
      channelName: 'Active Charging',
      onlyAlertOnce: true,
    ),
    iosNotificationOptions: const IOSNotificationOptions(),
    foregroundTaskOptions: ForegroundTaskOptions(
      eventAction: ForegroundTaskEventAction.repeat(intervalSecs * 1000),
    ),
  );
  return _ensure(FlutterForegroundTask.startService(
    serviceId: kChargingNotificationId,
    notificationTitle: kChargingNotificationTitle,
    notificationText: 'Waiting for charger…',
    notificationIcon: const NotificationIcon(
        metaDataName: 'io.github.coroa.chargetracker.NOTIFICATION_ICON'),
    callback: startChargeTask,
  ));
}

@pragma('vm:entry-point')
void startChargeTask() => FlutterForegroundTask.setTaskHandler(ChargeTaskHandler());

class ChargeTaskHandler extends TaskHandler {
  late final SharedPreferences _prefs;
  late final ChargepointService _chargepoint;
  late final NotificationService _notifications;
  ChargeSessionTracker? _tracker;
  DateTime? _backoffUntil;
  String? _lastUpdate;
  bool _busy = false;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    _prefs = await SharedPreferences.getInstance();
    final client = SemsClient(secureStorage: const FlutterSecureStorage(), prefs: _prefs);
    _chargepoint = ChargepointService(client);
    _notifications = NotificationService();
    await _notifications.ready;
    final session = ActiveSession.load(_prefs);
    if (session == null) {
      await _ensure(FlutterForegroundTask.stopService());
      return;
    }
    _tracker = ChargeSessionTracker(_chargepoint, _prefs, session);
    await _poll();
  }

  @override
  void onRepeatEvent(DateTime timestamp) => _poll();

  @override
  void onReceiveData(Object data) {
    switch (TaskCommand.values.byName(data as String)) {
      case TaskCommand.stop:
        _stopCharge();
      case TaskCommand.sync:
        if (_lastUpdate case final update?) FlutterForegroundTask.sendDataToMain(update);
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}

  Future<void> _poll() async {
    final tracker = _tracker;
    final backoffUntil = _backoffUntil;
    final inBackoff = backoffUntil != null && DateTime.now().isBefore(backoffUntil);
    if (tracker == null || _busy || inBackoff) return;
    _busy = true;
    try {
      switch (await tracker.poll()) {
        case SessionUpdated(:final session, :final flow):
          await _publish(session, flow);
        case SessionFinished(:final charge):
          await _finish(charge);
      }
    } catch (e) {
      _report(e);
    } finally {
      _busy = false;
    }
  }

  Future<void> _stopCharge() async {
    try {
      await _chargepoint.stopCharge();
      await _poll();
    } catch (e) {
      _report(e);
    }
  }

  Future<void> _publish(ActiveSession session, StationFlow flow) async {
    await _prefs.reload();
    final unplugMs = _prefs.getInt(kPrefUnplugTimerEndMs);
    final unplugAt =
        unplugMs == null ? null : DateTime.fromMillisecondsSinceEpoch(unplugMs);
    await _ensure(FlutterForegroundTask.updateService(
      notificationTitle: kChargingNotificationTitle,
      notificationText: chargingNotificationText(session.snapshot, flow.soc, unplugAt: unplugAt),
    ));
    _lastUpdate = _send(TaskEvent.update, {'session': session.toJson(), 'flow': flow.toJson()});
  }

  Future<void> _finish(FinishedCharge charge) async {
    await _notifications.cancelUnplugTimer();
    await _notifications.showSessionComplete(
      energyKwh: charge.energyKwh,
      durationMinutes: charge.durationMinutes,
    );
    _send(TaskEvent.finished);
    _tracker = null;
    try {
      await requestSync();
    } finally {
      await _ensure(FlutterForegroundTask.stopService());
    }
  }

  void _report(Object error) {
    debugPrint('[ChargeTask] poll failed: $error');
    final backoff = error is ReloginBackoffException ? error.retryAt : null;
    if (backoff != null) _backoffUntil = backoff.add(const Duration(seconds: 5));
    _send(TaskEvent.error, {
      'message': error.toString(),
      'retryAtMs': backoff?.millisecondsSinceEpoch,
    });
  }

  String _send(TaskEvent event, [Map<String, Object?> payload = const {}]) {
    final message = jsonEncode({'event': event.name, ...payload});
    FlutterForegroundTask.sendDataToMain(message);
    return message;
  }
}
