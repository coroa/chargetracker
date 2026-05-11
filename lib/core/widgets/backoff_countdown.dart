import 'dart:async';
import 'package:flutter/material.dart';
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
    _remaining = widget.exception.remaining;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        _remaining = _remaining.inSeconds > 0
            ? _remaining - const Duration(seconds: 1)
            : Duration.zero;
      });
    });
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
