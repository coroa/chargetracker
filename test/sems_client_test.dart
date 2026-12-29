import 'package:chargetracker/core/config.dart';
import 'package:chargetracker/core/services/sems_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'fake_sems.dart';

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

  test('missing credentials cause no login request', () async {
    final server = FakeSems('a');
    final (client, _) = await makeClient(server, storage: {kSecureSemsPassword: ''});

    await expectLater(client.getStationFlow(), throwsA(isA<MissingCredentialsException>()));
    expect(server.logins, 0);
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
    ('getPowerCurve', null, (c) => c.getPowerCurve(DateTime(2026))),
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
