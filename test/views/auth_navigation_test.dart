import 'package:blyft/controller/network/token_store.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/views/auth/auth.dart';
import 'package:blyft/views/auth/forgot_password.dart';
import 'package:blyft/views/auth/login.dart';
import 'package:blyft/views/auth/signup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> pumpAuth(
    WidgetTester tester, {
    bool signedInBefore = true,
  }) async {
    SharedPreferences.setMockInitialValues({});
    TokenStore.instance.hasSignedInBefore = signedInBefore;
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

  group('which page opens first', () {
    setUp(() {
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      addTearDown(() => FlutterError.onError = onError);
    });

    testWidgets('a device that never signed in opens on Create account', (
      tester,
    ) async {
      await pumpAuth(tester, signedInBefore: false);
      expect(find.byType(SignupScreen).hitTestable(), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    });

    testWidgets('a device that signed in before opens on Login', (
      tester,
    ) async {
      await pumpAuth(tester, signedInBefore: true);
      expect(find.byType(LoginScreen).hitTestable(), findsOneWidget);
      expect(find.byType(SignupScreen), findsNothing);
    });
  });
}
