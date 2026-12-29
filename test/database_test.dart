import 'dart:io';

import 'package:chargetracker/core/database/charge_dao.dart';
import 'package:chargetracker/core/database/database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'charge_dao_test.dart' show chargeAt;

void main() {
  test('upgrade keeps charges and blocks a second copy from another connection', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/charges.db');
    ChargeDao open() {
      final db = AppDatabase.forTesting(NativeDatabase(file));
      addTearDown(db.close);
      return ChargeDao(db);
    }

    final old = open();
    await old.insertCharge(chargeAt(DateTime(2026, 12, 1)));
    await old.customStatement('DROP INDEX charges_start_time');
    await old.customStatement('PRAGMA user_version = 1');
    await old.attachedDatabase.close();

    final (ui, job) = (open(), open());
    await ui.insertCharge(chargeAt(DateTime(2026, 12, 2)));
    await job.insertCharge(chargeAt(DateTime(2026, 12, 2)));

    final charges = await job.watchCharges().first;
    expect([for (final charge in charges) charge.startTime],
        [DateTime(2026, 12, 2), DateTime(2026, 12, 1)]);
  });
}
