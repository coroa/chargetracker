class ChargeSnapshot {
  const ChargeSnapshot({
    required this.status,
    required this.energyKwh,
    required this.durationMinutes,
    required this.powerKw,
  });

  final int status; // 0=idle, 1=connected, 2=charging
  final double energyKwh;
  final int durationMinutes;
  final double powerKw;

  factory ChargeSnapshot.fromJson(Map<String, dynamic> json) {
    final log = json['chargeLog'] as Map<String, dynamic>? ?? {};
    return ChargeSnapshot(
      status: (log['status'] as num?)?.toInt() ?? 0,
      energyKwh: (log['currentChargeQuantity'] as num?)?.toDouble() ?? 0.0,
      durationMinutes: (log['chargeTimeLength'] as num?)?.toInt() ?? 0,
      powerKw: (log['pevChar'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class StationFlow {
  const StationFlow({required this.soc});

  final double soc;

  factory StationFlow.fromJson(Map<String, dynamic> json) {
    return StationFlow(
      soc: (json['soc'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
