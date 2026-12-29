import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/config.dart';
import '../../core/models/charge_snapshot.dart';
import '../../core/providers.dart';
import '../../core/services/sems_client.dart';
import 'charge_session.dart';
import 'charge_task.dart';
export '../../core/services/sems_client.dart' show ReloginBackoffException;

enum ActiveChargeStatus { idle, starting, active, stopping, error }

class ActiveChargeState {
  const ActiveChargeState({
    this.status = ActiveChargeStatus.idle,
    this.session,
    this.error,
    this.unplugTimer,
  });

  static const _keep = Object();

  final ActiveChargeStatus status;
  final ActiveSession? session;
  final Object? error;
  final DateTime? unplugTimer;

  bool get tracking => session != null;

  ActiveChargeState copyWith({
    ActiveChargeStatus? status,
    ActiveSession? session,
    Object? error = _keep,
    Object? unplugTimer = _keep,
  }) {
    return ActiveChargeState(
      status: status ?? this.status,
      session: session ?? this.session,
      error: identical(error, _keep) ? this.error : error,
      unplugTimer: identical(unplugTimer, _keep)
          ? this.unplugTimer
          : unplugTimer as DateTime?,
    );
  }
}

class ActiveChargeNotifier extends Notifier<ActiveChargeState> {
  SharedPreferences get _prefs => ref.read(sharedPrefsProvider);

  @override
  ActiveChargeState build() {
    FlutterForegroundTask.addTaskDataCallback(_onTaskData);
    ref.onDispose(() => FlutterForegroundTask.removeTaskDataCallback(_onTaskData));
    Future.microtask(_restore);

    final session = ActiveSession.load(_prefs);
    if (session == null) return const ActiveChargeState();
    final endMs = _prefs.getInt(kPrefUnplugTimerEndMs);
    return ActiveChargeState(
      status: ActiveChargeStatus.active,
      session: session,
      unplugTimer: endMs != null ? DateTime.fromMillisecondsSinceEpoch(endMs) : null,
    );
  }

  Future<void> _restore() async {
    await _storePendingCharge();
    if (!state.tracking) return;
    if (ActiveSession.load(_prefs) == null) {
      state = const ActiveChargeState();
      return;
    }
    await resumeService();
  }

  Future<void> resumeService() async {
    if (await FlutterForegroundTask.isRunningService) {
      FlutterForegroundTask.sendDataToTask(TaskCommand.sync.name);
      return;
    }
    try {
      await startChargeService(_prefs);
      state = state.copyWith(status: ActiveChargeStatus.active, error: null);
    } catch (e) {
      state = state.copyWith(status: ActiveChargeStatus.error, error: e);
    }
  }

  Future<void> _storePendingCharge() async {
    final dao = ref.read(chargeDaoProvider);
    await storePendingCharge(_prefs, dao);
    dao.refreshCharges();
  }

  void _onTaskData(Object data) {
    final message = jsonDecode(data as String) as Map<String, dynamic>;
    switch (TaskEvent.values.byName(message['event'] as String)) {
      case TaskEvent.update:
        final flow = StationFlow.fromJson(message['flow'] as Map<String, dynamic>);
        final session = ActiveSession.fromJson(message['session'] as Map<String, dynamic>);
        ref.read(liveFlowProvider.notifier).push(flow);
        state = state.copyWith(
            status: ActiveChargeStatus.active, session: session, error: null);
      case TaskEvent.error:
        final retryAtMs = message['retryAtMs'] as int?;
        final error = retryAtMs == null
            ? message['message']
            : ReloginBackoffException(DateTime.fromMillisecondsSinceEpoch(retryAtMs)
                .difference(DateTime.now()));
        state = state.copyWith(status: ActiveChargeStatus.active, error: error);
      case TaskEvent.finished:
        _onFinished();
    }
  }

  Future<void> _onFinished() async {
    await _storePendingCharge();
    state = const ActiveChargeState();
  }

  Future<void> startTracking({Duration? unplugTimer}) async {
    state = const ActiveChargeState(status: ActiveChargeStatus.starting);
    final notifications = ref.read(notificationServiceProvider);
    try {
      await requestServicePermissions();
      final chargepoint = ref.read(chargepointServiceProvider);
      final session = await ChargeSessionTracker.start(chargepoint, _prefs);
      final timerEnd =
          unplugTimer != null ? DateTime.now().add(unplugTimer) : null;
      if (timerEnd != null) {
        await notifications.scheduleUnplugTimer(unplugTimer!);
        await _prefs.setInt(kPrefUnplugTimerEndMs, timerEnd.millisecondsSinceEpoch);
      } else {
        await _prefs.remove(kPrefUnplugTimerEndMs);
      }
      state = ActiveChargeState(
        status: ActiveChargeStatus.active,
        session: session,
        unplugTimer: timerEnd,
      );
    } catch (e) {
      await notifications.cancelUnplugTimer();
      await _prefs.remove(kPrefActiveSession);
      await _prefs.remove(kPrefUnplugTimerEndMs);
      state = ActiveChargeState(status: ActiveChargeStatus.error, error: e);
      return;
    }
    await resumeService();
  }

  void stopCharging() {
    state = state.copyWith(status: ActiveChargeStatus.stopping);
    FlutterForegroundTask.sendDataToTask(TaskCommand.stop.name);
  }

  Future<void> cancelUnplugTimer() async {
    await ref.read(notificationServiceProvider).cancelUnplugTimer();
    await _prefs.remove(kPrefUnplugTimerEndMs);
    state = state.copyWith(unplugTimer: null);
  }
}

final activeChargeProvider =
    NotifierProvider<ActiveChargeNotifier, ActiveChargeState>(
        ActiveChargeNotifier.new);

final liveFlowProvider =
    AsyncNotifierProvider<LiveFlowNotifier, StationFlow>(LiveFlowNotifier.new,
        retry: (_, __) => null);

class LiveFlowNotifier extends AsyncNotifier<StationFlow> {
  bool get _tracking => ref.read(activeChargeProvider).tracking;

  @override
  Future<StationFlow> build() {
    var disposed = false;
    ref.onDispose(() => disposed = true);
    _loop(() => disposed);
    return _tracking ? Completer<StationFlow>().future : _fetch();
  }

  void push(StationFlow flow) => state = AsyncData(flow);

  Future<StationFlow> _fetch() =>
      ref.read(chargepointServiceProvider).fetchStationFlow();

  Future<void> _loop(bool Function() isDisposed) async {
    await Future.delayed(const Duration(seconds: 60));
    while (!isDisposed()) {
      Duration delay = const Duration(seconds: 60);
      if (!_tracking) {
        try {
          final flow = await _fetch();
          if (!isDisposed()) state = AsyncData(flow);
        } on ReloginBackoffException catch (e) {
          if (!isDisposed()) state = AsyncError(e, StackTrace.current);
          delay = e.remaining + const Duration(seconds: 5);
          debugPrint('[LiveFlowNotifier] backoff: waiting ${delay.inSeconds}s before retry');
        } catch (e, stack) {
          if (!isDisposed()) state = AsyncError(e, stack);
        }
      }
      await Future.delayed(delay);
    }
  }
}
