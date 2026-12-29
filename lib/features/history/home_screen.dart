import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/charge_snapshot.dart';
import '../../core/providers.dart';
import '../../core/services/charge_csv.dart';
import '../../core/services/notification_service.dart';
import '../../core/widgets/backoff_countdown.dart';
import '../active_charge/active_charge_provider.dart';
import '../active_charge/charge_session.dart';
import 'charge_list_tile.dart';
import 'history_filter_bar.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  DateFilter _filter = const DateFilter();
  Duration _unplugDuration = const Duration(minutes: 90);
  bool _useTimer = true;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle =
        AppLifecycleListener(onResume: ref.read(chargeDaoProvider).refreshCharges);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chargesAsync = ref.watch(chargeListProvider(_filter));
    final activeState = ref.watch(activeChargeProvider);
    final canStart = !activeState.tracking &&
        activeState.status != ActiveChargeStatus.starting;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Charge Tracker'),
        actions: [
          IconButton(
            icon: const Icon(Icons.bar_chart),
            onPressed: () => Navigator.pushNamed(context, '/charts'),
          ),
          IconButton(
            icon: const Icon(Icons.file_download),
            tooltip: 'Export charges as CSV',
            onPressed: _exportCsv,
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.pushNamed(context, '/settings'),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildTopSection(activeState),
          if (canStart)
            HistoryFilterBar(
                onFilterChanged: (f) => setState(() => _filter = f)),
          Expanded(
            child: chargesAsync.when(
              data: (charges) => charges.isEmpty
                  ? const Center(child: Text('No charges recorded yet.'))
                  : RefreshIndicator(
                      onRefresh: () async =>
                          ref.invalidate(chargeListProvider(_filter)),
                      child: ListView.separated(
                        itemCount: charges.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) =>
                            ChargeListTile(charge: charges[i]),
                      ),
                    ),
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
      floatingActionButton: canStart
          ? FloatingActionButton.extended(
              onPressed: () => _showStartSheet(context),
              icon: const Icon(Icons.bolt),
              label: const Text('Track Charge'),
            )
          : null,
    );
  }

  Widget _buildTopSection(ActiveChargeState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildFlowCard(),
        if (state.error case final error?)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Card(
              color: Colors.orange[50],
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: error is ReloginBackoffException
                    ? BackoffCountdown(exception: error)
                    : Text(error.toString(),
                        style: const TextStyle(color: Colors.red)),
              ),
            ),
          ),
        if (state.status == ActiveChargeStatus.starting)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (state.tracking) _buildActiveSection(state),
      ],
    );
  }

  Widget _buildFlowCard() {
    final flowAsync = ref.watch(liveFlowProvider);
    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: flowAsync.when(
          data: (f) => _FlowGrid(flow: f),
          loading: () => const Center(
              child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))),
          error: (e, _) => e is ReloginBackoffException
              ? BackoffCountdown(exception: e)
              : Text(e.toString(), style: const TextStyle(color: Colors.orange)),
        ),
      ),
    );
  }

  Widget _buildActiveSection(ActiveChargeState state) {
    final session = state.session;
    final stopping = state.status == ActiveChargeStatus.stopping;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (session != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: _ChargeGrid(session: session),
              ),
            ),
          if (state.unplugTimer != null) ...[
            const SizedBox(height: 8),
            _UnplugCountdown(
              target: state.unplugTimer!,
              onCancel: () =>
                  ref.read(activeChargeProvider.notifier).cancelUnplugTimer(),
            ),
          ],
          const SizedBox(height: 8),
          if (state.status == ActiveChargeStatus.error)
            FilledButton(
              onPressed: () =>
                  ref.read(activeChargeProvider.notifier).resumeService(),
              child: const Text('Retry Tracking'),
            )
          else
            FilledButton(
              onPressed: stopping
                  ? null
                  : () => ref.read(activeChargeProvider.notifier).stopCharging(),
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: stopping
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Text('Stop Charging'),
            ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Future<void> _exportCsv() async {
    final charges = await ref.read(chargeDaoProvider).watchCharges().first;
    final date = DateTime.now().toIso8601String().substring(0, 10);
    final saved = await FilePicker.saveFile(
      fileName: 'chargetracker-$date.csv',
      bytes: utf8.encode(chargesToCsv(charges)),
      mimeType: 'text/csv',
    );
    if (saved != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Exported ${charges.length} charges')));
    }
  }

  Future<void> _showStartSheet(BuildContext context) async {
    final result = await showModalBottomSheet<({Duration duration, bool useTimer})>(
      context: context,
      builder: (_) => _StartSheet(
        unplugDuration: _unplugDuration,
        useTimer: _useTimer,
      ),
    );
    if (result != null) {
      _unplugDuration = result.duration;
      _useTimer = result.useTimer;
      ref.read(activeChargeProvider.notifier).startTracking(
            unplugTimer: result.useTimer ? result.duration : null,
          );
    }
  }
}

