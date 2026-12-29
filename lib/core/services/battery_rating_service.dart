import 'package:drift/drift.dart';
import '../database/charge_dao.dart';
import '../database/database.dart';
import 'chargepoint_service.dart';

class BatteryRatingService {
  BatteryRatingService(this._dao, this._chargepoint);

  final ChargeDao _dao;
  final ChargepointService _chargepoint;

  Future<void> rateUnratedCharges() async {
    for (final charge in await _dao.getUnratedCharges()) {
      final curve = await _chargepoint.fetchSocCurve(charge.endTime);
      final rating = _evaluate(curve, charge.endTime);
      await _dao.updateCharge(rating == null
          ? ChargesCompanion(
              id: Value(charge.id), ratingAttempts: Value(charge.ratingAttempts + 1))
          : ChargesCompanion(
              id: Value(charge.id),
              batteryRating: Value(rating),
              syncedToSheets: const Value(false)));
    }
  }

  String? _evaluate(List<SocPoint> curve, DateTime endTime) {
    for (final (:time, :soc) in curve) {
      if (!time.isAfter(endTime)) continue;
      if (soc >= 99) return 'friendly';
      if (soc <= 11) return 'unfriendly';
    }
    return null;
  }
}
