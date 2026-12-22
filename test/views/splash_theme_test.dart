import 'package:blyft/controller/cubit/theme/theme_cubit.dart';
import 'package:blyft/controller/cubit/theme/theme_state.dart';
import 'package:blyft/controller/services/theme_service.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/models/theme_model.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  Future<void> showSplash(WidgetTester tester, {required bool dark}) async {
    final cubit = ThemeCubit(
      initialTheme: AppTheme.defaultTheme.copyWith(isDarkMode: dark),
    );
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: BlocBuilder<ThemeCubit, ThemeState>(
          builder:
              (context, s) => MaterialApp(
                theme: createAppTheme(s.currentTheme),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: const SplashScreen(),
              ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  /// First colour of the splash's background gradient.
  Color backgroundStart(WidgetTester tester) {
    final starts = {AuthPalette.dark.bgStart, AuthPalette.light.bgStart};
    for (final c in tester.widgetList<Container>(find.byType(Container))) {
      final d = c.decoration;
      if (d is BoxDecoration && d.gradient is LinearGradient) {
        final first = (d.gradient as LinearGradient).colors.first;
        if (starts.contains(first)) return first;
      }
    }
    throw StateError('splash background not found');
  }

  testWidgets('splash is dark in dark mode', (tester) async {
    await showSplash(tester, dark: true);
    expect(backgroundStart(tester), AuthPalette.dark.bgStart);
    await leave(tester);
  });

  testWidgets('splash is light in light mode', (tester) async {
    await showSplash(tester, dark: false);
    expect(backgroundStart(tester), AuthPalette.light.bgStart);
    await leave(tester);
  });

  testWidgets('splash switches when the mode changes', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await showSplash(tester, dark: true);
    final ctx = tester.element(find.byType(SplashScreen));
    await tester.runAsync(() => ctx.read<ThemeCubit>().toggleDarkMode(false));
    await tester.pump(); // rebuild with the new theme
    await tester.pump(const Duration(milliseconds: 400)); // theme fade
    expect(backgroundStart(tester), AuthPalette.light.bgStart);
    await leave(tester);
  });

  group('saved mode', () {
    test('is remembered and applied on the next launch', () async {
      SharedPreferences.setMockInitialValues({});
      await ThemeService.instance.init();
      expect((await ThemeService.instance.loadTheme()).isDarkMode, isTrue);

      // The user switches to light mode…
      await ThemeCubit().toggleDarkMode(false);

      // …and next launch (fresh read from storage) opens in light mode.
      final saved = await ThemeService.instance.loadTheme();
      expect(saved.isDarkMode, isFalse);
      final cubit = ThemeCubit(initialTheme: saved);
      expect(cubit.state.currentTheme.isDarkMode, isFalse);
      expect(cubit.state.status, ThemeStatus.loaded);
    });

    test('opens in dark mode by default on first launch', () async {
      SharedPreferences.setMockInitialValues({});
      await ThemeService.instance.init();
      await ThemeService.instance.clearTheme();
      expect((await ThemeService.instance.loadTheme()).isDarkMode, isTrue);
    });
  });
}
