import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/views/auth/signup.dart';
import 'package:blyft/views/common_widgets/user_initials.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('userInitials', () {
    test('uses the first letter of up to two words', () {
      expect(userInitials('Samarth Sharma'), 'SS');
      expect(userInitials('samarth'), 'S');
      expect(userInitials('  anna  maria  de souza '), 'AM');
    });

    test('falls back to ? when there is no name', () {
      expect(userInitials(null), '?');
      expect(userInitials(''), '?');
      expect(userInitials('   '), '?');
    });

    test('handles non-latin names', () {
      expect(userInitials('समर्थ शर्मा'), 'सश');
    });
  });

  testWidgets('sign-up no longer asks for a profile photo', (tester) async {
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

    expect(find.byIcon(Icons.add_a_photo_rounded), findsNothing);
    // Name, email and password are the only fields.
    expect(find.byType(TextFormField), findsNWidgets(3));
  });
}
