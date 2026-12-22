import 'package:blyft/views/common_widgets/app_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    testWidgets('shows title and options, tap runs the action ($mode)', (
      tester,
    ) async {
      var tapped = 0;
      await tester.pumpWidget(
        MaterialApp(
          themeMode: mode,
          theme: ThemeData.light(),
          darkTheme: ThemeData.dark(),
          home: Builder(
            builder:
                (context) => Scaffold(
                  body: TextButton(
                    onPressed:
                        () => showAppSheet<void>(
                          context: context,
                          title: 'Less like this',
                          options: [
                            SheetOption(
                              icon: Icons.block_rounded,
                              label: 'Hide stories from The Hindu',
                              onTap: () => tapped++,
                            ),
                          ],
                        ),
                    child: const Text('open'),
                  ),
                ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Less like this'), findsOneWidget);
      await tester.tap(find.text('Hide stories from The Hindu'));
      expect(tapped, 1);
    });
  }
}
