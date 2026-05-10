import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'active_charge_provider.dart';

class TrackChargeScreen extends ConsumerStatefulWidget {
  const TrackChargeScreen({super.key});

  @override
  ConsumerState<TrackChargeScreen> createState() => _TrackChargeScreenState();
}

class _TrackChargeScreenState extends ConsumerState<TrackChargeScreen> {
  Duration _unplugDuration = const Duration(minutes: 90);
  bool _useTimer = true;

  @override
  void initState() {
    super.initState();
    // Reset to idle each time the screen is opened, unless already tracking
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final status = ref.read(activeChargeProvider).status;
      if (status == ActiveChargeStatus.done || status == ActiveChargeStatus.error) {
        ref.read(activeChargeProvider.notifier).reset();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(activeChargeProvider);

    // Auto-navigate to history when session ends
    ref.listen(activeChargeProvider, (_, next) {
      if (next.status == ActiveChargeStatus.done) {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    });

    return switch (state.status) {
      ActiveChargeStatus.idle || ActiveChargeStatus.error => _buildStartScreen(state),
      ActiveChargeStatus.starting => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      ActiveChargeStatus.active ||
      ActiveChargeStatus.stopping ||
      ActiveChargeStatus.done =>
        _buildActiveScreen(state),
    };
  }

  Widget _buildStartScreen(ActiveChargeState state) {
    return Scaffold(
      appBar: AppBar(title: const Text('Track Charge')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.errorMessage != null)
              Card(
                color: Colors.red[50],
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(state.errorMessage!,
                      style: const TextStyle(color: Colors.red)),
                ),
              ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('Set unplug reminder'),
              value: _useTimer,
              onChanged: (v) => setState(() => _useTimer = v),
            ),
            if (_useTimer) ...[
              const SizedBox(height: 8),
              ListTile(
                title: const Text('Remind after'),
                trailing: TextButton(
                  onPressed: _pickDuration,
                  child: Text('${_unplugDuration.inMinutes} min'),
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              icon: const Icon(Icons.bolt),
              label: const Text('Start Tracking'),
              onPressed: () {
                ref.read(activeChargeProvider.notifier).startTracking(
                      unplugTimer: _useTimer ? _unplugDuration : null,
                    );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveScreen(ActiveChargeState state) {
    final session = state.session;
    final stopping = state.status == ActiveChargeStatus.stopping;

    return Scaffold(
      appBar: AppBar(title: const Text('Charging')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (session != null) ...[
              _statCard('Power', '${session.snapshot.powerKw.toStringAsFixed(1)} kW'),
              const SizedBox(height: 12),
              _statCard('Energy', '${session.snapshot.energyKwh.toStringAsFixed(2)} kWh'),
              const SizedBox(height: 12),
              _statCard('Duration', _formatDuration(session.snapshot.durationMinutes)),
              const SizedBox(height: 12),
              _statCard('🏠🔋 Home battery', '${session.batterySoc.toInt()}%'),
            ],
            if (state.unplugTimer != null) ...[
              const SizedBox(height: 20),
              _UnplugCountdown(target: state.unplugTimer!),
              TextButton(
                onPressed: () =>
                    ref.read(activeChargeProvider.notifier).cancelUnplugTimer(),
                child: const Text('Cancel reminder'),
              ),
            ],
            const Spacer(),
            FilledButton(
              onPressed: stopping
                  ? null
                  : () =>
                      ref.read(activeChargeProvider.notifier).stopCharging(),
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: stopping
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Text('Stop Charging'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String label, String value) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 16)),
            Text(value,
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  String _formatDuration(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return h > 0 ? '${h}h ${m}min' : '${m}min';
  }

  Future<void> _pickDuration() async {
    final controller = TextEditingController(
        text: _unplugDuration.inMinutes.toString());
    final result = await showDialog<int>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Reminder duration (minutes)'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () =>
                  Navigator.pop(context, int.tryParse(controller.text)),
              child: const Text('OK')),
        ],
      ),
    );
    if (result != null && result > 0) {
      setState(() => _unplugDuration = Duration(minutes: result));
    }
  }
}

class _UnplugCountdown extends StatefulWidget {
  const _UnplugCountdown({required this.target});
  final DateTime target;

  @override
  State<_UnplugCountdown> createState() => _UnplugCountdownState();
}

class _UnplugCountdownState extends State<_UnplugCountdown> {
  late Timer _timer;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _update();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _update());
  }

  void _update() {
    final r = widget.target.difference(DateTime.now());
    setState(() => _remaining = r.isNegative ? Duration.zero : r);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = _remaining.inMinutes;
    final s = _remaining.inSeconds % 60;
    return Text(
      'Reminder in $m:${s.toString().padLeft(2, '0')}',
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 16, color: Colors.orange),
    );
  }
}
