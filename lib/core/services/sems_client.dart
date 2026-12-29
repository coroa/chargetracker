import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:synchronized/synchronized.dart';
import '../config.dart';

const kBaseUrl = 'https://eu-gateway.semsportal.com/web/sems/sems-plant/api';
const kLoginUrl =
    'https://semsplus.goodwe.com/web/sems/sems-user/api/v1/auth/cross-login';
const kStopUrl =
    'https://eu-gateway.semsportal.com/web/sems/sems-remote/api/ev-charger/stopCharge';

class SemsClient {
  static final _authLock = Lock();
  static const _reloginBackoff = Duration(minutes: 5);
  static const _maxAttempts = 3;
  static const _emptyToken = <String, dynamic>{
    'uid': '',
    'timestamp': 0,
    'token': '',
    'client': 'semsPlusWeb',
    'version': '',
    'language': 'en',
  };

  SemsClient({
    required FlutterSecureStorage secureStorage,
    required SharedPreferences prefs,
    Dio? dio,
  })  : _storage = secureStorage,
        _prefs = prefs,
        _dio = dio ?? Dio();

  final FlutterSecureStorage _storage;
  final SharedPreferences _prefs;
  final Dio _dio;
  String? _token;

  static bool _acceptStatus(int? status) =>
      status != null && (status < 300 || status == 401);

  Future<void> clearToken() => _authLock.synchronized(() async {
        _token = null;
        await _storage.delete(key: kSecureSemsToken);
      });

  Future<void> _reauth(String? failed) => _authLock.synchronized(() async {
        final stored = await _storage.read(key: kSecureSemsToken);
        if (stored != null && stored != failed) {
          debugPrint('[SemsClient] _reauth: adopting stored token');
          _token = stored;
          return;
        }
        if (stored != null) await _throwIfBackoff();
        _token = await _login();
      });

  Future<void> _throwIfBackoff() async {
    final lastLoginMs = await _storage.read(key: kSecureSemsLastLoginMs);
    if (lastLoginMs == null) return;
    final elapsed = DateTime.now()
        .difference(DateTime.fromMillisecondsSinceEpoch(int.parse(lastLoginMs)));
    if (elapsed < _reloginBackoff) {
      debugPrint('[SemsClient] _reauth: fresh token rejected ${elapsed.inSeconds}s after login, backing off');
      throw ReloginBackoffException(_reloginBackoff - elapsed);
    }
  }

  Future<String> _login() async {
    final username = await _storage.read(key: kSecureSemsUsername) ?? '';
    final password = await _storage.read(key: kSecureSemsPassword) ?? '';
    if (username.isEmpty || password.isEmpty) throw MissingCredentialsException();
    debugPrint('[SemsClient] _login: starting login request');
    final md5Hex = md5.convert(utf8.encode(password)).toString();
    final pwdHash = base64Encode(utf8.encode(md5Hex));

    final resp = await _dio.post(
      kLoginUrl,
      data: {
        'account': username,
        'pwd': pwdHash,
        'agreement': 1,
        'isLocal': false,
        'isChinese': false,
      },
      options: Options(headers: _authHeaders(_emptyToken)),
    );

    final data = resp.data['data'];
    if (data == null) throw Exception('Login failed: ${resp.data}');

    final token = jsonEncode(data);
    await _storage.write(
        key: kSecureSemsLastLoginMs,
        value: DateTime.now().millisecondsSinceEpoch.toString());
    await _storage.write(key: kSecureSemsToken, value: token);
    debugPrint('[SemsClient] _login: success, uid=${data['uid']}');
    return token;
  }

  Map<String, String> _authHeaders(Map<String, dynamic> tokenObj) {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final uid = tokenObj['uid']?.toString() ?? '';
    final token = tokenObj['token']?.toString() ?? '';
    final sha256Hex = sha256.convert(utf8.encode('$ts@$uid@$token')).toString();
    final signature = base64Encode(utf8.encode('$sha256Hex@$ts'));

    return {
      'token': jsonEncode(tokenObj),
      'X-Signature': signature,
      'Currentlang': 'en',
      'Neutral': '0',
    };
  }

  bool _isAuthError(Response resp) {
    final body = resp.data;
    return resp.statusCode == 401 ||
        (body is Map && body['code']?.toString() == 'C0602');
  }

  Future<Response> _send(
      Future<Response> Function(Options options) request) async {
    if (_token == null) await _reauth(null);
    for (var attempt = 1;; attempt++) {
      final token = _token!;
      final headers = _authHeaders(jsonDecode(token) as Map<String, dynamic>);
      final resp =
          await request(Options(headers: headers, validateStatus: _acceptStatus));
      if (!_isAuthError(resp)) return resp;
      if (attempt == _maxAttempts) {
        throw Exception('SEMS auth failed: ${resp.data}');
      }
      debugPrint('[SemsClient] ${resp.requestOptions.path}: auth error, reauthenticating');
      await _reauth(token);
    }
  }

  Future<Response> _get(String url, {Map<String, dynamic>? queryParameters}) =>
      _send((options) =>
          _dio.get(url, queryParameters: queryParameters, options: options));

  Future<Response> _post(String url, {required Map<String, dynamic> data}) =>
      _send((options) => _dio.post(url, data: data, options: options));

  String get _stationId => _prefs.getString(kPrefStationId)!;
  String get _chargerSn => _prefs.getString(kPrefChargerSn)!;

  Future<Map<String, dynamic>> getLastCharge() async {
    final resp = await _get(
      '$kBaseUrl/v1/chargePile/getLastCharge',
      queryParameters: {'chargeSn': _chargerSn, 'pwId': _stationId},
    );
    return (resp.data['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> getStationFlow() async {
    final resp = await _get(
      '$kBaseUrl/stations/flow',
      queryParameters: {'stationId': _stationId},
    );
    return (resp.data['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> queryChargeLogList() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final resp = await _post(
      '$kBaseUrl/v1/chargePile/queryChargeLogList',
      data: {
        'sn': _chargerSn,
        'startTime':
            '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')} 00:00:00',
        'endTime':
            '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}',
        'pageNum': 1,
        'pageSize': 5,
      },
    );
    return (resp.data['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<Map<String, dynamic>> getPowerCurve(DateTime date) async {
    final dateStr =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final resp = await _post(
      '$kBaseUrl/v1/hems/power/statisticsAndPreV2',
      data: {
        'stationId': _stationId,
        'items': ['soc'],
        'timeScale': 1,
        'timeZone': -1,
        'startTime': '$dateStr 00:00:00',
        'endTime': '$dateStr 23:59:59',
      },
    );
    return (resp.data['data'] as Map<String, dynamic>?) ?? {};
  }

  Future<void> stopCharge() async {
    final productModel = _prefs.getString(kPrefProductModel)!;
    await _post(kStopUrl, data: {
      'sn': _chargerSn,
      'plantId': _stationId,
      'productModel': productModel,
    });
  }
}

class MissingCredentialsException implements Exception {
  @override
  String toString() => 'Enter your SEMS login in the settings';
}

class ReloginBackoffException implements Exception {
  ReloginBackoffException(Duration remaining)
      : retryAt = DateTime.now().add(remaining);

  final DateTime retryAt;

  Duration get remaining {
    final r = retryAt.difference(DateTime.now());
    return r.isNegative ? Duration.zero : r;
  }

  @override
  String toString() {
    final m = remaining.inMinutes;
    final s = remaining.inSeconds % 60;
    return 'Too many auth failures — retrying in $m:${s.toString().padLeft(2, '0')}';
  }
}
