import 'package:flutter/material.dart';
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

  final prefs = await SharedPreferences.getInstance();

  prefs.getString('station_id') ?? await prefs.setString('station_id', kDefaultStationId);
  prefs.getString('charger_sn') ?? await prefs.setString('charger_sn', kDefaultChargerSn);
  prefs.getString('product_model') ?? await prefs.setString('product_model', kDefaultProductModel);

  final notifications = NotificationService();
  await notifications.init();
  await notifications.requestPermission();

  await Workmanager().initialize(callbackDispatcher);
  await Workmanager().registerPeriodicTask(
    'battery-rating',
    'batteryRating',
    frequency: const Duration(hours: 24),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );

  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        notificationServiceProvider.overrideWithValue(notifications),
      ],
      child: const ChargeTrackerApp(),
    ),
  );
}
