import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/views/auth/forgot_password.dart';
import 'package:blyft/views/auth/login.dart';
import 'package:blyft/views/auth/signup.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final calls = <String>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'SystemSound.play') calls.add('sound');
          if (call.method == 'HapticFeedback.vibrate') calls.add('haptic');
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(430, 932));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  // The test font is wider than the real one, so some headers overflow.
  void ignoreOverflow() {
    final onError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (!details.exceptionAsString().contains('overflowed')) {
        onError?.call(details);
      }
    };
    addTearDown(() => FlutterError.onError = onError);
  }

  void expectSilentButtons(WidgetTester tester) {
    final buttons = tester.widgetList<ElevatedButton>(
      find.byType(ElevatedButton),
    );
    expect(buttons, isNotEmpty);
    for (final b in buttons) {
      expect(
        b.style?.enableFeedback,
        isFalse,
        reason: 'buttons must not play the system click sound',
      );
    }
  }

  testWidgets('login links vibrate lightly and never click', (tester) async {
    ignoreOverflow();
    var signup = 0, forgot = 0;
    await pump(
      tester,
      LoginScreen(
        goToSignupPage: () => signup++,
        goToForgotPasswordPage: () => forgot++,
      ),
    );
    expectSilentButtons(tester);

    await tester.tap(find.text('Forgot Password?'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(forgot, 1);
    expect(calls, ['haptic']);

    calls.clear();
    await tester.tap(find.textContaining("Don't have an account?"));
    await tester.pump(const Duration(milliseconds: 50));
    expect(signup, 1);
    expect(calls, ['haptic']);
  });

  testWidgets('sign-up link behaves like the login links', (tester) async {
    ignoreOverflow();
    var login = 0;
    await pump(tester, SignupScreen(goToLoginPage: () => login++));
    expectSilentButtons(tester);

    await tester.ensureVisible(find.textContaining('Login'));
    await tester.tap(find.textContaining('Login'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(login, 1);
    expect(calls, ['haptic']);
  });

  testWidgets('forgot-password link behaves like the login links', (
    tester,
  ) async {
    ignoreOverflow();
    var login = 0;
    await pump(tester, ForgotPasswordScreen(goToLoginPage: () => login++));
    expectSilentButtons(tester);

    await tester.ensureVisible(find.text('Back to Login'));
    await tester.tap(find.text('Back to Login'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(login, 1);
    expect(calls, ['haptic']);
  });
}
