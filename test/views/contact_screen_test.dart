import 'package:blyft/controller/cubit/theme/theme_cubit.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/models/theme_model.dart';
import 'package:blyft/views/inner_screens/contact_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> open(WidgetTester tester, {required bool dark}) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final theme = AppTheme.defaultTheme.copyWith(isDarkMode: dark);
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => ThemeCubit(initialTheme: theme),
        child: MaterialApp(
          theme: createAppTheme(theme),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ContactUsScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  for (final dark in [true, false]) {
    testWidgets('lists both contacts and copies on tap (dark: $dark)', (
      tester,
    ) async {
      String? copied;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String?;
            }
            return null;
          });
      await open(tester, dark: dark);
      expect(find.text('Contact Us'), findsOneWidget);
      expect(find.text('Samarth Sharma'), findsOneWidget);
      expect(find.text('Yash'), findsOneWidget);

      await tester.tap(find.text('yashmalihan3@gmail.com'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(copied, 'yashmalihan3@gmail.com');
      expect(find.textContaining('copied'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });
  }
}
