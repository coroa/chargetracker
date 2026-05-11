import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/charge_snapshot.dart';
import 'chargepoint_service.dart';
import 'sems_client.dart';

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

class SessionEndData {
  const SessionEndData({
    required this.endSoc,
    required this.lastSnapshot,
    required this.maxPowerKw,
    required this.startSoc,
  });

  final double endSoc;
  final ChargeSnapshot lastSnapshot;
  final double maxPowerKw;
  final double startSoc;
}

class PollingService {
  PollingService({
    required ChargepointService chargepoint,
    required Duration interval,
  })  : _chargepoint = chargepoint,
        _interval = interval;

  final ChargepointService _chargepoint;
  final Duration _interval;

  StreamController<ActiveSessionState>? _stateController;
  Stream<ActiveSessionState> get stateStream =>
      _stateController?.stream ?? const Stream.empty();

  SessionEndData? sessionEndData;

  Timer? _timer;
  DateTime? _backoffUntil;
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
    _backoffUntil = null;
    _running = true;
    sessionEndData = null;
    _stateController = StreamController<ActiveSessionState>();

    final initial = ActiveSessionState(
      snapshot: snapshot,
      batterySoc: flow.soc,
      maxPowerKw: _maxPowerKw,
      startSoc: _startSoc,
    );
    _stateController!.add(initial);

    _timer = Timer.periodic(_interval, (_) => _poll());
    return initial;
  }

  Future<void> _poll() async {
    if (_backoffUntil != null && DateTime.now().isBefore(_backoffUntil!)) {
      debugPrint('[PollingService] _poll: skipping, in backoff for ${_backoffUntil!.difference(DateTime.now()).inSeconds}s more');
      return;
    }
    try {
      final results = await Future.wait([
        _chargepoint.fetchSnapshot(),
        _chargepoint.fetchStationFlow(),
      ]);
      final snapshot = results[0] as ChargeSnapshot;
      final flow = results[1] as StationFlow;
      _failCount = 0;
      _backoffUntil = null;

      if (snapshot.powerKw > _maxPowerKw) _maxPowerKw = snapshot.powerKw;

      if (snapshot.status != 2) {
        _endSession(endSoc: flow.soc, snapshot: snapshot);
        return;
      }

      _stateController?.add(ActiveSessionState(
        snapshot: snapshot,
        batterySoc: flow.soc,
        maxPowerKw: _maxPowerKw,
        startSoc: _startSoc,
      ));
    } catch (e) {
      if (e is ReloginBackoffException) {
        _backoffUntil = DateTime.now().add(e.remaining + const Duration(seconds: 5));
        debugPrint('[PollingService] _poll: backoff set, pausing until $_backoffUntil');
      } else {
        _failCount++;
        if (_failCount >= 3) stop();
      }
      _stateController?.addError(e);
    }
  }

  void _endSession({required double endSoc, required ChargeSnapshot snapshot}) {
    _timer?.cancel();
    _running = false;
    sessionEndData = SessionEndData(
      endSoc: endSoc,
      lastSnapshot: snapshot,
      maxPowerKw: _maxPowerKw,
      startSoc: _startSoc,
    );
    _stateController?.close();
    _stateController = null;
  }

  void stop() {
    _timer?.cancel();
    _running = false;
    _stateController?.close();
    _stateController = null;
  }

  void dispose() {
    _timer?.cancel();
    _stateController?.close();
  }
}
