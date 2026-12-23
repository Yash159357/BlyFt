import 'package:blyft/controller/services/review_repository.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/views/inner_screens/review_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRepo extends ReviewRepository {
  final verdicts = <Map<String, Object?>>[];

  @override
  Future<List<ReviewItem>> queue() async => [
    ReviewItem.fromJson({
      'id': 's1',
      'title': 'Viral video shows bridge collapse in Patna',
      'sourceCount': 1,
      'reports': 3,
      'why': ['reported', 'unconfirmed'],
      'score': 52,
      'label': 'medium',
    }),
  ];

  @override
  Future<ReviewStory> story(String id) async => ReviewStory.fromJson({
    'id': id,
    'title': 'Viral video shows bridge collapse in Patna',
    'verification': {'score': 52, 'label': 'medium'},
    'stakes': 'high',
    'claims': [
      {'text': 'A bridge collapsed in Patna on Monday', 'supports': ['a'], 'contradicts': []},
    ],
    'factChecks': [],
    'articles': [
      {'title': 'Bridge collapses in Patna', 'source': 'Oneindia', 'url': 'https://x'},
    ],
    'reports': {
      'count': 3,
      'brigading': false,
      'items': [
        {'reason': 'old', 'note': 'This video is from 2019', 'newAccount': false},
      ],
    },
  });

  @override
  Future<int?> setVerdict(String id, {String? verdict, String? note, String? url, bool clear = false}) async {
    verdicts.add({'id': id, 'verdict': verdict, 'note': note});
    return 2;
  }
}

Widget _app(Widget home) => MaterialApp(
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

/// The particle backdrop never stops animating, so pump fixed frames.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  test('parses queue items and story evidence', () async {
    final repo = _FakeRepo();
    final item = (await repo.queue()).single;
    expect(item.why, ['reported', 'unconfirmed']);
    expect(item.score, 52);
    final s = await repo.story('s1');
    expect(s.claims.single.supports, 1);
    expect(s.reports.single.reason, 'old');
    expect(s.reportCount, 3);
    expect(s.stakes, 'high');
  });

  testWidgets('queue lists stories with why they need review; tap opens evidence', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final repo = _FakeRepo();
    await tester.pumpWidget(_app(ReviewQueueScreen(repository: repo)));
    await _settle(tester);
    expect(find.text('Viral video shows bridge collapse in Patna'), findsOneWidget);
    expect(find.text('Reported · 3'), findsOneWidget);
    expect(find.text('Single source'), findsOneWidget);
    expect(find.text('52%'), findsOneWidget);

    await tester.tap(find.text('Viral video shows bridge collapse in Patna'));
    await _settle(tester);
    expect(find.text('A bridge collapsed in Patna on Monday'), findsOneWidget);
    expect(find.text('This video is from 2019'), findsOneWidget);
    expect(find.text('Serious claim'), findsOneWidget);
  });

  testWidgets('a "False" verdict needs a note, then saves', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final repo = _FakeRepo();
    await tester.pumpWidget(_app(ReviewStoryScreen(id: 's1', repository: repo)));
    await _settle(tester);

    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Save verdict'), 300, scrollable: list);
    await tester.tap(find.text('False'));
    await tester.pump();
    await tester.tap(find.text('Save verdict'));
    await tester.pump();
    expect(repo.verdicts, isEmpty);
    expect(find.text('Add a note for this verdict.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Old video from 2019');
    await tester.tap(find.text('Save verdict'));
    await _settle(tester);
    expect(repo.verdicts.single, {'id': 's1', 'verdict': 'false', 'note': 'Old video from 2019'});
  });
}
