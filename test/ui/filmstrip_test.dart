import 'dart:io';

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
    Duration? previewAt,
    Duration length = const Duration(seconds: 4),
    List<(Duration, Duration)>? trims,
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
              length: length,
              onStart: asked.add,
              playhead: playhead,
              previewAt: previewAt,
              onTrim: (start, length) => trims?.add((start, length)),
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
    // The window is the box with the violet border.
    final window = tester.getRect(
      find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).border != null,
      ),
    );
    expect(window.center.dx, closeTo(strip.center.dx, 0.5));
    // A fifth of the 400 px strip, whatever the length.
    expect(window.width, closeTo(80, 0.5));
  });

  testWidgets('the frames slide along with the playing original', (
    tester,
  ) async {
    // The 4 s window is 80 px: 20 px a second.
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

  testWidgets('the handles change the length in tenths of a second', (
    tester,
  ) async {
    // The 4 s window is a fifth of the 400 px strip: 20 px a second. The 4 s
    // window runs from 160 to 240 px.
    final trims = <(Duration, Duration)>[];
    await pumpStrip(tester, const Duration(seconds: 10), trims: trims);
    final strip = tester.getTopLeft(find.byType(Filmstrip));
    // The right handle, dragged 23 px right: 1.15 s more, to the tenth.
    var gesture = await tester.startGesture(strip + const Offset(240, 28));
    await gesture.moveBy(const Offset(10, 0));
    await gesture.moveBy(const Offset(13, 0));
    await gesture.up();
    expect(trims.last, (
      const Duration(seconds: 10),
      const Duration(milliseconds: 5100),
    ));
    // The left handle, dragged 30 px right: starts 1.5 s later, same end.
    await pumpStrip(tester, const Duration(seconds: 10), trims: trims);
    gesture = await tester.startGesture(strip + const Offset(160, 28));
    await gesture.moveBy(const Offset(10, 0));
    await gesture.moveBy(const Offset(20, 0));
    await gesture.up();
    expect(trims.last, (
      const Duration(milliseconds: 11500),
      const Duration(milliseconds: 2500),
    ));
    // Never shorter than the shortest clip.
    gesture = await tester.startGesture(strip + const Offset(160, 28));
    await gesture.moveBy(const Offset(10, 0));
    await gesture.moveBy(const Offset(200, 0));
    await gesture.up();
    expect(trims.last.$2, const Duration(seconds: 1));
    expect(trims.last.$1 + trims.last.$2, const Duration(seconds: 14));
  });

  testWidgets('dragging left brings later frames under the window', (
    tester,
  ) async {
    // The 4 s window is 80 px: 20 px a second.
    final asked = await pumpStrip(tester, const Duration(seconds: 10));
    final strip = tester.getTopLeft(find.byType(Filmstrip));
    final gesture = await tester.startGesture(strip + const Offset(30, 28));
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.up();
    // 60 px is 3 s, from wherever the finger landed.
    expect(asked.last, const Duration(seconds: 13));
  });

  testWidgets('a longer window zooms out', (tester) async {
    final asked = await pumpStrip(
      tester,
      const Duration(seconds: 10),
      original: const Duration(minutes: 2),
      length: const Duration(seconds: 8),
    );
    final strip = tester.getTopLeft(find.byType(Filmstrip));
    final gesture = await tester.startGesture(strip + const Offset(200, 28));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.up();
    // 8 s fill the 80 px window, so 40 px back is 4 s earlier.
    expect(asked.last, const Duration(seconds: 6));
  });

  testWidgets('a short window zooms in and keeps its size', (tester) async {
    // 1 s fills the same 80 px window.
    final asked = await pumpStrip(
      tester,
      const Duration(seconds: 10),
      original: const Duration(seconds: 30),
      length: const Duration(seconds: 1),
    );
    final window = tester.getRect(
      find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).border != null,
      ),
    );
    expect(window.width, closeTo(80, 0.5));
    // Dragging follows the zoom: 80 px is now 1 s.
    final strip = tester.getTopLeft(find.byType(Filmstrip));
    final gesture = await tester.startGesture(strip + const Offset(300, 28));
    await gesture.moveBy(const Offset(-80, 0));
    await gesture.up();
    expect(asked.last, const Duration(seconds: 11));
  });

  testWidgets('a violet line shows where the preview is in the window', (
    tester,
  ) async {
    Finder line() => find.byKey(Filmstrip.previewLine);
    await pumpStrip(tester, const Duration(seconds: 10));
    expect(line(), findsNothing);
    // A 4 s window, 80 px wide, 1 s in: a quarter of the way across.
    await pumpStrip(
      tester,
      const Duration(seconds: 10),
      previewAt: const Duration(seconds: 11),
    );
    final strip = tester.getRect(find.byType(Filmstrip));
    final windowLeft = strip.center.dx - 40;
    expect(tester.getRect(line()).center.dx, closeTo(windowLeft + 20, 0.5));
    expect(tester.getRect(line()).width, 2);
  });

  testWidgets('a swipe glides on, slowing down, and a touch stops it', (
    tester,
  ) async {
    // The screen moves the window wherever the strip asks.
    var start = const Duration(seconds: 10);
    final asked = <Duration>[];
    Future<void> show() => tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 400,
            child: StatefulBuilder(
              builder: (context, setState) => Filmstrip(
                frames: const [],
                original: const Duration(minutes: 2),
                start: start,
                length: const Duration(seconds: 4),
                onStart: (s) {
                  asked.add(s);
                  setState(() => start = s);
                },
                onTrim: (_, _) {},
              ),
            ),
          ),
        ),
      ),
    );
    await show();
    final strip = tester.getTopLeft(find.byType(Filmstrip));
    // A quick 100 px swipe left: 5 s at 20 px a second while the finger
    // moves, then more as it glides on.
    await tester.flingFrom(
      strip + const Offset(300, 28),
      const Offset(-100, 0),
      1000,
    );
    final letGo = start;
    await tester.pump(); // The glide starts with the next frame.
    await tester.pump(const Duration(milliseconds: 100));
    final early = start;
    await tester.pump(const Duration(milliseconds: 100));
    final later = start;
    expect(early, greaterThan(letGo));
    // Slower as it goes: the second step is shorter than the first.
    expect(later - early, lessThan(early - letGo));
    // A touch stops it where it is.
    final gesture = await tester.startGesture(strip + const Offset(200, 28));
    final stopped = start;
    await tester.pump(const Duration(milliseconds: 300));
    expect(start, stopped);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(asked, isNotEmpty);
  });

  testWidgets('new frames under the same file names are read afresh', (
    tester,
  ) async {
    // The screen writes each original's frames to the same files.
    const frames = ['/strip/frame-0.jpg', '/strip/frame-1.jpg'];
    Widget strip(List<String> f) => MaterialApp(
      home: Center(
        child: SizedBox(
          width: 400,
          child: Filmstrip(
            frames: f,
            original: const Duration(seconds: 20),
            start: Duration.zero,
            length: const Duration(seconds: 4),
            onStart: (_) {},
            onTrim: (_, _) {},
          ),
        ),
      ),
    );
    final cache = imageCache;
    final key = FileImage(File(frames.first));
    await tester.pumpWidget(strip(List.of(frames)));
    expect(cache.containsKey(key), isTrue);
    // The next original: its frames are a new list with the same names.
    await tester.pumpWidget(strip(const []));
    expect(cache.containsKey(key), isFalse);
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
