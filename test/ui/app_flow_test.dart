import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:rs_videodiary/app.dart';
import 'package:rs_videodiary/data/library_store.dart';
import 'package:rs_videodiary/domain/caption_font.dart';
import 'package:rs_videodiary/domain/local_date.dart';
import 'package:rs_videodiary/domain/movie.dart';
import 'package:rs_videodiary/ui/movie/movie_screen.dart';

import '../helpers.dart';

///
/// Screen tests: the home screen, making a movie, choosing clips for it,
/// and the movie's settings.
///
void main() {
  setUpAll(() async {
    await initializeDateFormatting();
  });

  ///
  /// Shows the app on a phone-sized screen with [data] loaded.
  ///
  Future<TestSetup> pump(
    WidgetTester tester, {
    LibraryData data = LibraryData.empty,
    bool files = false,
  }) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final t = (await tester.runAsync(
      () => makeController(data: data, files: files),
    ))!;
    await tester.pumpWidget(VideoDiaryApp(controller: t.controller));
    await tester.pumpAndSettle();
    return t;
  }

  ///
  /// Lets the screens settle while real file work (copying, deleting) runs.
  ///
  Future<void> settleWithFiles(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    }
    await tester.pumpAndSettle();
  }

  final clips = [
    makeClip('a', const LocalDate(2026, 1, 1), caption: 'New year'),
    makeClip('b', const LocalDate(2026, 2, 1)),
    makeClip('c', const LocalDate(2026, 3, 1)),
  ];

  testWidgets('a fresh install shows the empty home screen', (tester) async {
    await pump(tester);
    expect(find.textContaining('No movies yet'), findsOneWidget);
    expect(find.text('New movie'), findsOneWidget);
  });

  testWidgets('making a movie names it and opens it', (tester) async {
    final t = await pump(tester);
    await tester.tap(find.text('New movie'));
    await tester.pumpAndSettle();
    expect(find.text('Name your movie'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Winter');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.byType(MovieScreen), findsOneWidget);
    expect(find.text('Winter'), findsOneWidget);
    expect(find.textContaining('No clips yet'), findsOneWidget);
    expect(t.controller.moviesNewestFirst.single.name, 'Winter');
  });

  testWidgets('a clip is copied into another movie', (tester) async {
    final t = await pump(
      tester,
      data: LibraryData(
        clips: clips,
        movies: [
          Movie(
            id: 'm',
            name: 'Year',
            createdAt: DateTime(2026),
            clipIds: const ['a', 'b', 'c'],
          ),
          Movie(id: 'w', name: 'Winter', createdAt: DateTime(2026, 2)),
        ],
      ),
      files: true,
    );
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    await tester.longPress(find.bySemanticsLabel(RegExp('^1, Jan 1, 2026')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy to another movie'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Winter').last);
    await settleWithFiles(tester);
    expect(find.text('Copied to Winter'), findsOneWidget);
    final copy = t.controller.movieById('w')!.clipIds.single;
    expect(copy, isNot('a'));
    expect(t.controller.clipById(copy)!.caption, 'New year');
    expect(t.controller.movieById('m')!.clipIds, ['a', 'b', 'c']);
  });

  testWidgets('a movie shows its clips numbered, and its settings', (
    tester,
  ) async {
    final t = await pump(
      tester,
      data: LibraryData(
        clips: clips,
        movies: [
          Movie(
            id: 'm',
            name: 'Year',
            createdAt: DateTime(2026),
            clipIds: const ['a', 'b', 'c'],
          ),
        ],
      ),
    );
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    expect(find.textContaining('3 clips · 0:03'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.byTooltip('Movie settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show dates'));
    await tester.pumpAndSettle();
    expect(t.controller.movieById('m')!.style.showDates, isFalse);
    await tester.tap(find.text('Top'));
    await tester.pumpAndSettle();
    expect(t.controller.movieById('m')!.style.position, CaptionPosition.top);
    // No clip is 4K, so 4K can't be picked.
    final sheet = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.textContaining('4K is offered'),
      200,
      scrollable: sheet,
    );
    expect(find.textContaining('4K is offered'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Pacifico'),
      200,
      scrollable: sheet,
    );
    await tester.tap(find.text('Pacifico'));
    await tester.pumpAndSettle();
    expect(t.controller.movieById('m')!.style.font, CaptionFont.pacifico);
  });

  testWidgets('holding a clip turns its sound off and on', (tester) async {
    final t = await pump(
      tester,
      data: LibraryData(
        clips: clips,
        movies: [
          Movie(
            id: 'm',
            name: 'Year',
            createdAt: DateTime(2026),
            clipIds: const ['a', 'b'],
          ),
        ],
      ),
    );
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    final first = find.bySemanticsLabel(RegExp('^1, Jan 1, 2026'));
    await tester.longPress(first);
    await tester.pumpAndSettle();
    expect(find.text('Edit clip'), findsOneWidget);
    await tester.tap(find.text('Sound'));
    await tester.pumpAndSettle();
    expect(t.controller.clipById('a')!.sound, isFalse);
    expect(t.controller.clipById('b')!.sound, isTrue);
    expect(find.bySemanticsLabel(RegExp('Sound off')), findsOneWidget);
    expect(find.byIcon(Icons.volume_off), findsOneWidget);

    await tester.longPress(first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sound'));
    await tester.pumpAndSettle();
    expect(t.controller.clipById('a')!.sound, isTrue);
  });

  testWidgets('deleting a clip asks first', (tester) async {
    final t = await pump(
      tester,
      data: LibraryData(
        clips: clips,
        movies: [
          Movie(
            id: 'm',
            name: 'Year',
            createdAt: DateTime(2026),
            clipIds: const ['a', 'b'],
          ),
        ],
      ),
      files: true,
    );
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    await tester.longPress(find.bySemanticsLabel(RegExp('^1, Jan 1, 2026')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete clip'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this clip?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await settleWithFiles(tester);
    expect(t.controller.movieById('m')!.clipIds, ['b']);
    expect(t.controller.clipById('a'), isNull);
  });
}
