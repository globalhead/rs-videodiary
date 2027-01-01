import 'dart:async';

import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:rs_video_engine/rs_video_engine.dart';
import 'package:rs_videodiary/app.dart';
import 'package:rs_videodiary/data/library_store.dart';
import 'package:rs_videodiary/domain/app_settings.dart';
import 'package:rs_videodiary/domain/caption_font.dart';
import 'package:rs_videodiary/domain/clip.dart';
import 'package:rs_videodiary/domain/clip_look.dart';
import 'package:rs_videodiary/domain/local_date.dart';
import 'package:rs_videodiary/domain/movie.dart';
import 'package:rs_videodiary/domain/photo_effect.dart';
import 'package:rs_videodiary/ui/clips/cut_screen.dart';
import 'package:rs_videodiary/ui/clips/filmstrip.dart';
import 'package:rs_videodiary/ui/clips/framing.dart';
import 'package:rs_videodiary/ui/common/clip_tile.dart';
import 'package:rs_videodiary/ui/common/tool_panel.dart';
import 'package:rs_videodiary/ui/movie/movie_screen.dart';
import 'package:rs_videodiary/ui/overlay/caption_layout.dart';

import '../fake_video_player.dart';
import '../helpers.dart';

///
/// Screen tests: the home screen, making a movie, choosing clips for it,
/// and the movie's settings.
///
///
/// Scrolls the cutting screen's row of tools until [name] shows.
///
Future<void> showTool(WidgetTester tester, String name) async {
  final row = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
  );
  await tester.scrollUntilVisible(find.text(name), 80, scrollable: row);
  await tester.pump();
}

