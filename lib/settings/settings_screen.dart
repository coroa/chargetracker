import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/providers.dart';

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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final storage = ref.read(secureStorageProvider);
    final prefs = ref.read(sharedPrefsProvider);

    _usernameCtrl.text = await storage.read(key: 'sems_username') ?? '';
    _passwordCtrl.text = await storage.read(key: 'sems_password') ?? '';
    _stationIdCtrl.text =
        prefs.getString('station_id') ?? '';
    _chargerSnCtrl.text =
        prefs.getString('charger_sn') ?? '';
    _productModelCtrl.text =
        prefs.getString('product_model') ?? 'GW22K-HCA';
    _pollingCtrl.text =
        (prefs.getInt('polling_interval_seconds') ?? 30).toString();
    _unplugCtrl.text =
        (prefs.getInt('default_unplug_minutes') ?? 90).toString();

    setState(() => _loading = false);
  }

  Future<void> _save() async {
    final storage = ref.read(secureStorageProvider);
    final prefs = ref.read(sharedPrefsProvider);

    await storage.write(key: 'sems_username', value: _usernameCtrl.text.trim());
    await storage.write(key: 'sems_password', value: _passwordCtrl.text);
    await prefs.setString('station_id', _stationIdCtrl.text.trim());
    await prefs.setString('charger_sn', _chargerSnCtrl.text.trim());
    await prefs.setString('product_model', _productModelCtrl.text.trim());

    final interval = int.tryParse(_pollingCtrl.text) ?? 30;
    await prefs.setInt(
        'polling_interval_seconds', interval.clamp(15, 3600));

    final unplug = int.tryParse(_unplugCtrl.text) ?? 90;
    await prefs.setInt('default_unplug_minutes', unplug);

    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Settings saved')));
    }
  }

  Future<void> _testConnection() async {
    setState(() => _testResult = null);
    await _save();
    try {
      final svc = ref.read(chargepointServiceProvider);
      final snapshot = await svc.fetchSnapshot();
      setState(() => _testResult =
          'Connected! Status: ${_statusLabel(snapshot.status)}');
    } catch (e) {
      setState(() => _testResult = 'Error: $e');
    }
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
            onPressed: _testConnection,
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
