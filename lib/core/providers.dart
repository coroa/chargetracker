import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'database/database.dart';
import 'database/charge_dao.dart';
import 'services/sems_client.dart';
import 'services/chargepoint_service.dart';
import 'services/notification_service.dart';
import 'services/polling_service.dart';

final sharedPrefsProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('Override in ProviderScope');
});

final secureStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage();
});

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final chargeDaoProvider = Provider<ChargeDao>((ref) {
  return ChargeDao(ref.watch(databaseProvider));
});

final semsClientProvider = Provider<SemsClient>((ref) {
  return SemsClient(
    secureStorage: ref.watch(secureStorageProvider),
    prefs: ref.watch(sharedPrefsProvider),
  );
});

final chargepointServiceProvider = Provider<ChargepointService>((ref) {
  return ChargepointService(ref.watch(semsClientProvider));
});

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

final pollingServiceProvider = Provider<PollingService>((ref) {
  final prefs = ref.watch(sharedPrefsProvider);
  final intervalSecs = prefs.getInt('polling_interval_seconds') ?? 30;
  final service = PollingService(
    chargepoint: ref.watch(chargepointServiceProvider),
    dao: ref.watch(chargeDaoProvider),
    notifications: ref.watch(notificationServiceProvider),
    interval: Duration(seconds: intervalSecs.clamp(15, 3600)),
  );
  ref.onDispose(service.dispose);
  return service;
});

// Stream of charge history filtered by optional date range
final chargeListProvider =
    StreamProvider.family<List<Charge>, DateFilter>((ref, filter) {
  final dao = ref.watch(chargeDaoProvider);
  return dao.watchCharges(from: filter.from, to: filter.to);
});

class DateFilter {
  const DateFilter({this.from, this.to});
  final DateTime? from;
  final DateTime? to;

  @override
  bool operator ==(Object other) =>
      other is DateFilter && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);
}

final chartDataProvider =
    FutureProvider.family<List<ChartPoint>, ChartPeriod>((ref, period) {
  final dao = ref.watch(chargeDaoProvider);
  return dao.getChartData(period);
});

// Live SOC for history screen header (refreshed every 60s)
final liveSocProvider = StreamProvider<double>((ref) async* {
  final chargepoint = ref.watch(chargepointServiceProvider);
  while (true) {
    try {
      final flow = await chargepoint.fetchStationFlow();
      yield flow.soc;
    } catch (_) {
      // silently ignore, will retry next cycle
    }
    await Future.delayed(const Duration(seconds: 60));
  }
});
