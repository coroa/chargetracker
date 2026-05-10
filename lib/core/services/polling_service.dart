import 'dart:async';
import 'package:drift/drift.dart';
import '../database/database.dart';
import '../database/charge_dao.dart';
import '../models/charge_snapshot.dart';
import '../models/charge_log_entry.dart';
import 'chargepoint_service.dart';
import 'notification_service.dart';

class ActiveSessionState {
  const ActiveSessionState({
    required this.snapshot,
    required this.batterySoc,
    required this.maxPowerKw,
    required this.startSoc,
  });

  final ChargeSnapshot snapshot;
  final double batterySoc;
  final double maxPowerKw;
  final double startSoc;
}

class PollingService {
  PollingService({
    required ChargepointService chargepoint,
    required ChargeDao dao,
    required NotificationService notifications,
    required Duration interval,
  })  : _chargepoint = chargepoint,
        _dao = dao,
        _notifications = notifications,
        _interval = interval;

  final ChargepointService _chargepoint;
  final ChargeDao _dao;
  final NotificationService _notifications;
  final Duration _interval;

  final _stateController = StreamController<ActiveSessionState>.broadcast();
  Stream<ActiveSessionState> get stateStream => _stateController.stream;

  ActiveSessionState? _current;
  ActiveSessionState? get current => _current;

  Timer? _timer;
  double _startSoc = 0;
  double _maxPowerKw = 0;
  int _failCount = 0;
  bool _running = false;

  bool get isRunning => _running;

  Future<ActiveSessionState> start() async {
    final results = await Future.wait([
      _chargepoint.fetchSnapshot(),
      _chargepoint.fetchStationFlow(),
    ]);
    final snapshot = results[0] as ChargeSnapshot;
    final flow = results[1] as StationFlow;

    if (snapshot.status != 2) {
      throw Exception('Charger is not active (status=${snapshot.status})');
    }

    _startSoc = flow.soc;
    _maxPowerKw = snapshot.powerKw;
    _failCount = 0;
    _running = true;

    final state = ActiveSessionState(
      snapshot: snapshot,
      batterySoc: flow.soc,
      maxPowerKw: _maxPowerKw,
      startSoc: _startSoc,
    );
    _current = state;
    _stateController.add(state);

    _timer = Timer.periodic(_interval, (_) => _poll());
    return state;
  }

  Future<void> _poll() async {
    try {
      final results = await Future.wait([
        _chargepoint.fetchSnapshot(),
        _chargepoint.fetchStationFlow(),
      ]);
      final snapshot = results[0] as ChargeSnapshot;
      final flow = results[1] as StationFlow;
      _failCount = 0;

      if (snapshot.powerKw > _maxPowerKw) _maxPowerKw = snapshot.powerKw;

      if (snapshot.status != 2) {
        await _handleSessionEnd(endSoc: flow.soc, snapshot: snapshot);
        return;
      }

      final state = ActiveSessionState(
        snapshot: snapshot,
        batterySoc: flow.soc,
        maxPowerKw: _maxPowerKw,
        startSoc: _startSoc,
      );
      _current = state;
      _stateController.add(state);

      await _notifications.updateForegroundNotification(
        energyKwh: snapshot.energyKwh,
        durationMinutes: snapshot.durationMinutes,
        powerKw: snapshot.powerKw,
        batterySoc: flow.soc,
      );
    } catch (_) {
      _failCount++;
      if (_failCount >= 3) {
        await stop();
      }
    }
  }

  Future<void> _handleSessionEnd({
    required double endSoc,
    required ChargeSnapshot snapshot,
  }) async {
    _timer?.cancel();
    _running = false;

    await _notifications.cancelUnplugTimer();

    ChargeLogEntry? log;
    try {
      log = await _chargepoint.fetchLatestChargeLog();
    } catch (_) {}

    final now = DateTime.now();
    await _dao.insertCharge(ChargesCompanion.insert(
      startTime: log?.startTime ?? now.subtract(Duration(minutes: snapshot.durationMinutes)),
      endTime: log?.endTime ?? now,
      energyKwh: log?.energyKwh ?? snapshot.energyKwh,
      peakPowerKw: _maxPowerKw,
      durationMinutes: log?.durationMinutes ?? snapshot.durationMinutes,
      sessionId: log?.serialNumber ?? '',
      homeBatStartSoc: _startSoc,
      homeBatEndSoc: endSoc,
      batteryRating: const Value('unknown'),
      ratingAttempts: const Value(0),
      syncedToSheets: const Value(false),
    ));

    await _notifications.showSessionComplete(
      energyKwh: log?.energyKwh ?? snapshot.energyKwh,
      durationMinutes: log?.durationMinutes ?? snapshot.durationMinutes,
    );
    await _notifications.cancelForegroundNotification();

    _stateController.add(ActiveSessionState(
      snapshot: const ChargeSnapshot(
          status: 0, energyKwh: 0, durationMinutes: 0, powerKw: 0),
      batterySoc: endSoc,
      maxPowerKw: _maxPowerKw,
      startSoc: _startSoc,
    ));
  }

  Future<void> stop() async {
    _timer?.cancel();
    _running = false;
    await _notifications.cancelForegroundNotification();
  }

  void dispose() {
    _timer?.cancel();
    _stateController.close();
  }
}
