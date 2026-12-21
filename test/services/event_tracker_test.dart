import 'dart:convert';

import 'package:blyft/controller/network/api_client.dart';
import 'package:blyft/controller/network/token_store.dart';
import 'package:blyft/controller/services/event_tracker.dart';
import 'package:blyft/models/article_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Article article({String? id, String url = 'https://x/1'}) => Article(
  id: id,
  title: 'T',
  description: 'D',
  url: url,
  urlToImage: '',
  publishedAt: DateTime(2026, 12, 22),
  sourceName: 'S',
  author: 'A',
  content: 'C',
  timeAgo: '1h',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Map<String, dynamic>> sent;
  late int status;

  EventTracker make({bool loggedIn = true}) {
    SharedPreferences.setMockInitialValues(loggedIn ? {'accessToken': 'a', 'refreshToken': 'r'} : {});
    final tokens = TokenStore.forTesting();
    final client = ApiClient(
      baseUrl: 'https://api.test/api',
      tokens: tokens,
      httpClient: MockClient((req) async {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        sent.addAll((body['events'] as List).cast<Map<String, dynamic>>());
        return http.Response(jsonEncode({'success': status == 200}), status, headers: {'content-type': 'application/json'});
      }),
    );
    return EventTracker.forTesting(client: client, tokens: tokens);
  }

  setUp(() {
    sent = [];
    status = 200;
  });

  test('views send dwell; tiny views are ignored; id preferred over url', () async {
    final t = make();
    t.trackView(article(id: 'a1'), const Duration(seconds: 20));
    t.trackView(article(), const Duration(milliseconds: 100));
    t.trackShare(article());
    await t.flush();
    expect(sent.length, 2);
    expect(sent[0]['articleId'], 'a1');
    expect(sent[0]['dwellMs'], 20000);
    expect(sent[1]['url'], 'https://x/1');
    expect(sent[1]['type'], 'share');
    expect(t.pending, isEmpty);
  });

  test('server errors keep events for retry; 400 drops them', () async {
    final t = make();
    status = 503;
    t.trackReadFull(article());
    await t.flush();
    expect(t.pending.length, 1);
    status = 400;
    await t.flush();
    expect(t.pending, isEmpty);
  });

  test('without a session events wait in the queue', () async {
    final t = make(loggedIn: false);
    t.trackShare(article());
    await t.flush();
    expect(sent, isEmpty);
    expect(t.pending.length, 1);
  });

  test('hide source and not interested flush immediately', () async {
    final t = make();
    t.hideSource(article(id: 'h'));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(sent.single['type'], 'hide_source');
  });
}
