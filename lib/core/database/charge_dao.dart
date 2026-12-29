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

  Future<int> insertCharge(ChargesCompanion entry) => into(charges).insert(entry);

  Future<void> updateCharge(ChargesCompanion entry) =>
      (update(charges)..where((t) => t.id.equals(entry.id.value))).write(entry);

  Future<List<Charge>> getUnratedCharges() => (select(charges)
        ..where((t) =>
            t.batteryRating.equals('unknown') &
            t.ratingAttempts.isSmallerThanValue(10)))
      .get();

  Future<List<Charge>> getUnsyncedCharges() =>
      (select(charges)..where((t) => t.syncedToSheets.equals(false))).get();

  Future<List<ChartPoint>> getChartData(ChartPeriod period) async {
    final format = period == ChartPeriod.week ? '%Y-%W' : '%Y-%m';
    final rows = await customSelect(
      "SELECT strftime('$format', start_time, 'unixepoch', 'localtime') AS period, "
      'SUM(energy_kwh) AS total FROM charges GROUP BY period ORDER BY period',
      readsFrom: {charges},
    ).get();
    return rows
        .map((r) => ChartPoint(
              label: r.read<String>('period'),
              totalKwh: r.read<double>('total'),
            ))
        .toList();
  }
}

enum ChartPeriod { week, month }

class ChartPoint {
  const ChartPoint({required this.label, required this.totalKwh});
  final String label;
  final double totalKwh;
}
