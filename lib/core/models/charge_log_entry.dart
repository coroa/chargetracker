class ChargeLogEntry {
  const ChargeLogEntry({
    required this.serialNumber,
    required this.startTime,
    required this.endTime,
    required this.energyKwh,
    required this.durationMinutes,
  });

  final String serialNumber;
  final DateTime startTime;
  final DateTime endTime;
  final double energyKwh;
  final int durationMinutes;

  factory ChargeLogEntry.fromJson(Map<String, dynamic> json) {
    return ChargeLogEntry(
      serialNumber: json['chargeSerialNumber'] as String? ?? '',
      startTime: DateTime.parse(json['chargeStartTime'] as String),
      endTime: DateTime.parse(json['chargeEndTime'] as String),
      energyKwh: (json['currentChargeQuantity'] as num?)?.toDouble() ?? 0.0,
      durationMinutes: (json['chargeTimeLength'] as num?)?.toInt() ?? 0,
    );
  }
}

enum BatteryRating {
  friendly,
  unfriendly,
  unknown;

  static BatteryRating fromString(String s) => switch (s) {
        'friendly' => friendly,
        'unfriendly' => unfriendly,
        _ => unknown,
      };

  String toDbString() => name;
}
