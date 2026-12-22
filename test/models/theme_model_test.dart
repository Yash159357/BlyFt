import 'package:blyft/models/theme_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Navy, the brand colour, is the default and comes first', () {
    expect(AppTheme.defaultTheme.name, 'Navy');
    expect(AppTheme.availableThemes.first, AppTheme.defaultTheme);
    expect(AppTheme.defaultTheme.isDarkMode, isTrue);
  });

  test('a colour too dark for dark mode is swapped for a readable blue', () {
    final dark = AppTheme.defaultTheme.copyWith(isDarkMode: true);
    final light = AppTheme.defaultTheme.copyWith(isDarkMode: false);
    expect(dark.primaryColor.computeLuminance(), greaterThan(0.1));
    expect(light.primaryColor.toARGB32(), 0xFF1F2F5C);
  });

  test('bright colours are left alone in both modes', () {
    final orange = AppTheme.availableThemes.firstWhere(
      (t) => t.name == 'Orange',
    );
    expect(orange.copyWith(isDarkMode: true).primaryColor, orange.primaryColor);
  });

  test('saved themes still load', () {
    final restored = AppTheme.fromJson(AppTheme.defaultTheme.toJson());
    expect(restored.name, 'Navy');
    expect(restored.colorValue, 0xFF1F2F5C);
  });

  test('every colour in the palette carries white text legibly', () {
    for (final t in AppTheme.availableThemes) {
      final l = t.basePrimary.computeLuminance();
      // WCAG contrast of white on the colour: 1.05 / (l + 0.05)
      expect(1.05 / (l + 0.05), greaterThan(3.4), reason: t.name);
    }
  });

  test('retired colours move to the nearest new one', () {
    final pink = AppTheme.fromJson({
      'name': 'Pink',
      'colorValue': 0xFFE91E63,
      'isDarkMode': false,
    });
    expect(pink.name, 'Rose');
    expect(pink.colorValue, 0xFFE11D48);
    expect(pink.isDarkMode, isFalse);
  });

  test('a still-offered colour saved with its old shade gets the new one', () {
    final blue = AppTheme.fromJson({'name': 'Blue', 'colorValue': 0xFF2196F3});
    expect(blue.colorValue, 0xFF2563EB);
    expect(blue.isDarkMode, isTrue);
  });
}
