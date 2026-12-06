import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rs_videodiary/ui/clips/filmstrip.dart';

void main() {
  /// Shows a 400 px strip over a 40 s original with a 4 s window at
  /// [start], and collects the starts it asks for.
  Future<List<Duration>> pumpStrip(WidgetTester tester, Duration start) async {
    final asked = <Duration>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 400,
            child: Filmstrip(
              frames: const [],
              original: const Duration(seconds: 40),
              start: start,
              length: const Duration(seconds: 4),
              onStart: asked.add,
            ),
          ),
        ),
      ),
    );
    return asked;
  }

  testWidgets('a drag from inside the window moves it by as far as it goes', (
    tester,
  ) async {
    // The window covers 100–140 px; the finger lands near its right edge.
    final asked = await pumpStrip(tester, const Duration(seconds: 10));
    final strip = tester.getTopLeft(find.byType(Filmstrip));
    final gesture = await tester.startGesture(strip + const Offset(135, 28));
    await gesture.moveBy(const Offset(20, 0));
    await gesture.moveBy(const Offset(30, 0));
    await gesture.up();
    // 50 px is 5 s; no step ever centred the window on the finger.
    expect(asked.last, const Duration(seconds: 15));
    expect(asked.every((s) => s >= const Duration(seconds: 10)), isTrue);
  });

  testWidgets('a drag from beside the window moves it without a jump', (
    tester,
  ) async {
    final asked = await pumpStrip(tester, const Duration(seconds: 10));
    final strip = tester.getTopLeft(find.byType(Filmstrip));
    final gesture = await tester.startGesture(strip + const Offset(300, 28));
    await gesture.moveBy(const Offset(-30, 0));
    await gesture.up();
    expect(asked.last, const Duration(seconds: 7));
  });

  testWidgets('a tap on the window leaves it; a tap beside it moves it', (
    tester,
  ) async {
    final asked = await pumpStrip(tester, const Duration(seconds: 10));
    final strip = tester.getTopLeft(find.byType(Filmstrip));
    await tester.tapAt(strip + const Offset(105, 28));
    expect(asked, isEmpty);
    await tester.tapAt(strip + const Offset(300, 28));
    // Centred on 30 s.
    expect(asked, [const Duration(seconds: 28)]);
  });
}
