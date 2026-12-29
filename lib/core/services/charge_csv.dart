import '../database/database.dart';

const _header = [
  'id',
  'start_time',
  'end_time',
  'energy_kwh',
  'peak_power_kw',
  'duration_minutes',
  'home_battery_start_soc',
  'home_battery_end_soc',
  'battery_rating',
  'rating_attempts',
  'synced_to_sheets',
  'session_id',
];

String chargesToCsv(List<Charge> charges) => [
      _header,
      for (final c in charges)
        [
          c.id,
          _timestamp(c.startTime),
          _timestamp(c.endTime),
          c.energyKwh,
          c.peakPowerKw,
          c.durationMinutes,
          c.homeBatStartSoc,
          c.homeBatEndSoc,
          c.batteryRating,
          c.ratingAttempts,
          c.syncedToSheets,
          _quoted(c.sessionId),
        ],
    ].map((row) => '${row.join(',')}\r\n').join();

String _timestamp(DateTime time) => time.toIso8601String().substring(0, 19).replaceFirst('T', ' ');

String _quoted(String text) => '"${text.replaceAll('"', '""')}"';
