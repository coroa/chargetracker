import 'dart:async';

import 'package:chargetracker/core/database/charge_dao.dart';
import 'package:chargetracker/core/database/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

ChargesCompanion chargeAt(DateTime start) => ChargesCompanion.insert(
      startTime: start,
      endTime: start.add(const Duration(hours: 1)),
      energyKwh: 1,
      peakPowerKw: 11,
      durationMinutes: 60,
      sessionId: '$start',
      homeBatStartSoc: 80,
      homeBatEndSoc: 20,
    );

void main() {
  for (final (period, starts, expected) in [
    (
      ChartPeriod.week,
      [DateTime(2026, 12, 13, 23, 30), DateTime(2026, 12, 14, 0, 30), DateTime(2026, 12, 28), DateTime(2027, 1, 3), DateTime(2027, 1, 4)],
      [('2026-W50', 1), ('2026-W51', 1), ('2026-W52', 0), ('2026-W53', 2), ('2027-W01', 1)],
    ),
    (
      ChartPeriod.month,
      [DateTime(2026, 11, 30, 23, 30), DateTime(2026, 12, 1, 0, 30), DateTime(2026, 12, 31), DateTime(2027, 2, 1)],
      [('2026-11', 1), ('2026-12', 2), ('2027-01', 0), ('2027-02', 1)],
    ),
    (ChartPeriod.month, <DateTime>[], <(String, int)>[]),
  ]) {
    test('${starts.length} charges are totalled per local ${period.name} without gaps', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final dao = ChargeDao(db);
      for (final start in starts) {
        await dao.insertCharge(chargeAt(start));
      }

      final points = await dao.watchChartData(period).first;

      expect([for (final p in points) (p.label, p.totalKwh)], expected);
    });
  }

  test('chart data updates when a charge is added', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final dao = ChargeDao(db);
    final totals = StreamIterator(dao
        .watchChartData(ChartPeriod.month)
        .map((points) => [for (final p in points) p.totalKwh]));
    addTearDown(totals.cancel);

    await totals.moveNext();
    expect(totals.current, isEmpty);

    await dao.insertCharge(chargeAt(DateTime(2026, 12, 1)));
    await totals.moveNext();
    expect(totals.current, [1]);
  });
}
