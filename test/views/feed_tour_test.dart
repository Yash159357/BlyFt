import 'package:blyft/views/common_widgets/feed_tour.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _labels = FeedTourLabels(next: 'Next', skip: 'Skip', done: 'Done');

/// A screen with one target on it and a button that starts the tour.
Future<void> _pumpHost(
  WidgetTester tester,
  List<FeedTourStep> Function(GlobalKey onScreen) steps, {
  required VoidCallback onClosed,
}) async {
  final target = GlobalKey();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder:
              (context) => Column(
                children: [
                  const SizedBox(height: 200),
                  SizedBox(key: target, width: 120, height: 40),
                  TextButton(
                    onPressed: () async {
                      await showFeedTour(
                        context,
                        steps: steps(target),
                        labels: _labels,
                      );
                      onClosed();
                    },
                    child: const Text('start'),
                  ),
                ],
              ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('start'));
  // The tour animates forever, so pump fixed frames instead of settling.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('walks through the steps and finishes', (tester) async {
    var closed = false;
    await _pumpHost(
      tester,
      (key) => [
        const FeedTourStep(
          icon: Icons.swipe_up,
          title: 'Swipe',
          body: 'b',
          gesture: TourGesture.swipeUp,
        ),
        FeedTourStep(target: key, icon: Icons.chat, title: 'Chat', body: 'b'),
      ],
      onClosed: () => closed = true,
    );

    expect(find.text('Swipe'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Chat'), findsOneWidget);
    // Last step: no Skip, and the button finishes the tour.
    expect(find.text('Skip'), findsNothing);
    await tester.tap(find.text('Done'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(closed, isTrue);
    expect(find.text('Chat'), findsNothing);
  });

  testWidgets('leaves out steps whose target is not on screen', (
    tester,
  ) async {
    await _pumpHost(
      tester,
      (key) => [
        FeedTourStep(
          target: GlobalKey(), // never attached
          icon: Icons.verified,
          title: 'Missing',
          body: 'b',
        ),
        FeedTourStep(target: key, icon: Icons.chat, title: 'Chat', body: 'b'),
      ],
      onClosed: () {},
    );

    expect(find.text('Missing'), findsNothing);
    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('skip closes the tour', (tester) async {
    var closed = false;
    await _pumpHost(
      tester,
      (key) => [
        const FeedTourStep(icon: Icons.swipe_up, title: 'One', body: 'b'),
        const FeedTourStep(icon: Icons.swipe_right, title: 'Two', body: 'b'),
      ],
      onClosed: () => closed = true,
    );

    await tester.tap(find.text('Skip'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(closed, isTrue);
    expect(find.text('One'), findsNothing);
  });

  testWidgets('does nothing when no step can be shown', (tester) async {
    var closed = false;
    await _pumpHost(
      tester,
      (_) => [
        FeedTourStep(
          target: GlobalKey(),
          icon: Icons.chat,
          title: 'Gone',
          body: 'b',
        ),
      ],
      onClosed: () => closed = true,
    );

    expect(closed, isTrue);
    expect(find.text('Gone'), findsNothing);
  });
}
