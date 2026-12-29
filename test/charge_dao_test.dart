import 'package:chargetracker/core/database/charge_dao.dart';
import 'package:chargetracker/core/database/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

ChargesCompanion chargeAt(DateTime start, double energyKwh) => ChargesCompanion.insert(
      startTime: start,
      endTime: start.add(const Duration(hours: 1)),
      energyKwh: energyKwh,
      peakPowerKw: 11,
      durationMinutes: 60,
      sessionId: '$start',
      homeBatStartSoc: 80,
      homeBatEndSoc: 20,
    );

void main() {
  for (final (period, expected) in [
    (ChartPeriod.week, [('2026-19', 1), ('2026-21', 2), ('2026-22', 4)]),
    (ChartPeriod.month, [('2026-05', 3), ('2026-06', 4)]),
  ]) {
    test('chart data is grouped by local ${period.name}', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final dao = ChargeDao(db);
      await dao.insertCharge(chargeAt(DateTime(2026, 5, 11, 12), 1));
      await dao.insertCharge(chargeAt(DateTime(2026, 5, 31, 23, 30), 2));
      await dao.insertCharge(chargeAt(DateTime(2026, 6, 1, 0, 30), 4));

      final points = await dao.getChartData(period);

      expect([for (final p in points) (p.label, p.totalKwh)], expected);
    });
  }
}
