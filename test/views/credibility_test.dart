import 'package:blyft/controller/services/verification_repository.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/models/article_model.dart';
import 'package:blyft/views/common_widgets/credibility.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Article _article(Map<String, dynamic>? credibility) => Article.fromJson({
  'id': 'a1',
  'title': 'T',
  'url': 'https://x',
  'publishedAt': '2026-12-22T10:00:00Z',
  'sourceName': 'NDTV',
  'credibility': credibility,
});

Widget _app(Widget child, {Locale locale = const Locale('en')}) => MaterialApp(
  locale: locale,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(backgroundColor: Colors.black, body: Center(child: child)),
);

void main() {
  test('credibility parses, survives toJson, and is optional', () {
    final a = _article({'score': 82, 'label': 'high', 'level': 'full'});
    expect(a.credibility?.score, 82);
    expect(a.credibility?.label, 'high');
    expect(Article.fromJson(a.toJson()).credibility?.level, 'full');
    expect(_article(null).credibility, isNull);
    expect(ArticleCredibility.fromJson({'label': 'high'}), isNull);
  });

  test('Verification.fromJson reads reasons and drops fact-checks without links', () {
    final v = Verification.fromJson({
      'score': 2,
      'label': 'false',
      'level': 'factcheck',
      'reasons': [
        {'code': 'factcheck_false', 'text': 'Rated false by BOOM', 'params': {'publisher': 'BOOM'}, 'url': 'https://boom'},
        {'code': 'independent', 'text': '3 independent outlets report this', 'params': {'count': 3}},
      ],
      'factChecks': [
        {'publisher': 'BOOM', 'verdict': 'false', 'claim': 'c', 'url': 'https://boom'},
        {'publisher': 'X', 'verdict': 'false', 'claim': 'c'},
      ],
    })!;
    expect(v.reasons.first.params['publisher'], 'BOOM');
    expect(v.reasons[1].params['count'], '3');
    expect(v.factChecks.length, 1);
    expect(Verification.fromJson(null), isNull);
  });

  testWidgets('reason codes are localized (en, hi); unknown codes use server text', (tester) async {
    late AppLocalizations en;
    late AppLocalizations hi;
    await tester.pumpWidget(_app(Builder(builder: (c) { en = AppLocalizations.of(c)!; return const SizedBox(); })));
    await tester.pumpWidget(_app(Builder(builder: (c) { hi = AppLocalizations.of(c)!; return const SizedBox(); }), locale: const Locale('hi')));
    const r = VerificationReason(code: 'independent', text: 'x', params: {'count': '4'});
    expect(reasonText(en, r), '4 independent outlets report this');
    expect(reasonText(hi, r), '4 स्वतंत्र आउटलेट इसकी रिपोर्ट करते हैं');
    const disputed = VerificationReason(code: 'disputed', text: 'Outlets differ: toll 6 vs 8', params: {'note': 'toll 6 vs 8'});
    expect(reasonText(en, disputed), 'Outlets differ: toll 6 vs 8');
    expect(reasonText(hi, disputed), 'आउटलेट अलग-अलग जानकारी दे रहे हैं');
    expect(reasonText(en, const VerificationReason(code: 'future_code', text: 'Server text')), 'Server text');
  });

  testWidgets('pill shows the score, "Opinion", or "Rated false"; nothing without a score', (tester) async {
    await tester.pumpWidget(_app(CredibilityPill(article: _article({'score': 82, 'label': 'high', 'level': 'full'}))));
    expect(find.text('82% credible'), findsOneWidget);
    await tester.pumpWidget(_app(CredibilityPill(article: _article({'score': 60, 'label': 'opinion', 'level': 'full'}))));
    expect(find.text('Opinion'), findsOneWidget);
    await tester.pumpWidget(_app(CredibilityPill(article: _article({'score': 2, 'label': 'false', 'level': 'factcheck'}))));
    expect(find.text('Rated false'), findsOneWidget);
    await tester.pumpWidget(_app(CredibilityPill(article: _article(null))));
    expect(find.byType(GestureDetector), findsNothing);
    await tester.pumpWidget(_app(CredibilityPill(article: _article({'score': 82, 'label': 'high', 'level': 'full'})), locale: const Locale('hi')));
    expect(find.text('82% विश्वसनीय'), findsOneWidget);
  });
}
