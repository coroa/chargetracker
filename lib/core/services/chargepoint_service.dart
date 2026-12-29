import '../models/charge_snapshot.dart';
import '../models/charge_log_entry.dart';
import 'sems_client.dart';

typedef SocPoint = ({DateTime time, double soc});

class ChargepointService {
  ChargepointService(this._client);

  final SemsClient _client;

  Future<ChargeSnapshot> fetchSnapshot() async {
    final data = await _client.getLastCharge();
    return ChargeSnapshot.fromJson(data);
  }

  Future<StationFlow> fetchStationFlow() async {
    final data = await _client.getStationFlow();
return StationFlow.fromJson(data);
  }

  Future<ChargeLogEntry?> fetchLatestChargeLog() async {
    final data = await _client.queryChargeLogList();
    final list = data['dataList'] as List<dynamic>?;
    if (list == null || list.isEmpty) return null;
    return ChargeLogEntry.fromJson(list[0] as Map<String, dynamic>);
  }

  Future<List<SocPoint>> fetchSocCurve(DateTime date) async {
    final data = await _client.getPowerCurve(date);
    final items = (data['dataList'] as List<dynamic>).cast<Map<String, dynamic>>();
    final soc = items.singleWhere((item) => item['item'] == 'soc');
    return [
      for (final point in (soc['powerData'] as List<dynamic>).cast<Map<String, dynamic>>())
        if (point['power'] case final num power)
          (time: DateTime.parse(point['tp'] as String), soc: power.toDouble()),
    ];
  }

  Future<void> stopCharge() => _client.stopCharge();
}
