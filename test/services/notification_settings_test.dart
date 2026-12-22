import 'dart:convert';

import 'package:blyft/controller/network/api_client.dart';
import 'package:blyft/controller/network/token_store.dart';
import 'package:blyft/controller/services/notification_settings_repository.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/views/inner_screens/notification_settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<http.Request> requests;
  late Map<String, dynamic> server;
  late int putStatus;
  late int testStatus;

  http.Response json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  NotificationSettingsRepository make() {
    SharedPreferences.setMockInitialValues({
      'accessToken': 'a',
      'refreshToken': 'r',
    });
    final tokens = TokenStore.forTesting();
    final client = ApiClient(
      baseUrl: 'https://api.test/api',
      tokens: tokens,
      httpClient: MockClient((req) async {
        requests.add(req);
        switch ('${req.method} ${req.url.path}') {
          case 'GET /api/notifications/settings':
            return json({'success': true, 'data': server});
          case 'PUT /api/notifications/settings':
            if (putStatus != 200) {
              return json({'success': false, 'message': 'nope'}, putStatus);
            }
            server = {
              ...server,
              ...jsonDecode(req.body) as Map<String, dynamic>,
            };
            return json({'success': true, 'data': server});
          case 'POST /api/notifications/test':
            if (testStatus != 200) {
              return json({
                'success': false,
                'message': 'No registered device',
              }, testStatus);
            }
            return json({
              'success': true,
              'data': {'status': 'sent'},
            });
        }
        return json({'success': false}, 404);
      }),
    );
    return NotificationSettingsRepository(client: client);
  }

  setUp(() {
    requests = [];
    putStatus = 200;
    testStatus = 200;
    server = {
      'breaking': true,
      'digest': true,
      'storyUpdates': false,
      'digestHour': 8,
      'quietStart': 22,
      'quietEnd': 7,
      'maxPerDay': 4,
      'utcOffsetMin': 330,
    };
  });

  test('fromJson falls back to defaults for missing or bad values', () {
    final s = NotificationSettings.fromJson({
      'breaking': false,
      'digestHour': 99,
      'maxPerDay': 'x',
    });
    expect(s.breaking, isFalse);
    expect(s.digestHour, 8);
    expect(s.maxPerDay, 4);
    expect(
      const NotificationSettings(quietStart: 0, quietEnd: 0).quietEnabled,
      isFalse,
    );
  });

  test('save sends all fields with the device offset', () async {
    final repo = make();
    final loaded = await repo.load();
    expect(loaded.storyUpdates, isFalse);
    final saved = await repo.save(
      loaded.copyWith(digestHour: 7),
      utcOffsetMin: -300,
    );
    final body = jsonDecode(requests.last.body) as Map<String, dynamic>;
    expect(body['digestHour'], 7);
    expect(body['utcOffsetMin'], -300);
    expect(
      body.keys,
      containsAll([
        'breaking',
        'digest',
        'storyUpdates',
        'quietStart',
        'quietEnd',
        'maxPerDay',
      ]),
    );
    expect(saved.digestHour, 7);
  });

  test('sendTest surfaces the server message', () async {
    testStatus = 404;
    expect(
      () => make().sendTest(),
      throwsA(
        isA<NotificationSettingsException>().having(
          (e) => e.message,
          'message',
          'No registered device',
        ),
      ),
    );
  });

  // The screen has looping particles, so pumpAndSettle would never return.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Widget app(NotificationSettingsRepository repo) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: NotificationSettingsScreen(repository: repo),
  );

  testWidgets('toggling a switch saves; a failed save rolls back', (
    tester,
  ) async {
    final repo = make();
    await tester.pumpWidget(app(repo));
    await settle(tester);

    expect(find.text('Breaking news'), findsOneWidget);
    expect(find.text('From'), findsOneWidget); // quiet hours on

    await tester.tap(find.text('Story updates'));
    await settle(tester);
    expect(server['storyUpdates'], isTrue);

    // Turning quiet hours off sends start == end, and hides the hour rows.
    await tester.tap(find.text('Quiet hours'));
    await settle(tester);
    expect(server['quietStart'], server['quietEnd']);
    expect(find.text('From'), findsNothing);

    // ...and back on restores the previous window.
    await tester.tap(find.text('Quiet hours'));
    await settle(tester);
    expect(server['quietStart'], 22);
    expect(server['quietEnd'], 7);

    putStatus = 500;
    await tester.tap(find.text('Breaking news'));
    await settle(tester);
    final sw = tester.widget<Switch>(
      find.byKey(const ValueKey('switch:Breaking news')),
    );
    expect(sw.value, isTrue);
    expect(find.text("Couldn't save. Please try again."), findsOneWidget);
  });
}
