import 'dart:convert';

import 'package:blyft/controller/network/api_client.dart';
import 'package:blyft/controller/network/token_store.dart';
import 'package:blyft/controller/services/report_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'accessToken': 'a'}));

  ReportRepository repo(int status, [void Function(http.Request)? seen]) =>
      ReportRepository(
        client: ApiClient(
          baseUrl: 'https://api.test/api',
          tokens: TokenStore.forTesting(),
          httpClient: MockClient((req) async {
            seen?.call(req);
            return http.Response(jsonEncode({'success': status < 300}), status,
                headers: {'content-type': 'application/json'});
          }),
        ),
      );

  test('posts the article and reason', () async {
    late http.Request req;
    final r = await repo(201, (x) => req = x).report('a1', ReportReason.misleading);
    expect(r, ReportResult.sent);
    expect(req.url.path, '/api/verify/reports');
    expect(jsonDecode(req.body), {'articleId': 'a1', 'reason': 'misleading'});
    expect(req.headers['Authorization'], 'Bearer a');
  });

  test('maps duplicate, rate limit and errors', () async {
    expect(await repo(409).report('a1', ReportReason.fake), ReportResult.alreadyReported);
    expect(await repo(429).report('a1', ReportReason.fake), ReportResult.tooMany);
    expect(await repo(500).report('a1', ReportReason.fake), ReportResult.failed);
  });
}
