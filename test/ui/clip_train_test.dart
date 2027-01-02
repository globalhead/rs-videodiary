import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rs_videodiary/domain/local_date.dart';
import 'package:rs_videodiary/state/library_controller.dart';
import 'package:rs_videodiary/ui/library_scope.dart';
import 'package:rs_videodiary/ui/movie/render_screen.dart';

import '../helpers.dart';

///
/// The train of thumbnails that runs along the bottom of the render
/// screen.
///
void main() {
  final clips = [
    for (var d = 1; d <= 12; d++) makeClip('c$d', LocalDate(2026, 3, d)),
  ];

  late LibraryController controller;

  Future<void> show(WidgetTester tester, int ready) => tester.pumpWidget(
    LibraryScope(
      controller: controller,
      child: MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: ClipTrain(clips: clips, ready: ready),
            ),
          ),
        ),
      ),
    ),
  );

  double leftOf(WidgetTester tester, String key) =>
      tester.getTopLeft(find.byKey(ValueKey(key))).dx;

  testWidgets('runs from right to left as clips are done', (tester) async {
    controller = (await tester.runAsync(makeController))!.controller;
    final train = find.byType(ClipTrain);
    // At the start, only the grey slot for the first clip, at the right.
    await show(tester, 0);
    expect(find.byKey(const ValueKey('train-waiting')), findsOneWidget);
    expect(find.byKey(const ValueKey('train-0')), findsNothing);
    final right = tester.getTopRight(train).dx;
    expect(
      tester.getTopRight(find.byKey(const ValueKey('train-waiting'))).dx,
      right,
    );
    // Two clips done: they sit before the grey slot, which stays right.
    await show(tester, 2);
    await tester.pumpAndSettle();
    expect(leftOf(tester, 'train-0'), lessThan(leftOf(tester, 'train-1')));
    expect(
      leftOf(tester, 'train-1'),
      lessThan(leftOf(tester, 'train-waiting')),
    );
    final before = leftOf(tester, 'train-0');
    // The next one slides the whole train a place to the left, smoothly.
    await show(tester, 3);
    await tester.pump(const Duration(milliseconds: 100));
    final moving = leftOf(tester, 'train-0');
    expect(moving, lessThan(before));
    await tester.pumpAndSettle();
    expect(leftOf(tester, 'train-0'), lessThan(moving));
    expect(leftOf(tester, 'train-0'), closeTo(before - 62, 0.01));
    // All done: no grey slot, the last clip at the right edge.
    await show(tester, 12);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('train-waiting')), findsNothing);
    expect(
      tester.getTopRight(find.byKey(const ValueKey('train-11'))).dx,
      right,
    );
  });
}
