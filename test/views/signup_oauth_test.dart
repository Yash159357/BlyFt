import 'dart:convert';

import 'package:blyft/l10n/app_localizations.dart';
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
      ..cancel = false;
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

  testWidgets('Google on the sign-up screen: cancel, then try again', (
    tester,
  ) async {
    await http.runWithClient(
      () async {
        await openSignup(tester);

        // 1. The user closes the Google account picker: nothing happens.
        google.cancel = true;
        await tapGoogle(tester);
        expect(google.signIns, 1, reason: 'the Google account picker opens');
        expect(requests, isEmpty, reason: 'nothing is sent when cancelled');
        expect(find.byType(CircularProgressIndicator), findsNothing);

        // 2. They try again and pick an account: it goes to the backend,
        //    which creates the account the first time an email signs in.
        google.cancel = false;
        await tapGoogle(tester);
        expect(google.signIns, 2);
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
