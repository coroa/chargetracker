import 'package:drift/drift.dart';
import '../database/database.dart';
import '../database/charge_dao.dart';
import 'chargepoint_service.dart';

class BatteryRatingService {
  BatteryRatingService({
    required ChargeDao dao,
    required ChargepointService chargepoint,
  })  : _dao = dao,
        _chargepoint = chargepoint;

  final ChargeDao _dao;
  final ChargepointService _chargepoint;

  Future<void> rateUnratedCharges() async {
    final unrated = await _dao.getUnratedCharges();
    for (final charge in unrated) {
      await _rateCharge(charge);
    }
  }

  Future<void> _rateCharge(Charge charge) async {
    try {
      final curve = await _chargepoint.fetchPowerCurve(charge.endTime);
      final rating = _evaluate(curve, charge.endTime);

      if (rating != null) {
        await _dao.updateCharge(ChargesCompanion(
          id: Value(charge.id),
          batteryRating: Value(rating),
        ));
      } else {
        await _dao.updateCharge(ChargesCompanion(
          id: Value(charge.id),
          ratingAttempts: Value(charge.ratingAttempts + 1),
        ));
      }
    } catch (_) {
      // Leave as unknown, try again next run
    }
  }

  String? _evaluate(List<dynamic> curve, DateTime endTime) {
    // Curve is list of {time, soc} points at 5-min resolution
    // Slice to entries after endTime
    final relevant = curve.where((point) {
      final t = _parseTime(point);
      return t != null && t.isAfter(endTime);
    }).toList();

    for (final point in relevant) {
      final soc = (point['soc'] as num?)?.toDouble();
      if (soc == null) continue;
      if (soc >= 99) return 'friendly';
      if (soc <= 11) return 'unfriendly';
    }
    return null; // neither threshold reached
  }

  DateTime? _parseTime(dynamic point) {
    try {
      final ts = point['time'] ?? point['timestamp'] ?? point['t'];
      if (ts == null) return null;
      if (ts is int) return DateTime.fromMillisecondsSinceEpoch(ts);
      return DateTime.parse(ts.toString());
    } catch (_) {
      return null;
    }
  }
}
