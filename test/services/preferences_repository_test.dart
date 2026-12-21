import 'dart:convert';

import 'package:blyft/controller/network/api_client.dart';
import 'package:blyft/controller/network/token_store.dart';
import 'package:blyft/controller/services/preferences_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> requests;
  late Map<String, dynamic> serverPrefs;

  http.Response json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  PreferencesRepository make({Map<String, Object> stored = const {}}) {
    SharedPreferences.setMockInitialValues({'accessToken': 'a', 'refreshToken': 'r', ...stored});
    final tokens = TokenStore.forTesting();
    final client = ApiClient(
      baseUrl: 'https://api.test/api',
      tokens: tokens,
      httpClient: MockClient((req) async {
        requests.add(req);
        switch ('${req.method} ${req.url.path}') {
          case 'GET /api/preferences/options':
            return json({
              'success': true,
              'data': {
                'langs': [
                  {'code': 'en', 'name': 'English', 'nativeName': 'English'},
                  {'code': 'hi', 'name': 'Hindi', 'nativeName': 'हिन्दी'},
                ],
                'states': [{'code': 'IN-MH', 'name': 'Maharashtra'}],
                'topics': ['sports', 'technology'],
                'sources': ['The Hindu'],
              },
            });
          case 'GET /api/preferences':
            return json({'success': true, 'data': serverPrefs});
          case 'PUT /api/preferences':
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            serverPrefs = {...serverPrefs, ...body, 'onboarded': true};
            return json({'success': true, 'data': serverPrefs});
        }
        return json({'success': false}, 404);
      }),
    );
    return PreferencesRepository(client: client, tokens: tokens);
  }

  setUp(() {
    requests = [];
    serverPrefs = {'langs': [], 'state': null, 'topics': [], 'onboarded': false};
  });

  test('parses options', () async {
    final o = await make().options();
    expect(o.langs.map((l) => l.code), ['en', 'hi']);
    expect(o.langs[1].nativeName, 'हिन्दी');
    expect(o.states.single.code, 'IN-MH');
    expect(o.topics, ['sports', 'technology']);
  });

  test('new user is onboarded once; saving sends langs/state/topics', () async {
    final repo = make();
    expect(await repo.shouldOnboard(), isTrue);

    final saved = await repo.save(
      const FeedPreferences(langs: ['hi'], state: 'IN-MH', topics: ['sports']),
    );
    final put = requests.lastWhere((r) => r.method == 'PUT');
    expect(jsonDecode(put.body), {'langs': ['hi'], 'state': 'IN-MH', 'topics': ['sports']});
    expect(put.headers['Authorization'], 'Bearer a');
    expect(saved.onboarded, isTrue);
    expect(await repo.shouldOnboard(), isFalse);
  });

  test('skipping (markPrompted) stops asking', () async {
    final repo = make();
    await repo.markPrompted();
    expect(await repo.shouldOnboard(), isFalse);
  });

  test('already onboarded on the server: not asked', () async {
    serverPrefs['onboarded'] = true;
    expect(await make().shouldOnboard(), isFalse);
  });

  test('signed out or server error: not asked', () async {
    SharedPreferences.setMockInitialValues({});
    final tokens = TokenStore.forTesting();
    final repo = PreferencesRepository(
      client: ApiClient(
        baseUrl: 'https://api.test/api',
        tokens: tokens,
        httpClient: MockClient((_) async => http.Response('', 500)),
      ),
      tokens: tokens,
    );
    expect(await repo.shouldOnboard(), isFalse);
  });
}
