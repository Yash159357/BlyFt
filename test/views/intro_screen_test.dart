import 'package:blyft/controller/cubit/theme/theme_cubit.dart';
import 'package:blyft/controller/cubit/theme/theme_state.dart';
import 'package:blyft/controller/services/tutorial_service.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/models/theme_model.dart';
import 'package:blyft/views/intro_screen/intro_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) return;
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
  });

  Widget app(Widget home, ThemeCubit cubit) {
    // Built once: a router created inside the builder would reset to '/'
    // every time the theme changes.
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, __) => home),
        GoRoute(
          path: '/home/:i',
          builder: (_, __) => const Scaffold(body: Text('HOME')),
        ),
      ],
    );
    return BlocProvider.value(
      value: cubit,
      child: BlocBuilder<ThemeCubit, ThemeState>(
        builder:
            (context, s) => MaterialApp.router(
              theme: createAppTheme(s.currentTheme),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: router,
            ),
      ),
    );
  }

  group('intro screen', () {
    // SharedPreferences resolves on real async, so warm it up outside the
    // fake-async zone.
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await SharedPreferences.getInstance();
    });

    testWidgets('walks the slides, picks a colour and lands on home', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1290, 2796);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final cubit = ThemeCubit(initialTheme: AppTheme.defaultTheme);
      await tester.pumpWidget(app(const IntroductionScreen(), cubit));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('NEXT'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('NEXT'));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
      }
      await tester.tap(find.text('CUSTOMIZE THEME'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('GET STARTED'), findsOneWidget);

      await tester.tap(find.text('GET STARTED'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.text('HOME'), findsOneWidget);
      expect(await TutorialService.shouldShowTutorial(), isFalse);
    });

    testWidgets('SKIP skips the slides only and shows the theme step', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1290, 2796);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final cubit = ThemeCubit(initialTheme: AppTheme.defaultTheme);
      await tester.pumpWidget(app(const IntroductionScreen(), cubit));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('SKIP'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('GET STARTED'), findsOneWidget);
      expect(find.text('HOME'), findsNothing);

      // Picking a colour applies it straight away.
      final orange = AppTheme.availableThemes.firstWhere(
        (t) => t.name == 'Orange',
      );
      await tester.tap(find.bySemanticsLabel('Orange'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 500));
      expect(cubit.state.currentTheme.name, 'Orange');
      final button = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'GET STARTED'),
      );
      expect(button.style!.backgroundColor!.resolve({}), orange.primaryColor);
    });
  });
}
