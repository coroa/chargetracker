import 'dart:async';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config.dart';
import '../../core/database/database.dart';
import '../../core/models/charge_log_entry.dart';
import '../../core/providers.dart';
import '../../core/services/polling_service.dart';
import '../../core/services/sems_client.dart';
export '../../core/services/sems_client.dart' show ReloginBackoffException;

enum ActiveChargeStatus { idle, starting, active, stopping, error }

class ActiveChargeState {
  const ActiveChargeState({
    this.status = ActiveChargeStatus.idle,
    this.session,
    this.errorMessage,
    this.backoffException,
    this.unplugTimer,
  });

  final ActiveChargeStatus status;
  final ActiveSessionState? session;
  final String? errorMessage;
  final ReloginBackoffException? backoffException;
  final DateTime? unplugTimer;

  ActiveChargeState copyWith({
    ActiveChargeStatus? status,
    ActiveSessionState? session,
    String? errorMessage,
    ReloginBackoffException? backoffException,
    DateTime? unplugTimer,
    bool clearTimer = false,
  }) {
    return ActiveChargeState(
      status: status ?? this.status,
      session: session ?? this.session,
      errorMessage: errorMessage ?? this.errorMessage,
      backoffException: backoffException ?? this.backoffException,
      unplugTimer: clearTimer ? null : (unplugTimer ?? this.unplugTimer),
    );
  }
}

class ActiveChargeNotifier extends Notifier<ActiveChargeState> {
  StreamSubscription<ActiveSessionState>? _subscription;

  @override
  ActiveChargeState build() {
    ref.onDispose(() => _subscription?.cancel());

    final prefs = ref.read(sharedPrefsProvider);
    if (prefs.getBool(kPrefIsTracking) ?? false) {
      final endMs = prefs.getInt(kPrefUnplugTimerEndMs);
      final unplugTimer =
          endMs != null ? DateTime.fromMillisecondsSinceEpoch(endMs) : null;
      // Resume asynchronously after build returns.
      Future.microtask(() => _resume(unplugTimer: unplugTimer));
      return ActiveChargeState(
        status: ActiveChargeStatus.active,
        unplugTimer: unplugTimer,
      );
    }

    return const ActiveChargeState();
  }

  Future<void> _resume({DateTime? unplugTimer}) async {
    final polling = ref.read(pollingServiceProvider);
    try {
      final initial = await polling.start();
      state = ActiveChargeState(
        status: ActiveChargeStatus.active,
        session: initial,
        unplugTimer: unplugTimer,
      );
      _attachSubscription(polling);
    } catch (e) {
      _clearPersistedState();
      state = ActiveChargeState(
        status: ActiveChargeStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  void _attachSubscription(PollingService polling) {
    _subscription = polling.stateStream.listen(
      (s) {
        state = state.copyWith(session: s);
        final soc = switch (ref.read(liveFlowProvider)) {
          AsyncData(:final value) => value.soc,
          _ => 0.0,
        };
        ref.read(notificationServiceProvider).updateForegroundNotification(
          energyKwh: s.snapshot.energyKwh,
          durationMinutes: s.snapshot.durationMinutes,
          powerKw: s.snapshot.powerKw,
          batterySoc: soc,
          unplugAt: state.unplugTimer,
        );
      },
      onError: (e) {
        if (e is ReloginBackoffException) {
          state = state.copyWith(
            status: ActiveChargeStatus.error,
            backoffException: e,
          );
        }
      },
      onDone: () => _onSessionEnded(polling),
    );
  }

  Future<void> startTracking({Duration? unplugTimer}) async {
    state = state.copyWith(status: ActiveChargeStatus.starting);

    final polling = ref.read(pollingServiceProvider);
    final notifications = ref.read(notificationServiceProvider);
    final prefs = ref.read(sharedPrefsProvider);

    try {
      final initial = await polling.start();

      final timerEnd =
          unplugTimer != null ? DateTime.now().add(unplugTimer) : null;

      if (unplugTimer != null) {
        await notifications.scheduleUnplugTimer(unplugTimer);
      }

      await prefs.setBool(kPrefIsTracking, true);
      if (timerEnd != null) {
        await prefs.setInt(
            kPrefUnplugTimerEndMs, timerEnd.millisecondsSinceEpoch);
      } else {
        await prefs.remove(kPrefUnplugTimerEndMs);
      }

      state = ActiveChargeState(
        status: ActiveChargeStatus.active,
        session: initial,
        unplugTimer: timerEnd,
      );

      _attachSubscription(polling);
    } catch (e) {
      state = ActiveChargeState(
        status: ActiveChargeStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> _onSessionEnded(PollingService polling) async {
    final end = polling.sessionEndData;
    final notifications = ref.read(notificationServiceProvider);
    final dao = ref.read(chargeDaoProvider);
    final chargepoint = ref.read(chargepointServiceProvider);

    _clearPersistedState();
    await notifications.cancelUnplugTimer();
    await notifications.cancelForegroundNotification();

    if (end != null) {
      ChargeLogEntry? log;
      try {
        log = await chargepoint.fetchLatestChargeLog();
      } catch (_) {}

      final now = DateTime.now();
      await dao.insertCharge(ChargesCompanion.insert(
        startTime: log?.startTime ??
            now.subtract(Duration(minutes: end.lastSnapshot.durationMinutes)),
        endTime: log?.endTime ?? now,
        energyKwh: log?.energyKwh ?? end.lastSnapshot.energyKwh,
        peakPowerKw: end.maxPowerKw,
        durationMinutes:
            log?.durationMinutes ?? end.lastSnapshot.durationMinutes,
        sessionId: log?.serialNumber ?? '',
        homeBatStartSoc: end.startSoc,
        homeBatEndSoc: end.endSoc,
        batteryRating: const Value('unknown'),
        ratingAttempts: const Value(0),
        syncedToSheets: const Value(false),
      ));

      await notifications.showSessionComplete(
        energyKwh: log?.energyKwh ?? end.lastSnapshot.energyKwh,
        durationMinutes: log?.durationMinutes ?? end.lastSnapshot.durationMinutes,
      );
    }

    state = const ActiveChargeState();
  }

  Future<void> stopCharging() async {
    state = state.copyWith(status: ActiveChargeStatus.stopping);
    try {
      final chargepoint = ref.read(chargepointServiceProvider);
      await chargepoint.stopCharge();
      state = state.copyWith(status: ActiveChargeStatus.active);
    } catch (e) {
      state = state.copyWith(
        status: ActiveChargeStatus.error,
        errorMessage: 'Stop failed: $e',
      );
    }
  }

  Future<void> cancelUnplugTimer() async {
    final notifications = ref.read(notificationServiceProvider);
    final prefs = ref.read(sharedPrefsProvider);
    await notifications.cancelUnplugTimer();
    await prefs.remove(kPrefUnplugTimerEndMs);
    state = state.copyWith(clearTimer: true);
  }

  void _clearPersistedState() {
    final prefs = ref.read(sharedPrefsProvider);
    prefs.remove(kPrefIsTracking);
    prefs.remove(kPrefUnplugTimerEndMs);
  }
}

final activeChargeProvider =
    NotifierProvider<ActiveChargeNotifier, ActiveChargeState>(
        ActiveChargeNotifier.new);
