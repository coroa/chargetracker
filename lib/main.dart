import 'package:material_ui/material_ui.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import 'app.dart';
import 'core/providers.dart';
import 'core/services/notification_service.dart';
import 'core/config.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    // Battery rating background job — runs in a separate isolate.
    // Full implementation requires re-initializing services here.
    return true;
  });
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterForegroundTask.initCommunicationPort();

  final prefs = await SharedPreferences.getInstance();

  prefs.getString(kPrefStationId) ?? await prefs.setString(kPrefStationId, kDefaultStationId);
  prefs.getString(kPrefChargerSn) ?? await prefs.setString(kPrefChargerSn, kDefaultChargerSn);
  prefs.getString(kPrefProductModel) ?? await prefs.setString(kPrefProductModel, kDefaultProductModel);

  final notifications = NotificationService();

  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        notificationServiceProvider.overrideWithValue(notifications),
      ],
      child: const ChargeTrackerApp(),
    ),
  );

  await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  await notifications.ready;
  await notifications.requestPermission();
  await Workmanager().initialize(callbackDispatcher);
  await Workmanager().registerPeriodicTask(
    'battery-rating',
    'batteryRating',
    frequency: const Duration(hours: 24),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );
}
