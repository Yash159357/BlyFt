import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/views/auth/signup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> pumpSignup(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(430, 932));
    final onError = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
    };
    addTearDown(() => FlutterError.onError = onError);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SignupScreen(goToLoginPage: () {}),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> typePassword(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextFormField).last, text);
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('no strength rating until a password is typed', (tester) async {
    await pumpSignup(tester);
    expect(find.text('Password Strength:'), findsNothing);
    expect(find.text('Weak'), findsNothing);

    await typePassword(tester, 'a');
    expect(find.text('Password Strength:'), findsOneWidget);
    expect(find.text('Weak'), findsOneWidget);

    // Clearing the field hides it again.
    await typePassword(tester, '');
    expect(find.text('Password Strength:'), findsNothing);
    expect(find.text('Weak'), findsNothing);
  });

  testWidgets('shorter than the 8 character minimum is always weak', (
    tester,
  ) async {
    await pumpSignup(tester);
    await typePassword(tester, 'abcdefg'); // 7 characters
    expect(find.text('Weak'), findsOneWidget);
    expect(find.text('Medium'), findsNothing);
  });

  testWidgets('longer passwords move up to medium and strong', (tester) async {
    await pumpSignup(tester);
    await typePassword(tester, 'abcdefgh');
    expect(find.text('Medium'), findsOneWidget);
    await typePassword(tester, 'Abcdef1!');
    expect(find.text('Strong'), findsOneWidget);
  });
}
