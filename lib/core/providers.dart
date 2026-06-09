import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'config.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'database/database.dart';
import 'database/charge_dao.dart';
import 'services/sems_client.dart';
import 'models/charge_snapshot.dart';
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
  throw UnimplementedError('Override in ProviderScope');
});

final pollingServiceProvider = Provider<PollingService>((ref) {
  final prefs = ref.watch(sharedPrefsProvider);
  final intervalSecs = prefs.getInt(kPrefPollingIntervalSeconds) ?? 30;
  final service = PollingService(
    chargepoint: ref.watch(chargepointServiceProvider),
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

// Live station flow for home screen header (refreshed every 60s)
final liveFlowProvider =
    AsyncNotifierProvider<LiveFlowNotifier, StationFlow>(LiveFlowNotifier.new);

class LiveFlowNotifier extends AsyncNotifier<StationFlow> {
  bool _disposed = false;

  @override
  Future<StationFlow> build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    _loop();
    return ref.read(chargepointServiceProvider).fetchStationFlow();
  }

  Future<void> _loop() async {
    await Future.delayed(const Duration(seconds: 60));
    while (!_disposed) {
      Duration delay = const Duration(seconds: 60);
      try {
        final flow =
            await ref.read(chargepointServiceProvider).fetchStationFlow();
        if (!_disposed) state = AsyncData(flow);
      } on ReloginBackoffException catch (e) {
        if (!_disposed) state = AsyncError(e, StackTrace.current);
        delay = e.remaining + const Duration(seconds: 5);
        debugPrint('[LiveFlowNotifier] backoff: waiting ${delay.inSeconds}s before retry');
      } catch (_) {
        // silently ignore transient errors
      }
      await Future.delayed(delay);
    }
  }
}
