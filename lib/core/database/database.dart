import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

@TableIndex(name: 'charges_start_time', columns: {#startTime}, unique: true)
class Charges extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get startTime => dateTime()();
  DateTimeColumn get endTime => dateTime()();
  RealColumn get energyKwh => real()();
  RealColumn get peakPowerKw => real()();
  IntColumn get durationMinutes => integer()();
  TextColumn get sessionId => text()();
  RealColumn get homeBatStartSoc => real()();
  RealColumn get homeBatEndSoc => real()();
  TextColumn get batteryRating => text().withDefault(const Constant('unknown'))();
  IntColumn get ratingAttempts => integer().withDefault(const Constant(0))();
  BoolColumn get syncedToSheets => boolean().withDefault(const Constant(false))();
}

@DriftDatabase(tables: [Charges])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) => m.createIndex(chargesStartTime),
      );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'chargetracker.db'));
    return NativeDatabase.createInBackground(file,
        setup: (db) => db.execute('PRAGMA busy_timeout = 5000'));
  });
}
