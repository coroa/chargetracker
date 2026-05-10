import 'package:flutter/material.dart';
import 'features/history/history_screen.dart';
import 'features/active_charge/active_charge_screen.dart';
import 'features/charts/chart_screen.dart';
import 'settings/settings_screen.dart';

class ChargeTrackerApp extends StatelessWidget {
  const ChargeTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Charge Tracker',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      initialRoute: '/',
      routes: {
        '/': (_) => const HistoryScreen(),
        '/track': (_) => const TrackChargeScreen(),
        '/charts': (_) => const ChartScreen(),
        '/settings': (_) => const SettingsScreen(),
      },
    );
  }
}
