import 'dart:convert';

import 'package:chargetracker/core/config.dart';
import 'package:chargetracker/core/database/charge_dao.dart';
import 'package:chargetracker/core/database/database.dart';
import 'package:chargetracker/core/services/sheets_service.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/sheets/v4.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeSheets {
  final rows = <List<Object?>>[];
  int created = 0;
  bool deleted = false;
  bool loseAppendReply = false;

  SheetsApi get api => SheetsApi(MockClient(_handle));

  Future<http.Response> _handle(http.Request request) async {
    final path = Uri.decodeComponent(request.url.path);
    final body = request.body.isEmpty ? null : jsonDecode(request.body);
    if (path.endsWith('/spreadsheets')) {
      created++;
      deleted = false;
      final header = body['sheets'][0]['data'][0]['rowData'][0]['values'] as List;
      rows
        ..clear()
        ..add([for (final cell in header) cell['userEnteredValue']['stringValue']]);
      return _json({'spreadsheetId': 'sheet$created'});
    }
    if (deleted) return _json({'error': {'code': 404, 'message': 'gone'}}, 404);
    if (path.endsWith(':append')) {
      rows.addAll([for (final row in body['values']) _entered(row as List)]);
      if (loseAppendReply) throw http.ClientException('connection lost');
      return _json({});
    }
    if (path.endsWith(':batchUpdate')) {
      for (final update in body['data']) {
        final row = int.parse(RegExp(r'!A(\d+):H').firstMatch(update['range'] as String)![1]!);
        rows[row - 1] = _entered(update['values'][0] as List);
      }
      return _json({});
    }
    return _json({'values': [for (final row in rows) [row.last]]});
  }

  List<Object?> _entered(List<Object?> row) =>
      [...row.take(7), (row.last as String).replaceFirst("'", '')];

  http.Response _json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});
}

void main() {
  late FakeSheets sheets;
  late ChargeDao dao;
  late SharedPreferences prefs;

  Future<int> sync() => SheetsService(sheets.api, dao, prefs).sync();

  Future<void> addCharge(int day, String sessionId) => dao.insertCharge(ChargesCompanion.insert(
        startTime: DateTime(2026, 12, day, 10, 15, 34),
        endTime: DateTime(2026, 12, day, 13),
        energyKwh: 31.5,
        peakPowerKw: 9.7,
        durationMinutes: 192,
        sessionId: sessionId,
        homeBatStartSoc: 9.5,
        homeBatEndSoc: 10,
      ));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    dao = ChargeDao(db);
    sheets = FakeSheets();
    await addCharge(28, 'S2');
    await addCharge(5, '');
  });

  List<Object?> sessionIds() => [for (final row in sheets.rows.skip(1)) row.last];

  test('first sync creates the spreadsheet and writes all charges by date', () async {
    expect(await sync(), 2);

    expect(prefs.getString(kPrefSpreadsheetId), 'sheet1');
    expect(sheets.rows.first.last, 'Session ID');
    expect(sheets.rows.last, ['2026-12-28 10:15', 192, 31.5, 9.7, 9.5, 10, 'unknown', 'S2']);
    expect(sessionIds(), ['charge-2', 'S2']);
    expect(await sync(), 0);
  });

  test('retry after a lost reply does not duplicate rows', () async {
    sheets.loseAppendReply = true;
    await expectLater(sync(), throwsA(isA<http.ClientException>()));
    sheets.loseAppendReply = false;

    expect(await sync(), 2);

    expect(sessionIds(), ['charge-2', 'S2']);
  });

  test('a new rating updates its row in a sorted sheet and new charges are appended', () async {
    await sync();
    final [header, first, second] = [...sheets.rows];
    sheets.rows.setAll(0, [header, second, first]);
    await dao.updateCharge(const ChargesCompanion(
        id: Value(1), batteryRating: Value('friendly'), syncedToSheets: Value(false)));
    await addCharge(29, 'S3');

    expect(await sync(), 2);

    expect(sessionIds(), ['S2', 'charge-2', 'S3']);
    expect([for (final row in sheets.rows.skip(1)) row[6]], ['friendly', 'unknown', 'unknown']);
  });

  test('a deleted spreadsheet is replaced with all charges on the next sync', () async {
    await sync();
    sheets.deleted = true;
    await addCharge(29, 'S3');

    await expectLater(sync(), throwsA(isA<DetailedApiRequestError>()));
    expect(await sync(), 3);

    expect(prefs.getString(kPrefSpreadsheetId), 'sheet2');
    expect(sessionIds(), ['charge-2', 'S2', 'S3']);
  });
}
