import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:synchronized/synchronized.dart';
import '../../core/config.dart';
import '../../core/database/charge_dao.dart';
import '../../core/database/database.dart';
import '../../core/models/charge_log_entry.dart';
import '../../core/models/charge_snapshot.dart';
import '../../core/services/chargepoint_service.dart';

const kChargingStatus = 2;

T? _loadJson<T>(SharedPreferences prefs, String key,
    T Function(Map<String, dynamic> json) fromJson) {
  final json = prefs.getString(key);
  return json == null ? null : fromJson(jsonDecode(json) as Map<String, dynamic>);
}

DateTime _fromMs(Object? ms) => DateTime.fromMillisecondsSinceEpoch(ms as int);

double _toDouble(Object? value) => (value as num).toDouble();

class ActiveSession {
  const ActiveSession({
    required this.startedAt,
    required this.startSoc,
    required this.maxPowerKw,
    required this.snapshot,
  });

  final DateTime startedAt;
  final double startSoc;
  final double maxPowerKw;
  final ChargeSnapshot snapshot;

  ActiveSession withSnapshot(ChargeSnapshot next) => ActiveSession(
        startedAt: startedAt,
        startSoc: startSoc,
        maxPowerKw: max(maxPowerKw, next.powerKw),
        snapshot: next,
      );

  factory ActiveSession.fromJson(Map<String, dynamic> json) => ActiveSession(
        startedAt: _fromMs(json['startedAtMs']),
        startSoc: _toDouble(json['startSoc']),
        maxPowerKw: _toDouble(json['maxPowerKw']),
        snapshot: ChargeSnapshot.fromJson(json['snapshot'] as Map<String, dynamic>),
      );

  Map<String, dynamic> toJson() => {
        'startedAtMs': startedAt.millisecondsSinceEpoch,
        'startSoc': startSoc,
        'maxPowerKw': maxPowerKw,
        'snapshot': snapshot.toJson(),
      };

  static ActiveSession? load(SharedPreferences prefs) =>
      _loadJson(prefs, kPrefActiveSession, ActiveSession.fromJson);

  Future<void> save(SharedPreferences prefs) =>
      prefs.setString(kPrefActiveSession, jsonEncode(toJson()));
}

class FinishedCharge {
  const FinishedCharge({
    required this.startTime,
    required this.endTime,
    required this.energyKwh,
    required this.peakPowerKw,
    required this.durationMinutes,
    required this.sessionId,
    required this.startSoc,
    required this.endSoc,
  });

  factory FinishedCharge.of(ActiveSession session, ChargeLogEntry? log,
          {required double endSoc}) =>
      FinishedCharge(
        startTime: log?.startTime ?? session.startedAt,
        endTime: log?.endTime ?? DateTime.now(),
        energyKwh: log?.energyKwh ?? session.snapshot.energyKwh,
        peakPowerKw: session.maxPowerKw,
        durationMinutes: log?.durationMinutes ?? session.snapshot.durationMinutes,
        sessionId: log?.serialNumber ?? '',
        startSoc: session.startSoc,
        endSoc: endSoc,
      );

  final DateTime startTime;
  final DateTime endTime;
  final double energyKwh;
  final double peakPowerKw;
  final int durationMinutes;
  final String sessionId;
  final double startSoc;
  final double endSoc;

  factory FinishedCharge.fromJson(Map<String, dynamic> json) => FinishedCharge(
        startTime: _fromMs(json['startTimeMs']),
        endTime: _fromMs(json['endTimeMs']),
        energyKwh: _toDouble(json['energyKwh']),
        peakPowerKw: _toDouble(json['peakPowerKw']),
        durationMinutes: json['durationMinutes'] as int,
        sessionId: json['sessionId'] as String,
        startSoc: _toDouble(json['startSoc']),
        endSoc: _toDouble(json['endSoc']),
      );

  Map<String, dynamic> toJson() => {
        'startTimeMs': startTime.millisecondsSinceEpoch,
        'endTimeMs': endTime.millisecondsSinceEpoch,
        'energyKwh': energyKwh,
        'peakPowerKw': peakPowerKw,
        'durationMinutes': durationMinutes,
        'sessionId': sessionId,
        'startSoc': startSoc,
        'endSoc': endSoc,
      };

  ChargesCompanion toCompanion() => ChargesCompanion.insert(
        startTime: startTime,
        endTime: endTime,
        energyKwh: energyKwh,
        peakPowerKw: peakPowerKw,
        durationMinutes: durationMinutes,
        sessionId: sessionId,
        homeBatStartSoc: startSoc,
        homeBatEndSoc: endSoc,
      );

  static FinishedCharge? load(SharedPreferences prefs) =>
      _loadJson(prefs, kPrefPendingCharge, FinishedCharge.fromJson);

  Future<void> save(SharedPreferences prefs) =>
      prefs.setString(kPrefPendingCharge, jsonEncode(toJson()));
}

final _pendingLock = Lock();

Future<void> storePendingCharge(SharedPreferences prefs, ChargeDao dao) =>
    _pendingLock.synchronized(() async {
      await prefs.reload();
      final charge = FinishedCharge.load(prefs);
      if (charge == null) return;
      await dao.insertCharge(charge.toCompanion());
      await prefs.remove(kPrefPendingCharge);
    });

sealed class PollResult {}

final class SessionUpdated implements PollResult {
  const SessionUpdated(this.session, this.flow);
  final ActiveSession session;
  final StationFlow flow;
}

final class SessionFinished implements PollResult {
  const SessionFinished(this.charge);
  final FinishedCharge charge;
}

class ChargeSessionTracker {
  ChargeSessionTracker(this._chargepoint, this._prefs, this._session);

  final ChargepointService _chargepoint;
  final SharedPreferences _prefs;
  ActiveSession _session;

  static Future<ActiveSession> start(
      ChargepointService chargepoint, SharedPreferences prefs) async {
    final snapshot = await chargepoint.fetchSnapshot();
    if (snapshot.status != kChargingStatus) {
      throw Exception('Charger is not active (status=${snapshot.status})');
    }
    final flow = await chargepoint.fetchStationFlow();
    final session = ActiveSession(
      startedAt: DateTime.now(),
      startSoc: flow.soc,
      maxPowerKw: snapshot.powerKw,
      snapshot: snapshot,
    );
    await session.save(prefs);
    return session;
  }

  Future<PollResult> poll() async {
    final snapshot = await _chargepoint.fetchSnapshot();
    final flow = await _chargepoint.fetchStationFlow();
    if (snapshot.status == kChargingStatus) {
      _session = _session.withSnapshot(snapshot);
      await _session.save(_prefs);
      return SessionUpdated(_session, flow);
    }
    final log = await _chargepoint.fetchLatestChargeLog();
    final charge = FinishedCharge.of(_session, log, endSoc: flow.soc);
    await charge.save(_prefs);
    await _prefs.remove(kPrefActiveSession);
    await _prefs.remove(kPrefUnplugTimerEndMs);
    return SessionFinished(charge);
  }
}
