import 'dart:async';
import 'dart:convert';

import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/views/auth/login.dart';
import 'package:blyft/views/auth/signup.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stands in for the Google account picker.
class _FakeGoogle extends GoogleSignInPlatform {
  int signIns = 0;
  bool cancel = false;

  /// While set, the account picker stays open until it completes.
  Completer<void>? gate;

  @override
  Future<void> init({
    List<String> scopes = const [],
    SignInOption signInOption = SignInOption.standard,
    String? hostedDomain,
    String? clientId,
  }) async {}

  @override
  Future<void> initWithParams(SignInInitParameters params) async {}

  @override
  Future<GoogleSignInUserData?> signIn() async {
    signIns++;
    await gate?.future;
    if (cancel) return null;
    return GoogleSignInUserData(
      email: 'new.user@gmail.com',
      id: '1',
      displayName: 'New User',
      idToken: 'fake-id-token',
    );
  }

  @override
  Future<GoogleSignInTokenData> getTokens({
    required String email,
    bool? shouldRecoverAuth,
  }) async => GoogleSignInTokenData(
    idToken: 'fake-id-token',
    accessToken: 'fake-access-token',
  );

  @override
  Future<void> signOut() async {}
}

void main() {
  // One fake for the whole file: GoogleSignIn keeps the platform it first saw.
  final google = _FakeGoogle();
  final requests = <http.Request>[];

  setUp(() {
    requests.clear();
    google
      ..signIns = 0
      ..cancel = false
      ..gate = null;
    GoogleSignInPlatform.instance = google;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  Future<void> openSignup(WidgetTester tester) async {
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

  Future<void> tapGoogle(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Google'));
    await tester.tap(find.text('Google'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Only the button that was pressed shows a spinner; the other sign-in
  /// buttons just dim, and the main button does not spin.
  void expectOnlyOneSpinner(WidgetTester tester, {required String pressed}) {
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    final inPressed = find.descendant(
      of: find.ancestor(
        of: find.byType(CircularProgressIndicator),
        matching: find.byType(ElevatedButton),
      ),
      matching: find.byType(CircularProgressIndicator),
    );
    expect(inPressed, findsOneWidget);
    final other = pressed == 'Google' ? 'Apple' : 'Google';
    final otherButton = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text(other),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(otherButton.onPressed, isNull, reason: '$other is not pressable');
    expect(find.text(other), findsOneWidget, reason: '$other has no spinner');
  }

  testWidgets('Google on the sign-up screen: cancel, then try again', (
    tester,
  ) async {
    await http.runWithClient(
      () async {
        await openSignup(tester);
        // 0. On the login screen only the pressed button spins (run first: the
        //    Google plugin remembers a signed-in account afterwards).
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: LoginScreen(
              goToSignupPage: () {},
              goToForgotPasswordPage: () {},
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        google.cancel = true;
        google.gate = Completer<void>();
        await tapGoogle(tester);
        expectOnlyOneSpinner(tester, pressed: 'Google');
        google.gate!.complete();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(CircularProgressIndicator), findsNothing);

        await openSignup(tester);

        // 1. The user closes the Google account picker: nothing happens.
        //    While it is open, only the Google button spins.
        google.cancel = true;
        google.gate = Completer<void>();
        await tapGoogle(tester);
        expectOnlyOneSpinner(tester, pressed: 'Google');
        google.gate!.complete();
        await tester.pump(const Duration(milliseconds: 300));
        expect(google.signIns, 2, reason: 'the Google account picker opens');
        expect(requests, isEmpty, reason: 'nothing is sent when cancelled');
        expect(find.byType(CircularProgressIndicator), findsNothing);

        // 2. They try again and pick an account: it goes to the backend,
        //    which creates the account the first time an email signs in.
        google.cancel = false;
        await tapGoogle(tester);
        expect(google.signIns, 3);
        expect(requests, hasLength(1));
        expect(requests.single.url.path, endsWith('/google'));
        expect(jsonDecode(requests.single.body)['idToken'], 'fake-id-token');

        // The backend said no → the user sees why, and the button is usable.
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.textContaining('Google sign in failed'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 5));
      },
      () => MockClient((req) async {
        requests.add(req);
        return http.Response(
          jsonEncode({'success': false, 'message': 'nope'}),
          401,
        );
      }),
    );
  });
}
