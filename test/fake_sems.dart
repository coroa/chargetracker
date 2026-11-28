import 'dart:convert';
import 'dart:typed_data';

import 'package:chargetracker/core/config.dart';
import 'package:chargetracker/core/services/sems_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

String tokenJson(String token) => jsonEncode({'uid': 'u', 'token': token});

class FakeSems implements HttpClientAdapter {
  FakeSems(this.validToken, {this.flowData = const {'soc': 50}, this.rejectWith401 = false});

  String validToken;
  Object? flowData;
  final bool rejectWith401;
  int logins = 0;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    if (options.uri.path.endsWith('cross-login')) {
      logins++;
      validToken = 'login$logins';
      return _json({'code': '0', 'data': jsonDecode(tokenJson(validToken))});
    }
    final token = jsonDecode(options.headers['token'] as String)['token'];
    if (token != validToken && rejectWith401) return _json({'msg': 'unauthorized'}, 401);
    if (token != validToken) return _json({'code': 'C0602', 'data': null});
    return _json({'code': '0', 'data': dataFor(options.uri.path)});
  }

  Object? dataFor(String path) => flowData;

  ResponseBody _json(Object body, [int status = 200]) =>
      ResponseBody.fromString(jsonEncode(body), status,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});

  @override
  void close({bool force = false}) {}
}

Future<(SemsClient, FlutterSecureStorage)> makeClient(FakeSems server,
    {Map<String, String> storage = const {}}) async {
  FlutterSecureStorage.setMockInitialValues({
    kSecureSemsUsername: 'user',
    kSecureSemsPassword: 'pass',
    ...storage,
  });
  SharedPreferences.setMockInitialValues({
    kPrefStationId: 'station',
    kPrefChargerSn: 'sn',
    kPrefProductModel: 'model',
  });
  const secure = FlutterSecureStorage();
  final client = SemsClient(
    secureStorage: secure,
    prefs: await SharedPreferences.getInstance(),
    dio: Dio()..httpClientAdapter = server,
  );
  return (client, secure);
}