class _ChargeGrid extends StatelessWidget {
  const _ChargeGrid({required this.session});
  final ActiveSession session;

  @override
  Widget build(BuildContext context) {
    final s = session.snapshot;
    return Column(
      children: [
        Row(children: [
          Expanded(child: _FlowCell(label: '⚡ Power', value: '${s.powerKw.toStringAsFixed(1)} kW')),
          Expanded(child: _FlowCell(label: '🔌 Energy', value: '${s.energyKwh.toStringAsFixed(2)} kWh')),
          Expanded(child: _FlowCell(label: '⏱ Duration', value: formatDuration(s.durationMinutes))),
        ]),
      ],
    );
  }
}

class _StartSheet extends StatefulWidget {
  const _StartSheet({required this.unplugDuration, required this.useTimer});

  final Duration unplugDuration;
  final bool useTimer;

  @override
  State<_StartSheet> createState() => _StartSheetState();
}

class _StartSheetState extends State<_StartSheet> {
  late Duration _duration;
  late bool _useTimer;

  @override
  void initState() {
    super.initState();
    _duration = widget.unplugDuration;
    _useTimer = widget.useTimer;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Start Tracking', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Set unplug reminder'),
            value: _useTimer,
            onChanged: (v) => setState(() => _useTimer = v),
          ),
          if (_useTimer)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Remind after'),
              trailing: TextButton(
                onPressed: _pickDuration,
                child: Text('${_duration.inMinutes} min'),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.bolt),
            label: const Text('Start Tracking'),
            onPressed: () => Navigator.pop(
                context, (duration: _duration, useTimer: _useTimer)),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDuration() async {
    final controller =
        TextEditingController(text: _duration.inMinutes.toString());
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
      setState(() => _duration = Duration(minutes: result));
    }
  }
}

class _UnplugCountdown extends StatefulWidget {
  const _UnplugCountdown({required this.target, required this.onCancel});
  final DateTime target;
  final VoidCallback onCancel;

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
    return GestureDetector(
      onTap: widget.onCancel,
      child: Text.rich(
        TextSpan(
          text: 'Unplug in $m:${s.toString().padLeft(2, '0')}',
          style: const TextStyle(fontSize: 16, color: Colors.orange),
          children: const [
            TextSpan(
              text: ' (cancel)',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

class _FlowGrid extends StatelessWidget {
  const _FlowGrid({required this.flow});
  final StationFlow flow;

  @override
  Widget build(BuildContext context) {
    final evValue = flow.evKw > 0.05
        ? '${flow.evKw.toStringAsFixed(1)} kW'
        : 'Not charging';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(child: _FlowCell(label: '☀️ PV', value: '${flow.pvKw.toStringAsFixed(1)} kW')),
          Expanded(child: _FlowCell(label: '🏠 Load', value: '${flow.loadKw.toStringAsFixed(1)} kW')),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _FlowCell(label: '🔋 Battery', value: '${flow.soc.toInt()}%')),
          Expanded(child: _FlowCell(label: '🚗 EV', value: evValue)),
        ]),
      ],
    );
  }
}

class _FlowCell extends StatelessWidget {
  const _FlowCell({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 14)),
          Text(value,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
