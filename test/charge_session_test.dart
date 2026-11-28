import 'dart:io';

import 'package:chargetracker/core/config.dart';
import 'package:chargetracker/core/database/charge_dao.dart';
import 'package:chargetracker/core/database/database.dart';
import 'package:chargetracker/core/models/charge_snapshot.dart';
import 'package:chargetracker/core/services/chargepoint_service.dart';
import 'package:chargetracker/core/services/sems_client.dart';
import 'package:chargetracker/features/active_charge/charge_session.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fake_sems.dart';

class FakeCharger extends FakeSems {
  FakeCharger(super.validToken);

  int status = kChargingStatus;
  double powerKw = 7;
  bool offline = false;
  bool empty = false;

  @override
  Object? dataFor(String path) {
    if (offline) throw const SocketException('offline');
    if (empty) return null;
    if (path.endsWith('getLastCharge')) {
      return {
        'chargeLog': {
          'status': status,
          'currentChargeQuantity': 12.5,
          'chargeTimeLength': 95,
          'pevChar': powerKw,
        },
      };
    }
    if (path.endsWith('queryChargeLogList')) {
      return {
        'dataList': [
          {
            'chargeSerialNumber': 'S1',
            'chargeStartTime': '2026-11-28 18:05:00',
            'chargeEndTime': '2026-11-28 19:45:00',
            'currentChargeQuantity': 14.2,
            'chargeTimeLength': 100,
          },
        ],
      };
    }
    return {'soc': 80};
  }
}

final validToken = {kSecureSemsToken: tokenJson('a')};

final persisted = ActiveSession(
  startedAt: DateTime(2026, 11, 28, 18),
  startSoc: 20,
  maxPowerKw: 11,
  snapshot: const ChargeSnapshot(
      status: kChargingStatus, energyKwh: 10, durationMinutes: 80, powerKw: 7),
);

Future<(ChargeSessionTracker, SharedPreferences)> resumeTracker(FakeCharger server,
    {required Map<String, String> storage}) async {
  final (client, _) = await makeClient(server, storage: storage);
  final prefs = await SharedPreferences.getInstance();
  await persisted.save(prefs);
  await prefs.setInt(kPrefUnplugTimerEndMs, 1);
  final session = ActiveSession.load(prefs)!;
  return (ChargeSessionTracker(ChargepointService(client), prefs, session), prefs);
}

void main() {
  final recentLogin = DateTime.now().millisecondsSinceEpoch.toString();
  final failures = <(String, FakeCharger, Map<String, String>, void Function(FakeCharger), Matcher)>[
    ('network error', FakeCharger('a')..offline = true, validToken,
        (s) => s.offline = false, isA<DioException>()),
    ('empty reply', FakeCharger('a')..empty = true, validToken,
        (s) => s.empty = false, isA<FormatException>()),
    ('relogin backoff', FakeCharger('other'),
        {kSecureSemsToken: tokenJson('stale'), kSecureSemsLastLoginMs: recentLogin},
        (s) => s.validToken = 'stale', isA<ReloginBackoffException>()),
  ];
  for (final (name, server, storage, heal, error) in failures) {
    test('$name keeps the session until the next successful poll', () async {
      final (tracker, prefs) = await resumeTracker(server, storage: storage);

      for (var i = 0; i < 3; i++) {
        await expectLater(tracker.poll(), throwsA(error));
      }
      expect(ActiveSession.load(prefs)?.toJson(), persisted.toJson());
      expect(FinishedCharge.load(prefs), isNull);

      heal(server);
      server.powerKw = 12;

      expect(await tracker.poll(), isA<SessionUpdated>());
      expect(ActiveSession.load(prefs)!.maxPowerKw, 12);
    });
  }

  test('status != 2 finalises a resumed session into a pending charge', () async {
    final server = FakeCharger('a')..status = 0;
    final (tracker, prefs) = await resumeTracker(server, storage: validToken);

    final result = await tracker.poll() as SessionFinished;

    expect(result.charge.toJson(), {
      'startTimeMs': DateTime(2026, 11, 28, 18, 5).millisecondsSinceEpoch,
      'endTimeMs': DateTime(2026, 11, 28, 19, 45).millisecondsSinceEpoch,
      'energyKwh': 14.2,
      'peakPowerKw': 11.0,
      'durationMinutes': 100,
      'sessionId': 'S1',
      'startSoc': 20.0,
      'endSoc': 80.0,
    });
    expect(FinishedCharge.load(prefs)?.toJson(), result.charge.toJson());
    expect(prefs.getString(kPrefActiveSession), isNull);
    expect(prefs.getInt(kPrefUnplugTimerEndMs), isNull);
  });

  for (final (status, persists) in [(kChargingStatus, true), (1, false)]) {
    test('start with charger status $status persists session: $persists', () async {
      final server = FakeCharger('a')..status = status;
      final (client, _) = await makeClient(server, storage: validToken);
      final prefs = await SharedPreferences.getInstance();

      final start = ChargeSessionTracker.start(ChargepointService(client), prefs);

      if (persists) {
        expect((await start).toJson(), ActiveSession.load(prefs)!.toJson());
        expect(ActiveSession.load(prefs)!.startSoc, 80);
      } else {
        await expectLater(start, throwsException);
        expect(ActiveSession.load(prefs), isNull);
      }
    });
  }

  test('pending charge is inserted into the database exactly once', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final dao = ChargeDao(db);
    await FinishedCharge.of(persisted, null, endSoc: 75).save(prefs);

    await Future.wait([storePendingCharge(prefs, dao), storePendingCharge(prefs, dao)]);

    final charge = (await dao.watchCharges().first).single;
    expect((charge.homeBatStartSoc, charge.homeBatEndSoc, charge.peakPowerKw), (20, 75, 11));
    expect(FinishedCharge.load(prefs), isNull);
  });
}
