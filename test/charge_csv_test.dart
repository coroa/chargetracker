import 'package:chargetracker/core/database/database.dart';
import 'package:chargetracker/core/services/charge_csv.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('charges are exported as one row each with quoted session ids', () {
    final charge = Charge(
      id: 7,
      startTime: DateTime(2026, 12, 1, 9, 5),
      endTime: DateTime(2026, 12, 1, 10, 35, 20),
      energyKwh: 16.25,
      peakPowerKw: 11,
      durationMinutes: 90,
      sessionId: 'a,"b"',
      homeBatStartSoc: 80,
      homeBatEndSoc: 20.5,
      batteryRating: 'unknown',
      ratingAttempts: 0,
      syncedToSheets: false,
    );

    final rows = chargesToCsv([charge]).split('\r\n');

    expect(rows, [
      'id,start_time,end_time,energy_kwh,peak_power_kw,duration_minutes,home_battery_start_soc,'
          'home_battery_end_soc,battery_rating,rating_attempts,synced_to_sheets,session_id',
      '7,2026-12-01 09:05:00,2026-12-01 10:35:20,16.25,11.0,90,80.0,20.5,unknown,0,false,"a,""b"""',
      '',
    ]);
  });
}
