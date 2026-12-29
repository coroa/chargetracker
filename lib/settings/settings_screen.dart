import 'dart:async';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/config.dart';
import '../core/providers.dart';
import '../core/services/google_access.dart';
import '../features/sync/sync_job.dart';
import '../features/active_charge/active_charge_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _stationIdCtrl = TextEditingController();
  final _chargerSnCtrl = TextEditingController();
  final _productModelCtrl = TextEditingController();
  final _pollingCtrl = TextEditingController();
  final _unplugCtrl = TextEditingController();

  bool _loading = true;
  String? _testResult;
  String? _syncStatus;
  late final Timer _syncStatusTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _refreshSyncStatus();
    _syncStatusTimer =
        Timer.periodic(const Duration(seconds: 2), (_) => _refreshSyncStatus());
  }

  Future<void> _load() async {
    final storage = ref.read(secureStorageProvider);
    final prefs = ref.read(sharedPrefsProvider);

    _usernameCtrl.text = await storage.read(key: kSecureSemsUsername) ?? '';
    _passwordCtrl.text = await storage.read(key: kSecureSemsPassword) ?? '';
    _stationIdCtrl.text = prefs.getString(kPrefStationId)!;
    _chargerSnCtrl.text = prefs.getString(kPrefChargerSn)!;
    _productModelCtrl.text = prefs.getString(kPrefProductModel)!;
    _pollingCtrl.text =
        (prefs.getInt(kPrefPollingIntervalSeconds) ?? 30).toString();
    _unplugCtrl.text =
        (prefs.getInt(kPrefDefaultUnplugMinutes) ?? 90).toString();

    setState(() => _loading = false);
  }

  Future<void> _save() async {
    final storage = ref.read(secureStorageProvider);
    final prefs = ref.read(sharedPrefsProvider);

    final username = _usernameCtrl.text.trim();
    final password = _passwordCtrl.text;
    final credentialsChanged =
        username != await storage.read(key: kSecureSemsUsername) ||
            password != await storage.read(key: kSecureSemsPassword);
    await storage.write(key: kSecureSemsUsername, value: username);
    await storage.write(key: kSecureSemsPassword, value: password);
    if (credentialsChanged) {
      await ref.read(semsClientProvider).clearToken();
      ref.invalidate(liveFlowProvider);
    }
    await prefs.setString(kPrefStationId, _stationIdCtrl.text.trim());
    await prefs.setString(kPrefChargerSn, _chargerSnCtrl.text.trim());
    await prefs.setString(kPrefProductModel, _productModelCtrl.text.trim());

    final interval = int.tryParse(_pollingCtrl.text) ?? 30;
    await prefs.setInt(kPrefPollingIntervalSeconds, interval.clamp(15, 3600));

    final unplug = int.tryParse(_unplugCtrl.text) ?? 90;
    await prefs.setInt(kPrefDefaultUnplugMinutes, unplug);

    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Settings saved')));
    }
  }

  Future<void> _testConnection() async {
    setState(() => _testResult = null);
    await _save();
    await ref.read(semsClientProvider).clearToken();
    try {
      final svc = ref.read(chargepointServiceProvider);
      final snapshot = await svc.fetchSnapshot();
      setState(() => _testResult =
          'Connected! Status: ${_statusLabel(snapshot.status)}');
    } catch (e) {
      setState(() => _testResult = 'Error: $e');
    }
  }

  Future<void> _connectGoogle() async {
    try {
      await connectGoogle();
      await _syncNow();
    } on GoogleSignInException catch (e) {
      setState(() => _syncStatus = 'Error: $e');
    }
  }

  Future<void> _syncNow() async {
    await ref.read(sharedPrefsProvider).setString(kPrefSyncStatus, 'Sync requested');
    await requestSync();
    await _refreshSyncStatus();
  }

  Future<void> _refreshSyncStatus() async {
    final prefs = ref.read(sharedPrefsProvider);
    await prefs.reload();
    if (!mounted) return;
    setState(() => _syncStatus = prefs.getString(kPrefSyncStatus));
  }

  String _statusLabel(int status) => switch (status) {
        0 => 'Idle',
        1 => 'Connected (not charging)',
        2 => 'Charging',
        _ => 'Unknown ($status)',
      };

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          TextButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section('SEMS Credentials'),
          _field('Username', _usernameCtrl, keyboard: TextInputType.emailAddress),
          _field('Password', _passwordCtrl, obscure: true),
          const SizedBox(height: 16),
          _section('Charger Settings'),
          _field('Station ID', _stationIdCtrl),
          _field('Charger Serial', _chargerSnCtrl),
          _field('Product Model', _productModelCtrl),
          const SizedBox(height: 8),
          FilledButton(
            onPressed:
                ref.watch(activeChargeProvider).tracking ? null : _testConnection,
            child: const Text('Test Connection'),
          ),
          if (_testResult != null) ...[
            const SizedBox(height: 8),
            Text(_testResult!,
                style: TextStyle(
                  color: _testResult!.startsWith('Error')
                      ? Colors.red
                      : Colors.green,
                )),
          ],
          const SizedBox(height: 16),
          _section('Google Sheets'),
          FilledButton(
              onPressed: _connectGoogle, child: const Text('Connect Google account')),
          OutlinedButton(onPressed: _syncNow, child: const Text('Sync now')),
          if (_syncStatus case final status?) Text(status),
          const SizedBox(height: 16),
          _section('Timing'),
          _field('Polling interval (seconds, min 15)', _pollingCtrl,
              keyboard: TextInputType.number),
          _field('Default unplug reminder (minutes)', _unplugCtrl,
              keyboard: TextInputType.number),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
      );

  Widget _field(
    String label,
    TextEditingController ctrl, {
    bool obscure = false,
    TextInputType keyboard = TextInputType.text,
  }) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: TextField(
          controller: ctrl,
          obscureText: obscure,
          keyboardType: keyboard,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  @override
  void dispose() {
    _syncStatusTimer.cancel();
    for (final c in [
      _usernameCtrl,
      _passwordCtrl,
      _stationIdCtrl,
      _chargerSnCtrl,
      _productModelCtrl,
      _pollingCtrl,
      _unplugCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }
}
