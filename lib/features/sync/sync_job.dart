import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import '../../core/config.dart';
import '../../core/database/charge_dao.dart';
import '../../core/database/database.dart';
import '../../core/services/battery_rating_service.dart';
import '../../core/services/chargepoint_service.dart';
import '../../core/services/google_access.dart';
import '../../core/services/sems_client.dart';
import '../../core/services/sheets_service.dart';
import '../active_charge/charge_session.dart';

const kDailyTask = 'batteryRating';
const _syncTask = 'chargeSync';
const _rateKey = 'rate';

Future<void> registerDailySync() => Workmanager().registerPeriodicTask(
      'battery-rating',
      kDailyTask,
      frequency: const Duration(hours: 24),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );

Future<void> requestSync({bool rate = false}) => Workmanager().registerOneOffTask(
      'charge-sync',
      _syncTask,
      inputData: {_rateKey: rate},
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.replace,
    );

Future<bool> runBackgroundTask(String task, Map<String, dynamic>? input) async {
  if (task == kDailyTask) {
    await requestSync(rate: true);
    return true;
  }
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  Future<void> report(String status) => prefs.setString(
      kPrefSyncStatus, '${DateTime.now().toString().substring(0, 16)}: $status');

  final db = AppDatabase();
  try {
    final count = await _sync(prefs, ChargeDao(db), rate: input![_rateKey] as bool);
    await report('$count charges written');
    return true;
  } on GoogleNotConnectedException catch (e) {
    await report('$e');
    return true;
  } catch (e) {
    await report('Failed, will retry: $e');
    return false;
  } finally {
    await db.close();
  }
}

Future<int> _sync(SharedPreferences prefs, ChargeDao dao, {required bool rate}) async {
  await storePendingCharge(prefs, dao);
  Future<int> upload() => withSheets((api) => SheetsService(api, dao, prefs).sync());
  if (!rate) return upload();
  final client = SemsClient(secureStorage: const FlutterSecureStorage(), prefs: prefs);
  try {
    await BatteryRatingService(dao, ChargepointService(client)).rateUnratedCharges();
  } catch (_) {
    await upload();
    rethrow;
  }
  return upload();
}
