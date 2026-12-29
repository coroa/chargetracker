import 'dart:io';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/sheets/v4.dart';
import 'package:http/http.dart' as http;

const _scopes = [SheetsApi.driveFileScope];

final Future<void> _initialized = GoogleSignIn.instance.initialize();

class GoogleNotConnectedException implements Exception {
  @override
  String toString() => 'Google account is not connected';
}

Future<void> connectGoogle() async {
  await _initialized;
  await GoogleSignIn.instance.authorizationClient.authorizeScopes(_scopes);
}

Future<T> withSheets<T>(Future<T> Function(SheetsApi sheets) action) async {
  await _initialized;
  final authorizer = GoogleSignIn.instance.authorizationClient;
  final authorization = await authorizer.authorizationForScopes(_scopes);
  if (authorization == null) throw GoogleNotConnectedException();
  final accessToken = authorization.accessToken;
  final client = _BearerClient(accessToken);
  try {
    return await action(SheetsApi(client));
  } on DetailedApiRequestError catch (e) {
    if (e.status == HttpStatus.unauthorized) {
      await authorizer.clearAuthorizationToken(accessToken: accessToken);
    }
    rethrow;
  } finally {
    client.close();
  }
}

class _BearerClient extends http.BaseClient {
  _BearerClient(this._accessToken);

  final String _accessToken;
  final _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _inner.send(request..headers['Authorization'] = 'Bearer $_accessToken');

  @override
  void close() => _inner.close();
}
