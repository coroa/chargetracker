import 'package:drift/drift.dart';
import 'database.dart';

part 'charge_dao.g.dart';

@DriftAccessor(tables: [Charges])
class ChargeDao extends DatabaseAccessor<AppDatabase> with _$ChargeDaoMixin {
  ChargeDao(super.db);

  Stream<List<Charge>> watchCharges({DateTime? from, DateTime? to}) {
    return (select(charges)
          ..orderBy([(t) => OrderingTerm.desc(t.startTime)])
          ..where((t) {
            Expression<bool> cond = const Constant(true);
            if (from != null) cond = cond & t.startTime.isBiggerOrEqualValue(from);
            if (to != null) cond = cond & t.startTime.isSmallerOrEqualValue(to);
            return cond;
          }))
        .watch();
  }

  Future<void> insertCharge(ChargesCompanion entry) => into(charges)
      .insert(entry, onConflict: DoNothing(target: [charges.startTime]));

  Future<void> updateCharge(ChargesCompanion entry) =>
      (update(charges)..where((t) => t.id.equals(entry.id.value))).write(entry);

  Future<List<Charge>> getUnratedCharges() => (select(charges)
        ..where((t) =>
            t.batteryRating.equals('unknown') &
            t.ratingAttempts.isSmallerThanValue(10)))
      .get();

  Future<List<Charge>> getUnsyncedCharges() =>
      (select(charges)
            ..where((t) => t.syncedToSheets.equals(false))
            ..orderBy([(t) => OrderingTerm.asc(t.startTime)]))
          .get();

  Future<void> markSynced(List<int> ids) =>
      (update(charges)..where((t) => t.id.isIn(ids)))
          .write(const ChargesCompanion(syncedToSheets: Value(true)));

  Future<void> markAllUnsynced() =>
      update(charges).write(const ChargesCompanion(syncedToSheets: Value(false)));

  void refreshCharges() => attachedDatabase.markTablesUpdated([charges]);

  Stream<List<ChartPoint>> watchChartData(ChartPeriod period) =>
      (select(charges)..orderBy([(t) => OrderingTerm.asc(t.startTime)]))
          .watch()
          .map((rows) => _chartPoints(rows, period));
}

List<ChartPoint> _chartPoints(List<Charge> charges, ChartPeriod period) {
  if (charges.isEmpty) return [];

  final totals = <DateTime, double>{};
  for (final charge in charges) {
    final start = period.startOf(charge.startTime);
    totals[start] = (totals[start] ?? 0) + charge.energyKwh;
  }
  final last = totals.keys.last;
  return [
    for (var start = totals.keys.first; !start.isAfter(last); start = period.next(start))
      ChartPoint(label: period.label(start), totalKwh: totals[start] ?? 0),
  ];
}

enum ChartPeriod {
  week,
  month;

  DateTime startOf(DateTime time) => switch (this) {
        week => DateTime(time.year, time.month, time.day - time.weekday + 1),
        month => DateTime(time.year, time.month),
      };

  DateTime next(DateTime start) => switch (this) {
        week => DateTime(start.year, start.month, start.day + 7),
        month => DateTime(start.year, start.month + 1),
      };

  String label(DateTime start) => switch (this) {
        week => _isoWeekLabel(start),
        month => '${start.year}-${_twoDigits(start.month)}',
      };
}

String _isoWeekLabel(DateTime monday) {
  final thursday = DateTime.utc(monday.year, monday.month, monday.day + 3);
  final week = thursday.difference(DateTime.utc(thursday.year)).inDays ~/ 7 + 1;
  return '${thursday.year}-W${_twoDigits(week)}';
}

String _twoDigits(int value) => value.toString().padLeft(2, '0');

class ChartPoint {
  const ChartPoint({required this.label, required this.totalKwh});
  final String label;
  final double totalKwh;
}
