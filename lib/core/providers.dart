import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'database/database.dart';
import 'database/charge_dao.dart';
import 'services/sems_client.dart';
import 'services/chargepoint_service.dart';
import 'services/notification_service.dart';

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
    StreamProvider.family<List<ChartPoint>, ChartPeriod>((ref, period) {
  final dao = ref.watch(chargeDaoProvider);
  return dao.watchChartData(period);
});
