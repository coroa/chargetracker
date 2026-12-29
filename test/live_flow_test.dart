import 'package:chargetracker/core/database/database.dart';
import 'package:chargetracker/core/models/charge_snapshot.dart';
import 'package:chargetracker/core/providers.dart';
import 'package:chargetracker/core/services/chargepoint_service.dart';
import 'package:chargetracker/features/active_charge/active_charge_provider.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fake_sems.dart';

class FailingChargepoint extends ChargepointService {
  FailingChargepoint(super.client);

  int calls = 0;

  @override
  Future<StationFlow> fetchStationFlow() async {
    calls++;
    throw Exception('offline');
  }
}

void main() {
  testWidgets('failed flow is fetched once a minute, also after a refresh', (tester) async {
    final (client, _) = await makeClient(FakeSems('a'));
    final chargepoint = FailingChargepoint(client);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
      databaseProvider.overrideWithValue(db),
      chargepointServiceProvider.overrideWithValue(chargepoint),
    ]);
    container.listen(liveFlowProvider, (_, __) {}, onError: (_, __) {});
    await tester.pump(const Duration(seconds: 50));
    expect(chargepoint.calls, 1);

    container.invalidate(liveFlowProvider);
    await tester.pump(const Duration(seconds: 1));
    expect(chargepoint.calls, 2);

    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(seconds: 10));
    }
    expect(chargepoint.calls, 4);

    container.dispose();
    await tester.pump(const Duration(minutes: 2));
    await db.close();
  });
}
