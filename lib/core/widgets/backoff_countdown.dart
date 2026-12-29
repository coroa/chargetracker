import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../services/sems_client.dart';

class BackoffCountdown extends StatefulWidget {
  const BackoffCountdown({super.key, required this.exception});
  final ReloginBackoffException exception;

  @override
  State<BackoffCountdown> createState() => _BackoffCountdownState();
}

class _BackoffCountdownState extends State<BackoffCountdown> {
  late Timer _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _update();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _update());
  }

  void _update() {
    setState(() => _remaining = widget.exception.remaining);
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
      'Auth error — retrying in $m:${s.toString().padLeft(2, '0')}',
      style: const TextStyle(color: Colors.orange),
    );
  }
}
