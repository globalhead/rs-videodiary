import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rs_videodiary/ui/clips/filmstrip.dart';

void main() {
  /// Shows a 400 px strip over an [original] with a 4 s window at
  /// [start], and collects the starts it asks for.
  Future<List<Duration>> pumpStrip(
    WidgetTester tester,
    Duration start, {
    Duration original = const Duration(seconds: 20),
    Duration? playhead,
  }) async {
    final asked = <Duration>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 400,
            child: Filmstrip(
              frames: const [],
              original: original,
              start: start,
              length: const Duration(seconds: 4),
              onStart: asked.add,
              playhead: playhead,
            ),
          ),
        ),
      ),
    );
    return asked;
  }

  testWidgets('the window sits in the middle, whatever the start', (
    tester,
  ) async {
    await pumpStrip(tester, const Duration(seconds: 10));
    final strip = tester.getRect(find.byType(Filmstrip));
    final window = tester.getRect(
      find.descendant(
        of: find.byType(Filmstrip),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(window.center.dx, closeTo(strip.center.dx, 0.5));
    // 4 s of a 20 s original across 400 px.
    expect(window.width, closeTo(80, 0.5));
  });

  testWidgets('the frames slide along with the playing original', (
    tester,
  ) async {
    // A 20 s original spans the strip: 20 px a second.
    Finder frames() =>
        find.descendant(of: find.byType(Filmstrip), matching: find.byType(Row));
    await pumpStrip(tester, const Duration(seconds: 10));
    final atStart = tester.getTopLeft(frames()).dx;
    await pumpStrip(
      tester,
      const Duration(seconds: 10),
      playhead: const Duration(seconds: 12),
    );
    // Two seconds on, the frames have moved 40 px left.
    expect(tester.getTopLeft(frames()).dx, closeTo(atStart - 40, 0.5));
    await pumpStrip(tester, const Duration(seconds: 10));
    expect(tester.getTopLeft(frames()).dx, closeTo(atStart, 0.5));
  });

  testWidgets('dragging left brings later frames under the window', (
    tester,
  ) async {
    // A 20 s original spans the strip: 20 px a second.
    final asked = await pumpStrip(tester, const Duration(seconds: 10));
    final strip = tester.getTopLeft(find.byType(Filmstrip));
    final gesture = await tester.startGesture(strip + const Offset(30, 28));
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.up();
    // 60 px is 3 s, from wherever the finger landed.
    expect(asked.last, const Duration(seconds: 13));
  });

  testWidgets('a long original shows 30 s across the strip', (tester) async {
    final asked = await pumpStrip(
      tester,
      const Duration(seconds: 10),
      original: const Duration(minutes: 2),
    );
    final strip = tester.getTopLeft(find.byType(Filmstrip));
    final gesture = await tester.startGesture(strip + const Offset(200, 28));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.up();
    // 400 px is 30 s, so 40 px back is 3 s earlier.
    expect(asked.last, const Duration(seconds: 7));
  });

  testWidgets('a tap moves nothing', (tester) async {
    final asked = await pumpStrip(tester, const Duration(seconds: 10));
    final strip = tester.getTopLeft(find.byType(Filmstrip));
    await tester.tapAt(strip + const Offset(20, 28));
    await tester.tapAt(strip + const Offset(380, 28));
    expect(asked, isEmpty);
  });

  test('asks for about ten frames per width', () {
    expect(Filmstrip.framesFor(const Duration(seconds: 8)), 10);
    expect(Filmstrip.framesFor(const Duration(minutes: 1)), 20);
    expect(Filmstrip.framesFor(const Duration(hours: 1)), 40);
  });
}
