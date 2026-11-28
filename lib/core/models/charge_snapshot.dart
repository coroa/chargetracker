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
    final log = json['chargeLog'];
    if (log is! Map<String, dynamic> || log['status'] is! num) {
      throw FormatException('SEMS reply lacks charger status: $json');
    }
    return ChargeSnapshot(
      status: (log['status'] as num).toInt(),
      energyKwh: (log['currentChargeQuantity'] as num?)?.toDouble() ?? 0.0,
      durationMinutes: (log['chargeTimeLength'] as num?)?.toInt() ?? 0,
      powerKw: (log['pevChar'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() => {
        'chargeLog': {
          'status': status,
          'currentChargeQuantity': energyKwh,
          'chargeTimeLength': durationMinutes,
          'pevChar': powerKw,
        },
      };
}

class StationFlow {
  const StationFlow({
    required this.soc,
    required this.pvKw,
    required this.loadKw,
    required this.evKw,
  });

  final double soc;
  final double pvKw; // pSystem: PV generation
  final double loadKw; // pConsum: total consumption
  final double evKw; // pEvChar: EV charger power

  factory StationFlow.fromJson(Map<String, dynamic> json) {
    final soc = json['soc'];
    if (soc is! num) throw FormatException('SEMS reply lacks battery SOC: $json');
    return StationFlow(
      soc: soc.toDouble(),
      pvKw: (json['pSystem'] as num?)?.toDouble() ?? 0.0,
      loadKw: (json['pConsum'] as num?)?.toDouble() ?? 0.0,
      evKw: (json['pEvChar'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toJson() =>
      {'soc': soc, 'pSystem': pvKw, 'pConsum': loadKw, 'pEvChar': evKw};
}
