import 'package:blyft/views/auth/auth_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<AuthPalette> paletteFor(WidgetTester tester, Brightness b) async {
    late AuthPalette p;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: b),
        home: Builder(
          builder: (context) {
            p = AuthPalette.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    return p;
  }

  testWidgets('follows the app brightness', (tester) async {
    final dark = await paletteFor(tester, Brightness.dark);
    expect(dark, same(AuthPalette.dark));
    expect(dark.logoAsset, contains('white'));
    expect(dark.overlayStyle.statusBarIconBrightness, Brightness.light);

    final light = await paletteFor(tester, Brightness.light);
    expect(light, same(AuthPalette.light));
    expect(light.logoAsset, dark.logoAsset); // same logo in both modes
    expect(light.overlayStyle.statusBarIconBrightness, Brightness.dark);
  });

  test('text is readable on its panel in both modes', () {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final p in [AuthPalette.dark, AuthPalette.light]) {
      expect(contrast(p.text, p.panelTop), greaterThan(7)); // WCAG AAA
      expect(contrast(p.mutedText, p.panelTop), greaterThan(4.5)); // AA
      expect(contrast(p.text, p.fieldFill), greaterThan(7));
      expect(contrast(p.accent, p.panelTop), greaterThan(4.5)); // links
    }
  });

  test('overlay style is transparent', () {
    expect(AuthPalette.light.overlayStyle.statusBarColor, Colors.transparent);
    expect(SystemUiOverlayStyle.dark.statusBarIconBrightness, Brightness.dark);
  });
}
