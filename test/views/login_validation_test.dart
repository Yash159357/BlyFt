import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/views/auth/login.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> pumpLogin(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(430, 932));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LoginScreen(goToSignupPage: () {}, goToForgotPasswordPage: () {}),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('invalid email shows the error as soon as the user types',
      (tester) async {
    await pumpLogin(tester);
    expect(find.text('Please enter a valid email'), findsNothing);

    // Wrong from the very first character: no need to be valid first.
    await tester.enterText(find.byType(TextFormField).first, 'a');
    await tester.pump();
    expect(find.text('Please enter a valid email'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'a@b.com');
    await tester.pump();
    expect(find.text('Please enter a valid email'), findsNothing);

    await tester.enterText(find.byType(TextFormField).first, '');
    await tester.pump();
    expect(find.text('Please enter a valid email'), findsNothing);
  });

  testWidgets('short password shows the error as soon as the user types',
      (tester) async {
    await pumpLogin(tester);
    await tester.enterText(find.byType(TextFormField).last, '123');
    await tester.pump();
    expect(find.text('Password must be at least 6 characters'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).last, '123456');
    await tester.pump();
    expect(find.text('Password must be at least 6 characters'), findsNothing);
  });
}
