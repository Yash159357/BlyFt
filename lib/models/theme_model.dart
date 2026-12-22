import 'package:flutter/material.dart';

class AppTheme {
  final String name;

  /// The colour as designed, whatever the mode.
  final Color basePrimary;
  final Color secondaryColor;
  final int colorValue;
  final bool isDarkMode;

  const AppTheme({
    required this.name,
    required Color primaryColor,
    required this.secondaryColor,
    required this.colorValue,
    this.isDarkMode = true,
  }) : basePrimary = primaryColor;

  /// The BlyFt brand colour (the navy of the logo tile). Default.
  static const defaultTheme = AppTheme(
    name: 'Navy',
    primaryColor: Color(0xFF1F2F5C),
    secondaryColor: Color(0xFF3B6FE0),
    colorValue: 0xFF1F2F5C,
  );

  /// Dark colours disappear on a dark background, so in dark mode they are
  /// swapped for this brighter blue (the same one the sign-in screens use).
  static const Color _darkModeBrand = Color(0xFF3B6FE0);

  /// The colour to paint with: [basePrimary], unless it is too dark to see in
  /// dark mode. Everything in the app reads this, so Navy stays readable.
  Color get primaryColor =>
      isDarkMode && basePrimary.computeLuminance() < 0.05
          ? _darkModeBrand
          : basePrimary;

  /// A small, curated set: refined mid-tones that read well on both the light
  /// and the dark background, and carry white text. (The old Material
  /// primaries were too saturated; Pink, Red, Purple and Green are retired.)
  static const availableThemes = [
    defaultTheme,
    AppTheme(
      name: 'Blue',
      primaryColor: Color(0xFF2563EB),
      secondaryColor: Color(0xFF60A5FA),
      colorValue: 0xFF2563EB,
    ),
    AppTheme(
      name: 'Indigo',
      primaryColor: Color(0xFF4F46E5),
      secondaryColor: Color(0xFF818CF8),
      colorValue: 0xFF4F46E5,
    ),
    AppTheme(
      name: 'Violet',
      primaryColor: Color(0xFF7C3AED),
      secondaryColor: Color(0xFFA78BFA),
      colorValue: 0xFF7C3AED,
    ),
    AppTheme(
      name: 'Teal',
      primaryColor: Color(0xFF0D9488),
      secondaryColor: Color(0xFF2DD4BF),
      colorValue: 0xFF0D9488,
    ),
    AppTheme(
      name: 'Emerald',
      primaryColor: Color(0xFF059669),
      secondaryColor: Color(0xFF34D399),
      colorValue: 0xFF059669,
    ),
    AppTheme(
      name: 'Orange',
      primaryColor: Color(0xFFEA580C),
      secondaryColor: Color(0xFFFB923C),
      colorValue: 0xFFEA580C,
    ),
    AppTheme(
      name: 'Rose',
      primaryColor: Color(0xFFE11D48),
      secondaryColor: Color(0xFFFB7185),
      colorValue: 0xFFE11D48,
    ),
  ];

  /// Colours that were removed, and the one each moves to when a user had
  /// saved it.
  static const _retired = {
    'Pink': 'Rose',
    'Red': 'Rose',
    'Purple': 'Violet',
    'Green': 'Emerald',
  };

  Map<String, dynamic> toJson() => {
    'name': name,
    'colorValue': colorValue,
    'isDarkMode': isDarkMode,
  };

  factory AppTheme.fromJson(Map<String, dynamic> json) {
    final mode = json['isDarkMode'] ?? true;
    // A saved colour that is still offered (or was retired) takes the current
    // palette's version, so old saves don't keep the old, harsher shade.
    final name = _retired[json['name']] ?? json['name'];
    for (final t in availableThemes) {
      if (t.name == name) return t.copyWith(isDarkMode: mode);
    }
    return AppTheme(
      name: json['name'],
      primaryColor: Color(json['colorValue']),
      secondaryColor: Color(json['colorValue']).withAlpha((0.8 * 255).toInt()),
      colorValue: json['colorValue'],
      isDarkMode: json['isDarkMode'] ?? true,
    );
  }

  AppTheme copyWith({
    String? name,
    Color? primaryColor,
    Color? secondaryColor,
    int? colorValue,
    bool? isDarkMode,
  }) {
    return AppTheme(
      name: name ?? this.name,
      primaryColor: primaryColor ?? basePrimary,
      secondaryColor: secondaryColor ?? this.secondaryColor,
      colorValue: colorValue ?? this.colorValue,
      isDarkMode: isDarkMode ?? this.isDarkMode,
    );
  }
}

MaterialColor _createMaterialColor(Color color) {
  final strengths = <double>[.05];
  final swatch = <int, Color>{};
  final int r = (color.r * 255.0).round() & 0xff,
      g = (color.g * 255.0).round() & 0xff,
      b = (color.b * 255.0).round() & 0xff;

  for (int i = 1; i < 10; i++) {
    strengths.add(0.1 * i);
  }

  for (final strength in strengths) {
    final double ds = 0.5 - strength;
    swatch[(strength * 1000).round()] = Color.fromRGBO(
      r + ((ds < 0 ? r : (255 - r)) * ds).round(),
      g + ((ds < 0 ? g : (255 - g)) * ds).round(),
      b + ((ds < 0 ? b : (255 - b)) * ds).round(),
      1,
    );
  }

  return MaterialColor(color.toARGB32(), swatch);
}

ThemeData createAppTheme(AppTheme appTheme) {
  final brightness = appTheme.isDarkMode ? Brightness.dark : Brightness.light;
  final surfaceColor =
      appTheme.isDarkMode ? const Color(0xFF1E1E1E) : Colors.white;
  final primary = appTheme.primaryColor;
  final onSurfaceColor = appTheme.isDarkMode ? Colors.white : Colors.black87;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    primarySwatch: _createMaterialColor(primary),
    primaryColor: primary,
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: primary,
      secondary: appTheme.secondaryColor,
      surface: surfaceColor,
      error: Colors.red,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: onSurfaceColor,
      onError: Colors.white,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: surfaceColor,
      foregroundColor: onSurfaceColor,
      elevation: 0,
      iconTheme: IconThemeData(color: primary),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: Colors.white,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: primary,
      foregroundColor: Colors.white,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return primary;
        }
        return Colors.grey[400];
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return primary.withAlpha((0.3 * 255).toInt());
        }
        return Colors.grey[800];
      }),
    ),
    cardTheme: CardThemeData(
      color: surfaceColor,
      elevation: 1,
      margin: const EdgeInsets.all(8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    textTheme: TextTheme(
      bodyLarge: TextStyle(color: onSurfaceColor),
      bodyMedium: TextStyle(color: onSurfaceColor),
      titleLarge: TextStyle(color: onSurfaceColor, fontWeight: FontWeight.bold),
    ),
  );
}
