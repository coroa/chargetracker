import 'package:chargetracker/core/config.dart';
import 'package:chargetracker/core/database/charge_dao.dart';
import 'package:chargetracker/core/database/database.dart';
import 'package:chargetracker/core/services/battery_rating_service.dart';
import 'package:chargetracker/core/services/chargepoint_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'fake_sems.dart';

Map<String, Object?> curve(Map<String, num?> socByTime) => {
      'dataList': [
        {'item': 'sell', 'powerData': [{'tp': '2026-12-28 00:00:00', 'power': null}], 'unit': 'kWh'},
        {
          'item': 'soc',
          'powerData': [
            for (final MapEntry(:key, :value) in socByTime.entries)
              {'tp': '2026-12-28 $key:00', 'power': value},
          ],
          'unit': '%',
        },
      ],
      'abnormalList': <Object>[],
    };

void main() {
  for (final (name, soc, rating, attempts) in [
    ('full before empty', {'12:00': 9.5, '14:00': 50, '15:00': 99, '20:00': 11}, 'friendly', 0),
    ('empty before full', {'12:00': 100, '14:00': 50, '15:00': 11, '20:00': 99}, 'unfriendly', 0),
    ('neither', {'12:00': 100, '14:00': 50, '15:00': null}, 'unknown', 1),
  ]) {
    test('battery $name after the charge is rated $rating', () async {
      final server = FakeSems('a', flowData: curve(soc));
      final (client, _) = await makeClient(server, storage: {kSecureSemsToken: tokenJson('a')});
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final dao = ChargeDao(db);
      await dao.insertCharge(ChargesCompanion.insert(
        startTime: DateTime(2026, 12, 28, 10),
        endTime: DateTime(2026, 12, 28, 13),
        energyKwh: 1,
        peakPowerKw: 11,
        durationMinutes: 180,
        sessionId: 'S1',
        homeBatStartSoc: 80,
        homeBatEndSoc: 20,
      ));
      await dao.markSynced([1]);

      await BatteryRatingService(dao, ChargepointService(client)).rateUnratedCharges();

      final charge = (await dao.watchCharges().first).single;
      expect((charge.batteryRating, charge.ratingAttempts), (rating, attempts));
      expect(charge.syncedToSheets, rating == 'unknown');
    });
  }
}
