import 'package:material_ui/material_ui.dart';
import '../../core/database/database.dart';
import '../../core/models/charge_log_entry.dart';

class ChargeListTile extends StatelessWidget {
  const ChargeListTile({super.key, required this.charge});

  final Charge charge;

  @override
  Widget build(BuildContext context) {
    final rating = BatteryRating.fromString(charge.batteryRating);
    final hours = charge.durationMinutes ~/ 60;
    final mins = charge.durationMinutes % 60;
    final durationStr = hours > 0 ? '${hours}h ${mins}min' : '${mins}min';

    return ListTile(
      leading: _ratingIcon(rating),
      title: Text(
        '${_formatDate(charge.startTime)}  ·  ${charge.energyKwh.toStringAsFixed(1)} kWh',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '$durationStr  ·  ${charge.peakPowerKw.toStringAsFixed(1)} kW peak  ·  '
        '${charge.homeBatStartSoc.toInt()}%→${charge.homeBatEndSoc.toInt()}% 🏠🔋',
      ),
      trailing: _ratingBadge(rating),
    );
  }

  Widget _ratingIcon(BatteryRating rating) {
    return switch (rating) {
      BatteryRating.friendly => const Icon(Icons.eco, color: Colors.green),
      BatteryRating.unfriendly => const Icon(Icons.warning, color: Colors.orange),
      BatteryRating.unknown => const Icon(Icons.hourglass_empty, color: Colors.grey),
    };
  }

  Widget _ratingBadge(BatteryRating rating) {
    if (rating == BatteryRating.unknown) return const SizedBox.shrink();
    return Chip(
      label: Text(
        rating == BatteryRating.friendly ? 'Friendly' : 'Unfriendly',
        style: const TextStyle(fontSize: 11),
      ),
      backgroundColor:
          rating == BatteryRating.friendly ? Colors.green[100] : Colors.orange[100],
      padding: EdgeInsets.zero,
    );
  }

  String _formatDate(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}
