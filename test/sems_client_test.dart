import 'dart:convert';
import 'dart:typed_data';

import 'package:chargetracker/core/config.dart';
import 'package:chargetracker/core/services/sems_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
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
    return _json({'code': '0', 'data': flowData});
  }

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

void main() {
  for (final rejectWith401 in [false, true]) {
    test('concurrent auth errors (401: $rejectWith401) cause exactly one login', () async {
      final server = FakeSems('other', rejectWith401: rejectWith401);
      final (client, secure) =
          await makeClient(server, storage: {kSecureSemsToken: tokenJson('stale')});

      final flows = await Future.wait(List.generate(4, (_) => client.getStationFlow()));

      expect(flows, everyElement({'soc': 50}));
      expect(server.logins, 1);
      expect(await secure.read(key: kSecureSemsToken), tokenJson('login1'));
    });
  }

  test('fresher token in storage is adopted without login', () async {
    final server = FakeSems('a');
    final (client, secure) =
        await makeClient(server, storage: {kSecureSemsToken: tokenJson('a')});
    await client.getStationFlow();

    server.validToken = 'b';
    await secure.write(key: kSecureSemsToken, value: tokenJson('b'));

    expect(await client.getStationFlow(), {'soc': 50});
    expect(server.logins, 0);
  });

  test('stale token from an old login is replaced by a new login', () async {
    final server = FakeSems('other');
    final oldLogin = DateTime.now().subtract(const Duration(hours: 1));
    final (client, _) = await makeClient(server, storage: {
      kSecureSemsToken: tokenJson('stale'),
      kSecureSemsLastLoginMs: oldLogin.millisecondsSinceEpoch.toString(),
    });

    expect(await client.getStationFlow(), {'soc': 50});
    expect(server.logins, 1);
  });

  test('freshly logged-in token failing again triggers backoff', () async {
    final server = FakeSems('other');
    final (client, _) = await makeClient(server);
    await client.getStationFlow();

    server.validToken = 'kicked';

    await expectLater(client.getStationFlow(), throwsA(isA<ReloginBackoffException>()));
    expect(server.logins, 1);
  });

  test('cleared token forces a new login', () async {
    final server = FakeSems('a');
    final (client, _) =
        await makeClient(server, storage: {kSecureSemsToken: tokenJson('a')});
    await client.getStationFlow();

    await client.clearToken();
    await client.getStationFlow();

    expect(server.logins, 1);
  });

  final calls = <(String, Object?, Future<Object?> Function(SemsClient))>[
    ('getLastCharge', null, (c) => c.getLastCharge()),
    ('stopCharge', null, (c) => c.stopCharge()),
    ('getPowerCurve', <Object>[], (c) => c.getPowerCurve(DateTime(2026))),
  ];
  for (final (name, data, call) in calls) {
    test('$name with $data data is not an auth error', () async {
      final server = FakeSems('a', flowData: data);
      final (client, _) =
          await makeClient(server, storage: {kSecureSemsToken: tokenJson('a')});

      await call(client);

      expect(server.logins, 0);
    });
  }
}
