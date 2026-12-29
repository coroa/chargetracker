import 'dart:io';
import 'package:googleapis/sheets/v4.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';
import '../database/charge_dao.dart';
import '../database/database.dart';

const _sheetName = 'Charges';
const _sessionIdColumn = 'H';
const _header = [
  'Date',
  'Duration (min)',
  'Energy (kWh)',
  'Peak Power (kW)',
  'Home Bat. Start (%)',
  'Home Bat. End (%)',
  'Battery Rating',
  'Session ID',
];

class SheetsService {
  SheetsService(this._api, this._dao, this._prefs);

  final SheetsApi _api;
  final ChargeDao _dao;
  final SharedPreferences _prefs;

  Future<int> sync() async {
    final charges = await _dao.getUnsyncedCharges();
    if (charges.isEmpty) return 0;
    try {
      final id = _prefs.getString(kPrefSpreadsheetId) ?? await _createSpreadsheet();
      await _write(id, charges);
    } on DetailedApiRequestError catch (e) {
      if (e.status == HttpStatus.notFound) await _forgetSpreadsheet();
      rethrow;
    }
    await _dao.markSynced([for (final charge in charges) charge.id]);
    return charges.length;
  }

  Future<void> _write(String id, List<Charge> charges) async {
    final values = _api.spreadsheets.values;
    final column =
        await values.get(id, '$_sheetName!$_sessionIdColumn:$_sessionIdColumn');
    final rowOf = {
      for (final (index, cells) in (column.values ?? const []).indexed)
        if (cells.isNotEmpty) '${cells.first}': index + 1,
    };

    final updates = <ValueRange>[];
    final additions = <List<Object?>>[];
    for (final charge in charges) {
      final row = rowOf[_rowKey(charge)];
      if (row == null) {
        additions.add(_cells(charge));
      } else {
        updates.add(ValueRange(
            range: '$_sheetName!A$row:$_sessionIdColumn$row', values: [_cells(charge)]));
      }
    }
    if (updates.isNotEmpty) {
      final request =
          BatchUpdateValuesRequest(data: updates, valueInputOption: 'USER_ENTERED');
      await values.batchUpdate(request, id);
    }
    if (additions.isNotEmpty) {
      await values.append(
          ValueRange(values: additions), id, '$_sheetName!A:$_sessionIdColumn',
          valueInputOption: 'USER_ENTERED', insertDataOption: 'INSERT_ROWS');
    }
  }

  Future<String> _createSpreadsheet() async {
    final header = RowData(values: [
      for (final title in _header)
        CellData(userEnteredValue: ExtendedValue(stringValue: title)),
    ]);
    final created = await _api.spreadsheets.create(Spreadsheet(
      properties: SpreadsheetProperties(title: 'ChargeTracker'),
      sheets: [
        Sheet(
          properties: SheetProperties(title: _sheetName),
          data: [GridData(rowData: [header])],
        ),
      ],
    ));
    final id = created.spreadsheetId!;
    await _prefs.setString(kPrefSpreadsheetId, id);
    return id;
  }

  Future<void> _forgetSpreadsheet() async {
    await _prefs.remove(kPrefSpreadsheetId);
    await _dao.markAllUnsynced();
  }
}

String _rowKey(Charge charge) =>
    charge.sessionId.isEmpty ? 'charge-${charge.id}' : charge.sessionId;

List<Object?> _cells(Charge charge) => [
      charge.startTime.toIso8601String().substring(0, 16).replaceFirst('T', ' '),
      charge.durationMinutes,
      charge.energyKwh,
      charge.peakPowerKw,
      charge.homeBatStartSoc,
      charge.homeBatEndSoc,
      charge.batteryRating,
      "'${_rowKey(charge)}",
    ];
