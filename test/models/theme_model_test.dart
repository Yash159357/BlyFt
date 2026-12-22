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
}