///
/// Records the haptics the app asks the phone for, by type.
///
List<String> recordHaptics(WidgetTester tester) {
  final log = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') {
      log.add(call.arguments as String);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return log;
}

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

  ///
  /// Pumps frames, letting real file work run between them, until [done]
  /// is true or about four seconds have passed. For screens with a
  /// spinner, which never settle.
  ///
  Future<void> waitFor(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 40 && !done(); i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await tester.pump(const Duration(milliseconds: 500));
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

  testWidgets('a clip is posted to the movies ticked', (tester) async {
    final t = await pump(
      tester,
      data: LibraryData(
        clips: clips,
        // Year is listed last, so it's first on the home screen.
        movies: [
          Movie(id: 'w', name: 'Winter', createdAt: DateTime(2026, 2)),
          Movie(
            id: 's',
            name: 'Spring',
            createdAt: DateTime(2026, 1),
            changedAt: DateTime(2026, 3),
          ),
          Movie(id: 'x', name: 'Unused', createdAt: DateTime(2026, 1, 2)),
          Movie(
            id: 'm',
            name: 'Year',
            createdAt: DateTime(2026),
            clipIds: const ['a', 'b', 'c'],
          ),
        ],
      ),
      files: true,
    );
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    // Video clips are marked as videos.
    expect(find.byIcon(Icons.videocam), findsNWidgets(3));
    expect(find.byIcon(Icons.photo_camera), findsNothing);
    await tester.longPress(
      find.bySemanticsLabel(RegExp('^1, (Video|Photo), Jan 1, 2026')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy to other movies'));
    await tester.pumpAndSettle();
    expect(find.text('Copy to which movies?'), findsOneWidget);
    // Last worked on first.
    final names = tester
        .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
        .map((c) => (c.title! as Text).data)
        .toList();
    expect(names, ['Spring', 'Winter', 'Unused']);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Winter'));
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Spring'));
    await tester.pump();
    await tester.tap(find.text('Copy to 2 movies'));
    await settleWithFiles(tester);
    await settleWithFiles(tester);
    expect(find.text('Copied to 2 movies'), findsOneWidget);
    for (final id in ['w', 's']) {
      final copy = t.controller.movieById(id)!.clipIds.single;
      expect(copy, isNot('a'));
      expect(t.controller.clipById(copy)!.caption, 'New year');
    }
    expect(t.controller.movieById('x')!.clipIds, isEmpty);
    expect(t.controller.movieById('m')!.clipIds, ['a', 'b', 'c']);
  });

  testWidgets('app settings show how much space the app takes up', (
    tester,
  ) async {
    await pump(
      tester,
      data: LibraryData(clips: clips, movies: const []),
    );
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    // The fake phone has 64 GB, 20 GB of it free.
    for (
      var i = 0;
      i < 10 && find.textContaining('20 GB').evaluate().isEmpty;
      i++
    ) {
      await settleWithFiles(tester);
    }
    expect(find.text('Storage'), findsOneWidget);
    expect(find.textContaining('20 GB free of 64 GB'), findsOneWidget);
  });

  testWidgets('a movie shows its clips, unnumbered, and its settings', (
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
    // No summary line above the clips.
    expect(find.textContaining('3 clips'), findsNothing);
    // The grid fills the screen from its top edge to its bottom one; the
    // bar and the buttons float over it.
    final screen = tester.getRect(find.byType(Scaffold).last);
    final grid = tester.getRect(find.byType(CustomScrollView).last);
    expect(grid.top, screen.top);
    expect(grid.bottom, screen.bottom);
    // Three clips fit between the bars, so they start below the top one.
    expect(
      tester.getTopLeft(find.byType(ClipTile).first).dy,
      greaterThan(screen.top + 60),
    );
    // No numbers on the tiles; VoiceOver still hears each clip's place.
    expect(find.text('1'), findsNothing);
    expect(find.text('3'), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'^3, ')), findsOneWidget);

    await tester.tap(find.byTooltip('Movie settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show dates'));
    await tester.pumpAndSettle();
    expect(t.controller.movieById('m')!.style.showDates, isFalse);
    await tester.tap(find.text('Top'));
    await tester.pumpAndSettle();
    expect(t.controller.movieById('m')!.style.position, CaptionPosition.top);
    // The speed slider says how long the movie is.
    final sheetList = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.textContaining('At normal speed the movie is'),
      200,
      scrollable: sheetList,
    );
    expect(find.textContaining('At normal speed the movie is'), findsOneWidget);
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
    await tester.ensureVisible(find.text('Pacifico'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pacifico'));
    await tester.pumpAndSettle();
    expect(t.controller.movieById('m')!.style.font, CaptionFont.pacifico);
  });

  testWidgets(
    'a grid too long for the screen opens at its end, under the bar',
    (tester) async {
      final many = [
        for (var i = 0; i < 30; i++) makeClip('x$i', LocalDate(2026, 1, i + 1)),
      ];
      await pump(
        tester,
        data: LibraryData(
          clips: many,
          movies: [
            Movie(
              id: 'm',
              name: 'Year',
              createdAt: DateTime(2026),
              clipIds: [for (final c in many) c.id],
            ),
          ],
        ),
      );
      await tester.tap(find.text('Year'));
      await tester.pumpAndSettle();
      // It opens on its newest clips, the tiles filling the top of the
      // screen, and the add tile clear of the buttons.
      final screen = tester.getRect(find.byType(Scaffold).last);
      final scroll = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView).last,
      );
      expect(scroll.controller!.offset, greaterThan(0));
      expect(find.byType(ClipTile).first, findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(ClipTile).first).dy,
        lessThan(screen.top + 1),
      );
      expect(find.text('Add clips'), findsOneWidget);
      expect(
        tester.getBottomLeft(find.text('Add clips')).dy,
        lessThan(tester.getTopLeft(find.text('Preview')).dy),
      );
    },
  );

  testWidgets('a cover can be chosen for the home screen', (tester) async {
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
          Movie(id: 'e', name: 'Empty', createdAt: DateTime(2025)),
        ],
      ),
    );
    Finder thumbnailOf(String id) =>
        find.byWidgetPredicate((w) => w is ClipThumbnail && w.clip.id == id);
    // The first clip shows until a cover is chosen; a movie without clips
    // shows its name, large, as well as below.
    expect(thumbnailOf('a'), findsOneWidget);
    expect(find.text('Empty'), findsNWidgets(2));

    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Movie settings'));
    await tester.pumpAndSettle();
    // The cover is the last setting.
    await tester.scrollUntilVisible(
      find.text('Choose'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('Choose'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a cover'), findsOneWidget);
    await tester.tap(thumbnailOf('c').last);
    await tester.pumpAndSettle();
    expect(find.text('Choose a cover'), findsNothing);
    expect(t.controller.movieById('m')!.coverClipId, 'c');

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(thumbnailOf('c'), findsOneWidget);
    expect(thumbnailOf('a'), findsNothing);
  });

  testWidgets('a movie can be duplicated, named "copy" to start', (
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
      files: true,
    );
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duplicate'));
    await tester.pumpAndSettle();
    expect(find.text('Duplicate movie'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Year copy'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Duplicate'));
    await waitFor(tester, () => t.controller.moviesNewestFirst.length == 2);
    await settleWithFiles(tester);
    expect(t.controller.moviesNewestFirst.map((m) => m.name), [
      'Year copy',
      'Year',
    ]);
    expect(t.controller.moviesNewestFirst.first.clipIds, hasLength(3));
    expect(find.text('Year copy'), findsOneWidget);
  });

  testWidgets('a movie card\'s menu renames, duplicates and deletes', (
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
      files: true,
    );
    Future<void> choose(String item) async {
      await tester.tap(find.byTooltip('More').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(item).last);
      await tester.pumpAndSettle();
    }

    // The settings open over the home screen.
    await choose('Movie settings');
    expect(find.byType(MovieScreen), findsNothing);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    await choose('Rename');
    await tester.enterText(find.byType(TextField), 'Winter');
    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();
    expect(t.controller.moviesNewestFirst.single.name, 'Winter');

    // The copy stays on the home screen, at the top.
    await choose('Duplicate');
    await tester.tap(find.widgetWithText(TextButton, 'Duplicate'));
    await waitFor(tester, () => t.controller.moviesNewestFirst.length == 2);
    await settleWithFiles(tester);
    expect(find.text('Winter copy'), findsOneWidget);
    expect(find.byType(MovieScreen), findsNothing);

    await choose('Delete movie');
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await settleWithFiles(tester);
    expect(t.controller.moviesNewestFirst.map((m) => m.name), ['Winter']);
  });

  testWidgets('with no other movie, copying says so and copies nothing', (
    tester,
  ) async {
    await pump(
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
    await tester.longPress(
      find.bySemanticsLabel(RegExp('^1, (Video|Photo), Jan 1, 2026')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy to other movies'));
    await tester.pumpAndSettle();
    expect(
      find.text('There are no other movies to copy this clip to yet.'),
      findsOneWidget,
    );
    final copy = tester.widget<FilledButton>(
      find.ancestor(of: find.text('Copy'), matching: find.byType(FilledButton)),
    );
    expect(copy.onPressed, isNull);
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
    final first = find.bySemanticsLabel(
      RegExp('^1, (Video|Photo), Jan 1, 2026'),
    );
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

  testWidgets('the menu shows while the finger is still down, and moving '
      'the finger turns the hold into a drag', (tester) async {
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
    final first = find.bySemanticsLabel(
      RegExp('^1, (Video|Photo), Jan 1, 2026'),
    );
    final second = find.bySemanticsLabel(RegExp('^2, '));
    // Where the tiles are, found before the menu covers them.
    final from = tester.getCenter(first);
    final step = (tester.getCenter(second) - from) / 4;
    final gesture = await tester.startGesture(from);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 300));
    // Not lifted yet, and the menu is already up.
    expect(find.text('Edit clip'), findsOneWidget);
    // Moving closes it and drags the clip onto the second place.
    for (var i = 0; i < 4; i++) {
      await gesture.moveBy(step);
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Edit clip'), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(t.controller.movieById('m')!.clipIds, ['b', 'a', 'c']);
    expect(find.text('Edit clip'), findsNothing);
  });

  testWidgets('select mode renders only the chosen clips', (tester) async {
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
            style: const MovieStyle(speed: 1.5),
          ),
        ],
      ),
      files: true,
    );
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    expect(find.text('Select clips'), findsOneWidget);
    expect(find.text('Add clips'), findsNothing);

    await tester.tap(find.bySemanticsLabel(RegExp('^1, ')));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel(RegExp('^3, ')));
    await tester.pump();
    expect(find.text('2 clips selected'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsNWidgets(2));

    await tester.tap(find.text('Render'));
    await tester.pumpAndSettle();
    // The quality is asked for first, starting at the movie's; the answer
    // is for this render only.
    expect(find.text('Render in which quality?'), findsOneWidget);
    await tester.tap(find.text('720p'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Render').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // Not at normal speed, so the render says so, and that the app must
    // stay open.
    expect(find.textContaining('At 1.5× speed'), findsOneWidget);
    expect(find.text("Keep the app open until it's done."), findsOneWidget);
    // Drawing the captions and rendering run outside the test's clock.
    for (var i = 0; i < 10 && t.engine.lastJob == null; i++) {
      await settleWithFiles(tester);
    }
    expect(t.engine.lastJob!.clips.map((c) => c.path.split('/').last), [
      'a.mov',
      'c.mov',
    ]);
    expect(t.engine.lastJob!.width, 1280);
    expect(t.controller.movieById('m')!.style.quality, MovieQuality.hd1080);
  });

  testWidgets('a failed render says why, in small print', (tester) async {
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
    t.engine.failRenders = 'AVFoundationErrorDomain -11800';
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Render'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Render').last);
    await tester.pump();
    for (
      var i = 0;
      i < 10 &&
          find
              .text('Error code: AVFoundationErrorDomain -11800')
              .evaluate()
              .isEmpty;
      i++
    ) {
      await settleWithFiles(tester);
    }
    expect(
      find.text("The movie couldn't be rendered. Please try again."),
      findsOneWidget,
    );
    expect(
      find.text('Error code: AVFoundationErrorDomain -11800'),
      findsOneWidget,
    );
  });

  testWidgets('swiping across tiles selects them all', (tester) async {
    await pump(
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
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    final first = tester.getCenter(find.bySemanticsLabel(RegExp('^1, ')));
    final last = tester.getCenter(find.bySemanticsLabel(RegExp('^3, ')));
    final gesture = await tester.startGesture(first);
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveTo(last);
    await gesture.up();
    await tester.pump();
    expect(find.text('3 clips selected'), findsOneWidget);
    expect(find.text('Deselect all'), findsOneWidget);
    await tester.tap(find.text('Deselect all'));
    await tester.pump();
    expect(find.text('Select clips'), findsOneWidget);
    await tester.tap(find.text('Cancel Selecting'));
    await tester.pumpAndSettle();
    expect(find.text('Year'), findsOneWidget);
    expect(find.text('Add clips'), findsOneWidget);
  });

  testWidgets('a held clip opens in the editor and saves its changes', (
    tester,
  ) async {
    final t = await pump(
      tester,
      data: LibraryData(
        clips: [
          makeClip(
            'p',
            const LocalDate(2026, 1, 1),
            caption: 'Snow',
            seconds: 2,
            source: ClipSource.photo,
          ),
        ],
        movies: [
          Movie(
            id: 'm',
            name: 'Year',
            createdAt: DateTime(2026),
            clipIds: const ['p'],
          ),
        ],
      ),
      files: true,
    );
    t.engine.written[t.controller.videoPath(
      t.controller.clipById('p')!,
    )] = const MediaInfo(
      duration: Duration(seconds: 2),
      width: 1920,
      height: 1080,
      hasAudio: false,
    );
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    // A photo clip is marked as a photo.
    expect(find.byIcon(Icons.photo_camera), findsOneWidget);
    await tester.longPress(
      find.bySemanticsLabel(RegExp('^1, Photo, Jan 1, 2026')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit clip'));
    // A spinner shows while the clip's source is found, so wait for the
    // editor rather than for everything to settle.
    await waitFor(tester, () => find.byType(CutScreen).evaluate().isNotEmpty);
    expect(find.byType(CutScreen), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(find.text('2 s'), findsOneWidget);
    expect(t.engine.calls, contains('stillFrame'));

    // Each control opens from the tools under the picture, which stays in
    // view; Done keeps the change and Cancel puts it back.
    // The control cards slide in and out.
    const slide = Duration(milliseconds: 400);
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text).last);
      await tester.pump();
      await tester.tap(find.text(text).last);
      await tester.pump();
      await tester.pump(slide);
    }

    Future<void> done() async {
      await tester.tap(find.byTooltip('Done'));
      await tester.pump();
      await tester.pump(slide);
    }

    expect(find.byType(FramedPicture), findsOneWidget);
    await tap('Text');
    expect(find.text('Snow'), findsOneWidget);
    expect(find.byType(FramedPicture), findsOneWidget);
    await done();
    await tap('Text style');
    await tap('Inter');
    expect(find.text("Use the movie's"), findsOneWidget);
    await done();
    // Flipping and then cancelling leaves the picture as it was.
    await tap('Picture');
    await tap('Flip');
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pump();
    await tester.pump(slide);
    await tap('Picture');
    // Turned on its side, the picture is tall; filled, it can be dragged
    // up to show its lower part.
    await tap('Rotate');
    await tap('Fill frame');
    expect(find.text('Enlarge'), findsOneWidget);
    await done();
    // Light and colour: lower the saturation and add a vignette.
    await showTool(tester, 'Saturation');
    await tap('Saturation');
    await tester.drag(find.byType(Slider), const Offset(-60, 0));
    await tester.pump();
    await done();
    await showTool(tester, 'Vignette');
    await tap('Vignette');
    await tester.drag(find.byType(Slider), const Offset(60, 0));
    await tester.pump();
    await done();
    // A photo can be given an effect.
    await showTool(tester, 'Effect');
    await tap('Effect');
    await tap('Bounce intro');
    await done();
    await tester.drag(find.byType(FramingGestures), const Offset(0, -40));
    await tester.pump();
    final haptics = recordHaptics(tester);
    await tester.tap(find.text('Save changes'));
    await waitFor(tester, () => find.byType(CutScreen).evaluate().isEmpty);
    final edited = t.controller.clipById('p')!;
    expect(edited.look.quarterTurns, 1);
    expect(edited.look.flipped, isFalse);
    expect(edited.look.fill, isTrue);
    expect(edited.look.panY, greaterThan(0));
    expect(t.engine.calls.any((c) => c.contains(' crop ')), isTrue);
    expect(edited.look.saturation, lessThan(0));
    expect(edited.look.vignette, greaterThan(0));
    expect(t.engine.calls.any((c) => c.contains(' vignette ')), isTrue);
    expect(edited.look.effect, PhotoEffect.bounceIn);
    expect(t.engine.calls.any((c) => c.contains('effect bounceIn')), isTrue);
    expect(edited.text.font, CaptionFont.inter);
    expect(edited.caption, 'Snow');
    expect(edited.fileName, isNot('p.mov'));
    expect(find.byType(CutScreen), findsNothing);
    // Saving the edit taps the success haptic.
    expect(haptics, ['HapticFeedbackType.successNotification']);
  });

  testWidgets('any of several picked originals can be skipped', (tester) async {
    final t = await pump(
      tester,
      data: LibraryData(
        movies: [Movie(id: 'm', name: 'Year', createdAt: DateTime(2026))],
      ),
      files: true,
    );
    CutItem photo(String name) => CutItem(
      PickedMedia(path: '/nowhere/$name.jpg', kind: MediaKind.photo),
      ClipSource.photo,
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => CutScreen(
            items: [photo('first'), photo('second'), photo('third')],
            movieId: 'm',
          ),
        ),
      ),
    );
    final haptics = recordHaptics(tester);
    await waitFor(tester, () => find.text('Skip').evaluate().isNotEmpty);
    expect(find.text('Clip 1 of 3'), findsOneWidget);
    // Skipping the first goes on to the second, which is saved.
    await tester.tap(find.text('Skip'));
    await waitFor(tester, () => find.text('Clip 2 of 3').evaluate().isNotEmpty);
    await tester.tap(find.text('Save, next clip'));
    await waitFor(tester, () => find.text('Clip 3 of 3').evaluate().isNotEmpty);
    // The last can be skipped too, which finishes.
    expect(find.text('Skip'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await waitFor(tester, () => find.byType(CutScreen).evaluate().isEmpty);
    expect(t.controller.movieById('m')!.clipIds, hasLength(1));
    // The one clip cut played the cut sound once; skipping plays nothing.
    expect(
      t.engine.calls.where(
        (c) => c == 'playSound assets/sounds/cut.wav as media',
      ),
      hasLength(1),
    );
    // And tapped the success haptic once.
    expect(haptics, ['HapticFeedbackType.successNotification']);
  });

  testWidgets('a Live Photo can be cut as its still, with an effect', (
    tester,
  ) async {
    FakeVideoPlayer.install();
    final t = await pump(
      tester,
      data: LibraryData(
        movies: [Movie(id: 'm', name: 'Year', createdAt: DateTime(2026))],
      ),
      files: true,
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const CutScreen(
            items: [
              CutItem(
                PickedMedia(
                  path: '/nowhere/live.mov',
                  kind: MediaKind.video,
                  stillPath: '/nowhere/live.jpg',
                ),
                ClipSource.video,
              ),
            ],
            movieId: 'm',
          ),
        ),
      ),
    );
    await waitFor(tester, () => find.text('Photo').evaluate().isNotEmpty);
    // As a video it has no effects; as a photo it does.
    await waitFor(tester, () => find.text('Save clip').evaluate().isNotEmpty);
    // The Effect tool is greyed out for a video.
    Finder effectTool() =>
        find.ancestor(of: find.text('Effect'), matching: find.byType(InkWell));
    await showTool(tester, 'Effect');
    expect(tester.widget<InkWell>(effectTool()).onTap, isNull);
    await tester.tap(find.text('Photo'));
    await waitFor(tester, () => find.text('Save clip').evaluate().isNotEmpty);
    await showTool(tester, 'Effect');
    expect(tester.widget<InkWell>(effectTool()).onTap, isNotNull);
    await tester.tap(find.text('Effect'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // The card has many effects, so Bounce intro may be further down.
    await tester.ensureVisible(find.text('Bounce intro'));
    await tester.pump();
    await tester.tap(find.text('Bounce intro'));
    await tester.pump();
    await tester.tap(find.byTooltip('Done'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Save clip'));
    await waitFor(tester, () => find.byType(CutScreen).evaluate().isEmpty);
    final clip = t.controller.clipById(
      t.controller.movieById('m')!.clipIds.single,
    )!;
    expect(clip.source, ClipSource.photo);
    expect(clip.live, isTrue);
    expect(clip.look.effect, PhotoEffect.bounceIn);
  });

  testWidgets('a new clip starts with the last cut clip\'s text style', (
    tester,
  ) async {
    final t = await pump(
      tester,
      data: LibraryData(
        movies: [Movie(id: 'm', name: 'Year', createdAt: DateTime(2026))],
      ),
      files: true,
    );
    const last = ClipText(
      font: CaptionFont.inter,
      size: CaptionSize.large,
      position: CaptionPosition.top,
    );
    await t.controller.setSettings(const AppSettings(lastText: last));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const CutScreen(
            items: [
              CutItem(
                PickedMedia(path: '/nowhere/p.jpg', kind: MediaKind.photo),
                ClipSource.photo,
              ),
            ],
            movieId: 'm',
          ),
        ),
      ),
    );
    await waitFor(tester, () => find.text('Save clip').evaluate().isNotEmpty);
    await tester.tap(find.text('Save clip'));
    await waitFor(tester, () => find.byType(CutScreen).evaluate().isEmpty);
    final clip = t.controller.clipById(
      t.controller.movieById('m')!.clipIds.single,
    )!;
    expect(clip.text, last);
    expect(t.controller.settings.lastText, last);
  });

  testWidgets('dragging the strip seeks only to the latest frame', (
    tester,
  ) async {
    final player = FakeVideoPlayer.install();
    await pump(
      tester,
      data: LibraryData(
        movies: [Movie(id: 'm', name: 'Year', createdAt: DateTime(2026))],
      ),
      files: true,
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const CutScreen(
            items: [
              CutItem(
                PickedMedia(path: '/nowhere/v.mov', kind: MediaKind.video),
                ClipSource.video,
              ),
            ],
            movieId: 'm',
          ),
        ),
      ),
    );
    await waitFor(tester, () => find.byType(Filmstrip).evaluate().isNotEmpty);
    // The player takes its time finding frames while the finger moves on.
    player
      ..seeks.clear()
      ..holdSeeks = Completer<void>();
    final strip = tester.getRect(find.byType(Filmstrip));
    final gesture = await tester.startGesture(strip.center.translate(60, 0));
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(const Offset(-6, 0));
      await tester.pump(const Duration(milliseconds: 8));
    }
    await gesture.up();
    // One seek started; the moves after it only changed what comes next.
    expect(player.seeks, hasLength(1));
    player.holdSeeks!.complete();
    player.holdSeeks = null;
    await tester.pump();
    await tester.pump();
    // Then straight to where the finger left the strip.
    expect(player.seeks, hasLength(2));
    final shown = tester.widget<Filmstrip>(find.byType(Filmstrip)).start;
    expect(player.seeks.last, shown);
    await tester.pumpAndSettle();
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
    await tester.longPress(
      find.bySemanticsLabel(RegExp('^1, (Video|Photo), Jan 1, 2026')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete clip'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this clip?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await settleWithFiles(tester);
    expect(t.controller.movieById('m')!.clipIds, ['b']);
    expect(t.controller.clipById('a'), isNull);
  });

  testWidgets('a tapped clip shows its date large above it', (tester) async {
    await pump(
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
    await tester.tap(
      find.bySemanticsLabel(RegExp('^1, (Video|Photo), Jan 1, 2026')),
    );
    await tester.pumpAndSettle();
    final date = find.text('Jan 1, 2026');
    expect(date, findsWidgets);
    expect(tester.widget<Text>(date.first).style!.fontSize, 44);
  });

  testWidgets('the preview opens each movie setting from its own tool', (
    tester,
  ) async {
    FakeVideoPlayer.install();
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
    await tester.tap(find.text('Preview'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // It opens paused; the beat below needs it playing.
    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // The settings row, the last of the rows that scroll sideways (the
    // clips' thumbnails come first).
    final row = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
        )
        .last;
    // Size opens its card; a choice applies at once and Done keeps it.
    await tester.tap(find.text('Size'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ToolCard), findsOneWidget);
    await tester.tap(find.text('Large'));
    await tester.pump();
    expect(t.controller.movieById('m')!.style.size, CaptionSize.large);
    await tester.tap(find.byTooltip('Done'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ToolCard), findsNothing);
    expect(t.controller.movieById('m')!.style.size, CaptionSize.large);
    // Orientation's change is put back by Cancel.
    await tester.scrollUntilVisible(
      find.text('Orientation'),
      80,
      scrollable: row,
    );
    await tester.tap(find.text('Orientation'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Portrait'));
    await tester.pump();
    expect(
      t.controller.movieById('m')!.style.orientation,
      MovieOrientation.portrait,
    );
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      t.controller.movieById('m')!.style.orientation,
      MovieOrientation.landscape,
    );
    // Changing the shape laid the movie out again for the player, and
    // putting it back did too.
    expect(
      [for (final j in t.engine.previewJobs) j.width > j.height],
      [true, false, true],
    );
    // A beat chosen in its card is laid into the movie the player plays,
    // as the render lays it, and plays on from the same moment.
    await tester.scrollUntilVisible(find.text('Beat'), 80, scrollable: row);
    await tester.tap(find.text('Beat'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    t.engine.calls.clear();
    t.engine.previewAt = 12;
    await tester.tap(find.text('1½ s'));
    await tester.pump();
    await tester.pump();
    final beat = t.engine.previewJobs.last;
    expect(beat.beatEvery, 1.5);
    expect(beat.beatHits.map((h) => h.asset), [
      'assets/sounds/beat_heartLub.wav',
      'assets/sounds/beat_heartDub.wav',
    ]);
    expect(beat.clips.every((c) => c.overlayPath == null), isTrue);
    expect(
      t.engine.calls,
      containsAllInOrder(['openPreview 12.0', 'playPreview']),
    );
    // A new sound is laid in too.
    await tester.ensureVisible(find.text('Techno'));
    await tester.pump();
    await tester.tap(find.text('Techno'));
    await tester.pump();
    await tester.pump();
    expect(
      t.engine.previewJobs.last.beatHits.map((h) => h.asset),
      contains('assets/sounds/beat_technoKick.wav'),
    );
    expect(t.controller.movieById('m')!.style.beatSound, BeatSound.techno);
    await tester.tap(find.byTooltip('Done'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // Leaving the preview stops it.
    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(CaptionOverlay), findsNothing);
    expect(t.engine.calls, contains('closePreview'));
  });

  testWidgets('the preview follows the clips as the player plays them', (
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
            clipIds: const ['a', 'b'],
          ),
        ],
      ),
      files: true,
    );
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preview'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    String showing() =>
        tester.widget<CaptionOverlay>(find.byType(CaptionOverlay)).clip.id;
    // A row of the clips' thumbnails shows where the preview is: the one
    // playing full, the ones still to come dimmed.
    double seen(int i) =>
        tester.widget<Opacity>(find.byKey(ValueKey('timeline-$i'))).opacity;
    // The whole movie is loaded into one player, laid out as the render
    // lays it, and opens paused at its start.
    final job = t.engine.previewJobs.single;
    expect(job.clips.map((c) => c.path.split('/').last), [
      for (final c in clips.where((c) => ['a', 'b'].contains(c.id)))
        t.controller.videoPath(c).split('/').last,
    ]);
    expect(find.byKey(const ValueKey('preview-view')), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(seen(0), 1);
    expect(seen(1), lessThan(1));
    expect(showing(), 'a');
    expect(find.byTooltip('Play'), findsOneWidget);
    // Played, from the start.
    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    expect(find.byTooltip('Pause'), findsOneWidget);
    expect(
      t.engine.calls,
      containsAllInOrder(['seekPreview 0.0', 'playPreview']),
    );
    // The player says when the next clip starts; its caption and
    // thumbnail follow.
    t.engine.previewSays.add(const PreviewEvent(clip: 1));
    await tester.pump();
    expect(showing(), 'b');
    expect(seen(1), 1);
    // At the end, it offers to play again.
    t.engine.previewSays.add(const PreviewEvent());
    await tester.pump();
    expect(find.byTooltip('Play'), findsOneWidget);
    // A tapped thumbnail plays from that clip's start.
    await tester.tap(find.byKey(const ValueKey('timeline-1')));
    await tester.pump();
    expect(
      t.engine.calls,
      containsAllInOrder(['seekPreview 30.0', 'playPreview']),
    );
    expect(showing(), 'b');
    expect(find.byTooltip('Pause'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('the preview fills the screen while held sideways', (
    tester,
  ) async {
    FakeVideoPlayer.install();
    final orientations = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          orientations.add(call.arguments);
        }
        return null;
      },
    );
    await pump(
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
    await tester.tap(find.text('Preview'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // The preview may turn sideways, though the rest of the app can't.
    expect(orientations.last, [
      'DeviceOrientation.portraitUp',
      'DeviceOrientation.landscapeLeft',
      'DeviceOrientation.landscapeRight',
    ]);
    final close = find.byTooltip('Close');
    expect(close, findsOneWidget);
    // Sideways: only the movie, filling the screen.
    tester.view.physicalSize = const Size(2556, 1179);
    await tester.pump();
    expect(close, findsNothing);
    expect(find.text('Size'), findsNothing);
    expect(find.byType(CaptionOverlay), findsOneWidget);
    // Upright again: the preview as it was.
    tester.view.physicalSize = const Size(1179, 2556);
    await tester.pump();
    expect(close, findsOneWidget);
    expect(find.text('Size'), findsOneWidget);
    // Leaving the preview puts the app upright again.
    await tester.tap(close);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(orientations.last, ['DeviceOrientation.portraitUp']);
  });

  testWidgets('selected clips can be deleted after asking', (tester) async {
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
      files: true,
    );
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    // Greyed out until a clip is chosen.
    final delete = find.byTooltip('Delete selected clips');
    Finder button() =>
        find.descendant(of: delete, matching: find.byType(TextButton));
    expect(tester.widget<TextButton>(button()).onPressed, isNull);
    await tester.tap(find.bySemanticsLabel(RegExp('^1, ')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.bySemanticsLabel(RegExp('^3, ')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('2 clips selected'), findsOneWidget);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.text('Delete 2 clips?'), findsOneWidget);
    // Cancel keeps them.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(t.controller.movieById('m')!.clipIds, ['a', 'b', 'c']);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await settleWithFiles(tester);
    expect(t.controller.movieById('m')!.clipIds, ['b']);
    expect(t.controller.clipById('a'), isNull);
    expect(t.controller.clipById('c'), isNull);
    // Select mode ends.
    await tester.pumpAndSettle();
    expect(find.text('Cancel Selecting'), findsNothing);
    expect(find.text('Select'), findsOneWidget);
  });
}
