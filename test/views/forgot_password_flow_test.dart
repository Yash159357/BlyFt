import 'dart:convert';

import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/views/auth/forgot_password.dart';
import 'package:blyft/views/auth/otp_input.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const goodCode = '123456';
  late List<String> calls;
  late Map<String, dynamic> lastResetBody;
  var sendDelay = Duration.zero;
  var sendStatus = 200;
  var wentToLogin = 0;

  http.Response json(int status, Map<String, dynamic> body) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  MockClient backend() => MockClient((request) async {
    final path = request.url.path.split('/').last;
    calls.add(path);
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    switch (path) {
      case 'forgot-password':
        if (sendDelay > Duration.zero) await Future.delayed(sendDelay);
        return sendStatus == 200
            ? json(200, {'success': true})
            : json(sendStatus, {
              'success': false,
              'message': 'User not found with this email',
            });
      case 'verify-reset-otp':
        return body['token'] == goodCode
            ? json(200, {'success': true})
            : json(400, {
              'success': false,
              'message': 'Invalid or expired password reset token',
            });
      case 'reset-password':
        lastResetBody = body;
        return json(200, {'success': true});
    }
    return json(404, {'success': false});
  });

  // Runs the test body with every http call going to the fake backend.
  void flowTest(String name, Future<void> Function(WidgetTester t) body) {
    testWidgets(name, (tester) async {
      calls = [];
      wentToLogin = 0;
      sendDelay = Duration.zero;
      sendStatus = 200;
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(430, 932));
      // The test font is wider than the real one, so the header overflows.
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      addTearDown(() => FlutterError.onError = onError);

      await http.runWithClient(() async {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ForgotPasswordScreen(goToLoginPage: () => wentToLogin++),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        await body(tester);
        // Unmount so the resend timer is cancelled.
        await tester.pumpWidget(const SizedBox());
      }, backend.call);
    });
  }

  Future<void> sendCodeFor(WidgetTester t) async {
    await t.enterText(find.byType(TextFormField).first, 'a@b.com');
    await t.pump();
    await t.tap(find.text('Send code'));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 400));
  }

  // The hidden field behind the six code boxes.
  final otpField = find.descendant(
    of: find.byType(OtpInput),
    matching: find.byType(TextField),
  );

  Future<void> typeCode(WidgetTester t, String code) async {
    await t.enterText(otpField, code);
    await t.pump(const Duration(milliseconds: 100));
  }

  bool locked(WidgetTester t, String key) =>
      t
          .widget<IgnorePointer>(
            find
                .descendant(
                  of: find.byKey(ValueKey(key)),
                  matching: find.byType(IgnorePointer),
                )
                .first,
          )
          .ignoring;

  flowTest(
    'first the email only: no code boxes, passwords visible but locked',
    (t) async {
      expect(find.text('Reset Password'), findsOneWidget);
      expect(find.text('Email Address'), findsOneWidget);
      expect(find.text('Verification code'), findsNothing);
      expect(find.byType(OtpInput), findsNothing);

      // Send code is a text link on the right, under the email field.
      final field = t.getRect(find.byType(TextFormField).first);
      final link = t.getRect(find.text('Send code'));
      expect(link.center.dx, greaterThan(field.center.dx));
      expect(link.top, greaterThan(field.bottom));

      expect(find.text('New Password'), findsOneWidget);
      expect(find.text('Confirm Password'), findsOneWidget);
      expect(find.text('RESET PASSWORD'), findsOneWidget);

      expect(locked(t, 'lock-email'), isFalse);
      expect(locked(t, 'lock-password'), isTrue);

      // A locked field ignores typing, and Send code needs a valid email.
      await t.tap(find.text('Send code'));
      await t.pump();
      expect(calls, isEmpty, reason: 'disabled until the email is valid');
      await t.tap(find.text('RESET PASSWORD'), warnIfMissed: false);
      await t.pump();
      expect(calls, isEmpty);

      await sendCodeFor(t);
      expect(calls, ['forgot-password']);
    },
  );

  flowTest(
    'the code boxes appear after the code was sent; passwords stay locked',
    (t) async {
      await sendCodeFor(t);
      expect(find.text('Verification code'), findsOneWidget);
      expect(find.byType(OtpInput), findsOneWidget);
      expect(locked(t, 'lock-email'), isTrue);
      expect(locked(t, 'lock-password'), isTrue);
      expect(find.text('Send code'), findsNothing);
    },
  );

  flowTest('the code boxes do not exist while the code is still being sent', (
    t,
  ) async {
    sendDelay = const Duration(seconds: 2);
    await t.enterText(find.byType(TextFormField).first, 'a@b.com');
    await t.pump();
    await t.tap(find.text('Send code'));
    await t.pump(const Duration(milliseconds: 100));

    // Still sending: no boxes yet, not even locked ones.
    expect(find.text('Sending code…'), findsOneWidget);
    expect(find.byType(OtpInput), findsNothing);
    expect(locked(t, 'lock-email'), isTrue);

    await t.pump(const Duration(seconds: 3));
    expect(find.text('Sending code…'), findsNothing);
    expect(find.byType(OtpInput), findsOneWidget);
    expect(
      find.textContaining("Didn't get the code?", findRichText: true),
      findsOneWidget,
    );
  });

  flowTest('if sending fails the code boxes never show up', (t) async {
    sendStatus = 404;
    sendDelay = const Duration(seconds: 1);
    await t.enterText(find.byType(TextFormField).first, 'a@b.com');
    await t.pump();
    await t.tap(find.text('Send code'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Sending code…'), findsOneWidget);
    expect(find.byType(OtpInput), findsNothing, reason: 'not while sending');

    await t.pump(const Duration(seconds: 2));
    expect(find.text('User not found with this email'), findsOneWidget);
    expect(find.byType(OtpInput), findsNothing, reason: 'not after failing');
    expect(find.text('Verification code'), findsNothing);
    expect(locked(t, 'lock-email'), isFalse);
    expect(find.text('Send code'), findsOneWidget);
    await t.pump(const Duration(seconds: 5)); // let the toast go
  });

  // The outermost fade is the one the lock puts around the part.
  double opacityOf(WidgetTester t, String key) =>
      t
          .widgetList<AnimatedOpacity>(
            find.descendant(
              of: find.byKey(ValueKey(key)),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .first
          .opacity;

  flowTest('tight spacing: Send code sits close above the passwords', (
    t,
  ) async {
    await t.enterText(find.byType(TextFormField).first, 'a@b.com');
    await t.pump();
    final gap =
        t.getRect(find.text('New Password')).top -
        t.getRect(find.text('Send code')).bottom;
    expect(gap, lessThan(20));
  });

  flowTest('tight spacing: the code boxes sit close above the passwords', (
    t,
  ) async {
    await sendCodeFor(t);
    final gap =
        t.getRect(find.text('New Password')).top -
        t.getRect(find.byType(OtpInput)).bottom;
    expect(gap, inInclusiveRange(12, 24));
  });

  flowTest('after sending, the email and the passwords are faded the same', (
    t,
  ) async {
    await sendCodeFor(t);
    expect(locked(t, 'lock-email'), isTrue);
    expect(opacityOf(t, 'lock-email'), opacityOf(t, 'lock-password'));
    expect(opacityOf(t, 'lock-email'), lessThan(1));
  });

  flowTest('the Verification code label is the same grey as the faded ones', (
    t,
  ) async {
    await sendCodeFor(t);
    final faded = t
        .widget<Text>(find.text('New Password'))
        .style!
        .color!
        .withValues(alpha: opacityOf(t, 'lock-password'));
    final label = t.widget<Text>(find.text('Verification code')).style!.color!;
    expect(label.a, closeTo(opacityOf(t, 'lock-password'), 0.01));
    expect(label.r, faded.r);
    expect(label.g, faded.g);
    expect(label.b, faded.b);
  });

  flowTest('step 2 shows the code boxes with a resend countdown', (t) async {
    await sendCodeFor(t);
    expect(find.text('Check your email'), findsOneWidget);
    expect(
      find.text('Enter the 6-digit code we sent to a@b.com'),
      findsOneWidget,
    );
    expect(
      find.text("Didn't get the code? Resend code in 0:30"),
      findsOneWidget,
    );

    await t.pump(const Duration(seconds: 31));
    expect(
      find.textContaining('Resend code', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('0:30'), findsNothing);
  });

  flowTest('the code is checked by itself on the 6th digit, once', (t) async {
    await sendCodeFor(t);
    await typeCode(t, '12345');
    expect(calls, ['forgot-password'], reason: 'five digits are not enough');

    await typeCode(t, '123456');
    expect(calls.where((c) => c == 'verify-reset-otp'), hasLength(1));
    await t.pump(const Duration(seconds: 1)); // let the step change finish
  });

  flowTest('a wrong code shows an error, then clears for another try', (
    t,
  ) async {
    await sendCodeFor(t);
    await typeCode(t, '000000');
    await t.pump(const Duration(milliseconds: 100));
    expect(
      find.text('That code is incorrect. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Create a new password'), findsNothing);

    await t.pump(const Duration(seconds: 1));
    expect(
      find.text('That code is incorrect. Please try again.'),
      findsNothing,
    );
    final field = t.widget<TextField>(otpField);
    expect(field.controller!.text, isEmpty);
  });

  flowTest('a right code moves on to the new password, which then resets', (
    t,
  ) async {
    await sendCodeFor(t);
    await typeCode(t, goodCode);
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Code verified'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 600));

    expect(find.text('Create a new password'), findsOneWidget);
    expect(locked(t, 'lock-password'), isFalse);
    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(3)); // email, new, confirm

    await t.enterText(fields.at(1), 'newsecret1');
    await t.enterText(fields.at(2), 'newsecret1');
    await t.pump();
    await t.tap(find.text('RESET PASSWORD'));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 400));

    expect(calls.last, 'reset-password');
    expect(lastResetBody['token'], goodCode);
    expect(lastResetBody['newPassword'], 'newsecret1');
    expect(wentToLogin, 1);
  });

  flowTest('"Use a different email" goes back to step 1', (t) async {
    await sendCodeFor(t);
    await t.tap(find.text('Use a different email'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Reset Password'), findsOneWidget);
    expect(find.text('Send code'), findsOneWidget);
    expect(locked(t, 'lock-email'), isFalse);
    expect(find.byType(OtpInput), findsNothing);
  });
}
