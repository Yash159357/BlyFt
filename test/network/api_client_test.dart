import 'dart:async';
import 'dart:convert';

import 'package:blyft/controller/network/api_client.dart';
import 'package:blyft/controller/network/token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const base = 'https://api.test/api';

http.Response json(int status, Object body) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  late TokenStore tokens;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'accessToken': 'old-access',
      'refresh_token': 'legacy-refresh', // stored by older builds
    });
    tokens = TokenStore.forTesting();
  });

  test('adds bearer token and decodes JSON', () async {
    late http.BaseRequest seen;
    final client = ApiClient(
      baseUrl: base,
      tokens: tokens,
      httpClient: MockClient((req) async {
        seen = req;
        return json(200, {'ok': true});
      }),
    );
    final res = await client.get('/bookmarks', query: {'page': '2'});
    expect(res.ok, isTrue);
    expect(res.data, {'ok': true});
    expect(seen.headers['Authorization'], 'Bearer old-access');
    expect(seen.url.toString(), '$base/bookmarks?page=2');
  });

  test('auth:false sends no Authorization header', () async {
    late http.BaseRequest seen;
    final client = ApiClient(
      baseUrl: base,
      tokens: tokens,
      httpClient: MockClient((req) async {
        seen = req;
        return json(200, {});
      }),
    );
    await client.get('/feed/latest', auth: false);
    expect(seen.headers.containsKey('Authorization'), isFalse);
  });

  test('migrates legacy refresh_token key', () async {
    await tokens.load();
    expect(tokens.refreshToken, 'legacy-refresh');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('refreshToken'), 'legacy-refresh');
    expect(prefs.containsKey('refresh_token'), isFalse);
  });

  test('401 → refresh with rotation → retry with new token', () async {
    final calls = <String>[];
    final client = ApiClient(
      baseUrl: base,
      tokens: tokens,
      httpClient: MockClient((req) async {
        calls.add(
          '${req.method} ${req.url.path} ${req.headers['Authorization'] ?? '-'}',
        );
        if (req.url.path.endsWith('/auth/refresh')) {
          expect(jsonDecode(req.body), {'refreshToken': 'legacy-refresh'});
          return json(200, {
            'data': {
              'accessToken': 'new-access',
              'refreshToken': 'new-refresh',
            },
          });
        }
        return req.headers['Authorization'] == 'Bearer new-access'
            ? json(200, {'user': 'me'})
            : json(401, {'message': 'expired'});
      }),
    );
    final res = await client.get('/auth/me');
    expect(res.statusCode, 200);
    expect(calls, [
      'GET /api/auth/me Bearer old-access',
      'POST /api/auth/refresh -',
      'GET /api/auth/me Bearer new-access',
    ]);
    expect(tokens.accessToken, 'new-access');
    expect(tokens.refreshToken, 'new-refresh');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('accessToken'), 'new-access');
  });

  test('concurrent 401s share a single refresh', () async {
    var refreshes = 0;
    final gate = Completer<void>();
    final client = ApiClient(
      baseUrl: base,
      tokens: tokens,
      httpClient: MockClient((req) async {
        if (req.url.path.endsWith('/auth/refresh')) {
          refreshes++;
          await gate.future;
          return json(200, {
            'data': {'accessToken': 'new-access', 'refreshToken': 'r2'},
          });
        }
        return req.headers['Authorization'] == 'Bearer new-access'
            ? json(200, {})
            : json(401, {});
      }),
    );
    final futures = [client.get('/a'), client.get('/b'), client.get('/c')];
    await Future<void>.delayed(const Duration(milliseconds: 10));
    gate.complete();
    final results = await Future.wait(futures);
    expect(results.map((r) => r.statusCode), [200, 200, 200]);
    expect(refreshes, 1);
  });

  test('rejected refresh clears the session and notifies', () async {
    final client = ApiClient(
      baseUrl: base,
      tokens: tokens,
      httpClient: MockClient(
        (req) async =>
            req.url.path.endsWith('/auth/refresh')
                ? json(401, {'message': 'Invalid or expired refresh token'})
                : json(401, {}),
      ),
    );
    var expired = 0;
    final sub = client.onSessionExpired.listen((_) => expired++);
    final res = await client.get('/auth/me');
    await Future<void>.delayed(Duration.zero);
    expect(res.statusCode, 401);
    expect(expired, 1);
    expect(tokens.hasSession, isFalse);
    expect(tokens.refreshToken, isNull);
    await sub.cancel();
  });

  test('network failure throws ApiNetworkException and keeps tokens', () async {
    final client = ApiClient(
      baseUrl: base,
      tokens: tokens,
      httpClient: MockClient(
        (req) async => throw http.ClientException('offline'),
      ),
    );
    await expectLater(client.get('/x'), throwsA(isA<ApiNetworkException>()));
    expect(tokens.accessToken, 'old-access');
  });
}
