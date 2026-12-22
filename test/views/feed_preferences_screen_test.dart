import 'package:blyft/controller/cubit/theme/theme_cubit.dart';
import 'package:blyft/controller/cubit/theme/theme_state.dart';
import 'package:blyft/controller/services/preferences_repository.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/models/theme_model.dart';
import 'package:blyft/views/inner_screens/feed_preferences_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRepo extends PreferencesRepository {
  FeedPreferences? saved;

  @override
  Future<PreferenceOptions> options() async => const PreferenceOptions(
    langs: [
      LanguageOption('en', 'English', 'English'),
      LanguageOption('hi', 'Hindi', 'हिन्दी'),
    ],
    states: [
      StateOption('MH', 'Maharashtra'),
      StateOption('KA', 'Karnataka'),
      StateOption('KL', 'Kerala'),
    ],
    topics: ['Sports', 'Tech'],
  );

  @override
  Future<FeedPreferences> mine() async => const FeedPreferences();

  @override
  Future<FeedPreferences> save(FeedPreferences prefs) async => saved = prefs;

  @override
  Future<void> markPrompted() async {}
}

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

  group('preferences screen', () {
    Future<_FakeRepo> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1290, 2796);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final repo = _FakeRepo();
      await tester.pumpWidget(
        app(
          FeedPreferencesScreen(onboarding: true, repository: repo),
          ThemeCubit(
            initialTheme: AppTheme.defaultTheme.copyWith(isDarkMode: true),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      return repo;
    }

    testWidgets('state sheet filters by search and picks a state', (
      tester,
    ) async {
      final repo = await open(tester);
      expect(find.text('Make BlyFt yours'), findsOneWidget);

      await tester.tap(find.text('Not set'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Maharashtra'), findsOneWidget);
      expect(find.text('Karnataka'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'ker');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Kerala'), findsOneWidget);
      expect(find.text('Maharashtra'), findsNothing);

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('No matching state'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'ker');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Kerala'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Kerala'), findsOneWidget);

      await tester.tap(find.text('CONTINUE'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(repo.saved?.state, 'KL');
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('follows the colour and mode the user chose', (tester) async {
      tester.view.physicalSize = const Size(1290, 2796);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final orange = AppTheme.availableThemes.firstWhere(
        (t) => t.name == 'Orange',
      );
      await tester.pumpWidget(
        app(
          FeedPreferencesScreen(onboarding: true, repository: _FakeRepo()),
          ThemeCubit(initialTheme: orange.copyWith(isDarkMode: false)),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final button = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'CONTINUE'),
      );
      expect(button.style!.backgroundColor!.resolve({}), orange.primaryColor);
      expect(
        Theme.of(tester.element(find.byType(FeedPreferencesScreen))).brightness,
        Brightness.light,
      );
    });

    testWidgets('"Not set" is hidden while searching', (tester) async {
      await open(tester);
      await tester.tap(find.text('Not set'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.enterText(find.byType(TextField), 'ma');
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Not set'),
        ),
        findsNothing,
      );
    });
  });
}
