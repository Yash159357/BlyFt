import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/views/auth/auth.dart';
import 'package:blyft/views/auth/forgot_password.dart';
import 'package:blyft/views/auth/login.dart';
import 'package:blyft/views/auth/signup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> pumpAuth(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(430, 932));
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AuthScreen(),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('forgot password slides in without passing the sign-up page', (
    tester,
  ) async {
    // The test font is wider than the real one, so the header overflows
    // slightly; that is unrelated to what is checked here.
    final onError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (!details.exceptionAsString().contains('overflowed')) {
        onError?.call(details);
      }
    };
    addTearDown(() => FlutterError.onError = onError);

    await pumpAuth(tester);
    expect(find.byType(LoginScreen), findsOneWidget);

    await tester.tap(find.text('Forgot Password?'));
    // Sample the whole transition: sign-up must never be on screen.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        find.byType(SignupScreen),
        findsNothing,
        reason: 'sign-up flashed during the forgot-password transition',
      );
    }
    // The looping background animation never settles, so just wait it out.
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ForgotPasswordScreen).hitTestable(), findsOneWidget);
  });
}
