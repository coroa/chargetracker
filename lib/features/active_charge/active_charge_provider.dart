import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/services/polling_service.dart';

enum ActiveChargeStatus { idle, starting, active, stopping, done, error }

class ActiveChargeState {
  const ActiveChargeState({
    this.status = ActiveChargeStatus.idle,
    this.session,
    this.errorMessage,
    this.unplugTimer,
  });

  final ActiveChargeStatus status;
  final ActiveSessionState? session;
  final String? errorMessage;
  final DateTime? unplugTimer;

  ActiveChargeState copyWith({
    ActiveChargeStatus? status,
    ActiveSessionState? session,
    String? errorMessage,
    DateTime? unplugTimer,
    bool clearTimer = false,
  }) {
    return ActiveChargeState(
      status: status ?? this.status,
      session: session ?? this.session,
      errorMessage: errorMessage ?? this.errorMessage,
      unplugTimer: clearTimer ? null : (unplugTimer ?? this.unplugTimer),
    );
  }
}

class ActiveChargeNotifier extends Notifier<ActiveChargeState> {
  @override
  ActiveChargeState build() => const ActiveChargeState();

  Future<void> startTracking({Duration? unplugTimer}) async {
    state = state.copyWith(status: ActiveChargeStatus.starting);

    final polling = ref.read(pollingServiceProvider);
    final notifications = ref.read(notificationServiceProvider);

    try {
      final initial = await polling.start();

      if (unplugTimer != null) {
        await notifications.scheduleUnplugTimer(unplugTimer);
      }

      final timerEnd =
          unplugTimer != null ? DateTime.now().add(unplugTimer) : null;

      state = ActiveChargeState(
        status: ActiveChargeStatus.active,
        session: initial,
        unplugTimer: timerEnd,
      );

      polling.stateStream.listen((s) {
        if (s.snapshot.status != 2) {
          state = state.copyWith(
              status: ActiveChargeStatus.done, clearTimer: true);
        } else {
          state = state.copyWith(session: s);
        }
      });
    } catch (e) {
      state = ActiveChargeState(
        status: ActiveChargeStatus.error,
        errorMessage: e.toString(),
      );
    }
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
    await notifications.cancelUnplugTimer();
    state = state.copyWith(clearTimer: true);
  }

  void reset() {
    state = const ActiveChargeState();
  }
}

final activeChargeProvider =
    NotifierProvider<ActiveChargeNotifier, ActiveChargeState>(
        ActiveChargeNotifier.new);
