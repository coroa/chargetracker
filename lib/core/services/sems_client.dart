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
  static final _loginLock = Lock();
  static const _reloginBackoff = Duration(minutes: 5);

  SemsClient({
    required FlutterSecureStorage secureStorage,
    required SharedPreferences prefs,
  })  : _storage = secureStorage,
        _prefs = prefs,
        _dio = Dio();

  final FlutterSecureStorage _storage;
  final SharedPreferences _prefs;
  final Dio _dio;

  // Empty token sent before login, matching the Python client behaviour
  Map<String, dynamic> _tokenObj = {
    'uid': '',
    'timestamp': 0,
    'token': '',
    'client': 'semsPlusWeb',
    'version': '',
    'language': 'en',
  };
  bool _tokenIsReal = false;

  Future<void> login() => _loginLock.synchronized(_login);

  static DateTime? _lastLoginAt;

  Future<void> _login() async {
    // If we successfully logged in recently and are being asked to login again,
    // something is kicking us out — back off to avoid a fight.
    if (_lastLoginAt != null) {
      final elapsed = DateTime.now().difference(_lastLoginAt!);
      if (elapsed < _reloginBackoff) {
        final remaining = _reloginBackoff - elapsed;
        debugPrint('[SemsClient] _login: backoff active, last login ${elapsed.inSeconds}s ago, blocking for ${remaining.inSeconds}s more');
        throw ReloginBackoffException(remaining);
      }
    }
    debugPrint('[SemsClient] _login: starting login request');
    final username = await _storage.read(key: 'sems_username') ?? '';
    final password = await _storage.read(key: 'sems_password') ?? '';

    // MD5 hex string, then base64 — matches Python: b64encode(md5(...).hexdigest().encode())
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
      options: Options(headers: _authHeaders()),
    );

    final data = resp.data['data'];
    if (data == null) {
      debugPrint('[SemsClient] _login: FAILED — ${resp.data}');
      throw Exception('Login failed: ${resp.data}');
    }

    _tokenObj = Map<String, dynamic>.from(data);
    _tokenIsReal = true;
    _lastLoginAt = DateTime.now();
    debugPrint('[SemsClient] _login: success, uid=${_tokenObj['uid']}');
    await _storage.write(key: 'sems_token', value: jsonEncode(_tokenObj));
  }

  Future<void> _ensureToken() async {
    if (_tokenIsReal) return;
    // Don't restore a stored token if we're in the backoff window — it's the
    // same token the server already rejected.
    if (_lastLoginAt != null) {
      final elapsed = DateTime.now().difference(_lastLoginAt!);
      if (elapsed < _reloginBackoff) {
        final remaining = _reloginBackoff - elapsed;
        debugPrint('[SemsClient] _ensureToken: in backoff window, blocking for ${remaining.inSeconds}s');
        throw ReloginBackoffException(remaining);
      }
    }
    final stored = await _storage.read(key: 'sems_token');
    if (stored != null) {
      _tokenObj = jsonDecode(stored) as Map<String, dynamic>;
      _tokenIsReal = true;
      debugPrint('[SemsClient] _ensureToken: loaded stored token, uid=${_tokenObj['uid']}');
    } else {
      debugPrint('[SemsClient] _ensureToken: no stored token, logging in');
      await login();
    }
  }

  Map<String, String> _authHeaders() {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final uid = _tokenObj['uid']?.toString() ?? '';
    final token = _tokenObj['token']?.toString() ?? '';
    final sigInput = '$ts@$uid@$token';
    // Matches Python: b64encode(f"{sha256hex}@{ts}".encode())
    final sha256Hex = sha256.convert(utf8.encode(sigInput)).toString();
    final signature = base64Encode(utf8.encode('$sha256Hex@$ts'));

    return {
      'token': jsonEncode(_tokenObj),
      'X-Signature': signature,
      'Currentlang': 'en',
      'Neutral': '0',
    };
  }

  bool _isAuthError(Response resp) {
    if (resp.statusCode == 401) return true;
    final body = resp.data;
    if (body is! Map) return false;
    final code = body['code']?.toString() ?? '';
    // No data field, or known auth error codes
    if (code == 'C0602') return true; // account_login_abnormal
    if (body['data'] == null || body['data'] is! Map) return true;
    return false;
  }

  Future<Response> _get(String url,
      {Map<String, dynamic>? queryParameters}) async {
    await _ensureToken();
    var resp = await _dio.get(url,
        queryParameters: queryParameters,
        options: Options(headers: _authHeaders()));
    if (_isAuthError(resp)) {
      debugPrint('[SemsClient] GET $url: auth error (code=${resp.data['code']}), re-logging in');
      _tokenIsReal = false;
      await login();
      resp = await _dio.get(url,
          queryParameters: queryParameters,
          options: Options(headers: _authHeaders()));
    }
    return resp;
  }

  Future<Response> _post(String url, {required Map<String, dynamic> data}) async {
    await _ensureToken();
    var resp = await _dio.post(url,
        data: data, options: Options(headers: _authHeaders()));
    if (_isAuthError(resp)) {
      debugPrint('[SemsClient] POST $url: auth error (code=${resp.data['code']}), re-logging in');
      _tokenIsReal = false;
      await login();
      resp = await _dio.post(url,
          data: data, options: Options(headers: _authHeaders()));
    }
    return resp;
  }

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

  Future<List<dynamic>> getPowerCurve(DateTime date) async {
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
    return (resp.data['data'] as List<dynamic>?) ?? [];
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
