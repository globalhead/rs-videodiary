import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:rs_video_engine/rs_video_engine.dart';
import 'package:rs_videodiary/app.dart';
import 'package:rs_videodiary/data/library_store.dart';
import 'package:rs_videodiary/domain/local_date.dart';
import 'package:rs_videodiary/domain/movie.dart';
import 'package:rs_videodiary/ui/clips/photos_picker_screen.dart';
import 'package:rs_videodiary/ui/clips/picker_rows.dart';

import '../helpers.dart';

///
/// The app's own Photos picker: days, rows, marks for originals the movie
/// already uses, the picked order, and what it shows without access.
///
void main() {
  setUpAll(() async {
    await initializeDateFormatting();
  });

  Original video(String id, DateTime? takenAt) => Original(
    id: id,
    kind: OriginalKind.video,
    takenAt: takenAt,
    duration: const Duration(seconds: 12),
  );

  group('pickerRows', () {
    test('a heading per day, rows of three, no date last', () {
      final rows = pickerRows([
        for (var i = 0; i < 5; i++) video('a$i', DateTime(2026, 12, 4, 20 - i)),
        video('b', DateTime(2026, 12, 3, 9)),
        video('c', null),
      ]);
      expect(rows.map((r) => r.runtimeType.toString()), [
        'DayHeading',
        'ItemRow',
        'ItemRow',
        'DayHeading',
        'ItemRow',
        'DayHeading',
        'ItemRow',
      ]);
      expect((rows[0] as DayHeading).day, const LocalDate(2026, 12, 4));
      expect((rows[1] as ItemRow).items, hasLength(3));
      expect((rows[2] as ItemRow).items.map((o) => o.id), ['a3', 'a4']);
      expect((rows[5] as DayHeading).day, isNull);
    });

    test('a heading has a fixed height, a row is one tile high', () {
      expect(pickerRowExtent(const DayHeading(null), 400), pickerHeadingExtent);
      expect(pickerRowExtent(const ItemRow([]), 300), 100);
    });

    final rows = pickerRows([
      video('d5', DateTime(2026, 12, 5, 9)),
      for (var i = 0; i < 5; i++) video('d4-$i', DateTime(2026, 12, 4, 20 - i)),
      video('d2', DateTime(2026, 12, 2, 9)),
    ]);

    test('ends at the row with the movie\'s latest original', () {
      expect(
        rowToEndAt(
          rows,
          day: const LocalDate(2026, 12, 4),
          originalIds: {'d4-4', 'gone'},
        ),
        4,
      );
    });

    test('without a listed original, ends at the last row of that day', () {
      expect(rowToEndAt(rows, day: const LocalDate(2026, 12, 4)), 4);
      expect(rowToEndAt(rows, day: const LocalDate(2026, 12, 3)), 4);
      expect(rowToEndAt(rows, day: const LocalDate(2026, 12, 6)), isNull);
      expect(rowToEndAt(rows, day: const LocalDate(2026, 1, 1)), 6);
    });
  });

  ///
  /// Opens the picker for movie "m", which already has a clip cut from
  /// the original "used".
  ///
  Future<TestSetup> open(
    WidgetTester tester, {
    PhotosAccess access = PhotosAccess.full,
    PhotosAccess accessAfterAsking = PhotosAccess.full,
    List<Original> newer = const [],
  }) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final t = (await tester.runAsync(
      () => makeController(
        data: LibraryData(
          clips: [
            makeClip('c', const LocalDate(2026, 12, 3), originalId: 'used'),
          ],
          movies: [
            Movie(
              id: 'm',
              name: 'Year',
              createdAt: DateTime(2026),
              clipIds: const ['c'],
            ),
          ],
        ),
      ),
    ))!;
    t.engine
      ..access = access
      ..accessAfterAsking = accessAfterAsking
      ..originals = [
        ...newer,
        video('new', DateTime(2026, 12, 4, 10)),
        video('used', DateTime(2026, 12, 3, 10)),
        video('old', DateTime(2026, 11, 1, 10)),
      ];
    await tester.pumpWidget(VideoDiaryApp(controller: t.controller));
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const PhotosPickerScreen(movieId: 'm'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return t;
  }

  testWidgets('groups by day and greys out what the movie uses', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Nov 1, 2026'), findsOneWidget); // The heading only.
    // Tiles show no day on screen, only to VoiceOver; the used one is only
    // greyed, not labelled.
    expect(find.bySemanticsLabel('Video, Dec 3, 2026, Used'), findsOneWidget);
    expect(find.bySemanticsLabel('Video, Dec 4, 2026'), findsOneWidget);
    expect(find.text('Dec 4, 2026'), findsNothing);
    expect(find.text('Used'), findsNothing);
    expect(find.text('Choose videos or photos'), findsOneWidget);
  });

  testWidgets('used originals can be picked again, in tapping order', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('original-used')));
    await tester.tap(find.byKey(const ValueKey('original-old')));
    await tester.pump();
    expect(find.text('Cut 2 clips'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    // Tapping again takes it out, and the numbers close up.
    await tester.tap(find.byKey(const ValueKey('original-used')));
    await tester.pump();
    expect(find.text('Cut 1 clip'), findsOneWidget);
    expect(find.text('2'), findsNothing);
  });

  testWidgets('opens with the movie\'s latest original at the bottom', (
    tester,
  ) async {
    await open(
      tester,
      newer: [
        for (var i = 0; i < 60; i++)
          video('n$i', DateTime(2026, 12, 4, 23, 59 - i)),
      ],
    );
    final list = tester.getRect(find.byType(ListView));
    final used = tester.getRect(find.byKey(const ValueKey('original-used')));
    expect(used.bottom, closeTo(list.bottom, 1));
    expect(find.byKey(const ValueKey('original-n0')), findsNothing);
  });

  testWidgets('browses albums and keeps what was picked', (tester) async {
    final t = await open(tester);
    t.engine
      ..albums = const [
        Album(
          id: 'fav',
          title: 'Favorites',
          count: 1,
          coverId: 'old',
          own: false,
        ),
        Album(id: 'trip', title: 'Trip', count: 2, coverId: 'new', own: true),
      ]
      ..albumItems = {
        'trip': [
          video('new', DateTime(2026, 12, 4, 10)),
          video('used', DateTime(2026, 12, 3, 10)),
        ],
      };
    await tester.tap(find.byKey(const ValueKey('original-old')));
    await tester.tap(find.text('Albums'));
    await tester.pumpAndSettle();
    expect(find.text('Collections'), findsOneWidget);
    expect(find.text('My albums'), findsOneWidget);
    expect(find.text('1 item'), findsOneWidget);
    expect(find.text('2 items'), findsOneWidget);

    await tester.tap(find.text('Trip'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('original-new')), findsOneWidget);
    expect(find.byKey(const ValueKey('original-old')), findsNothing);
    expect(find.bySemanticsLabel('Video, Dec 3, 2026, Used'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('original-new')));
    await tester.pump();
    expect(find.text('Cut 2 clips'), findsOneWidget);

    // Back closes the album, not the picker.
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Trip'), findsOneWidget);
    expect(find.byType(PhotosPickerScreen), findsOneWidget);
    await tester.tap(find.text('Days'));
    await tester.pumpAndSettle();
    expect(find.text('Cut 2 clips'), findsOneWidget);
  });

  testWidgets('opens on the album the last pick was cut from', (tester) async {
    final t = await open(tester);
    t.engine
      ..albums = const [
        Album(id: 'trip', title: 'Trip', count: 1, coverId: 'new', own: true),
      ]
      ..albumItems = {
        'trip': [video('new', DateTime(2026, 12, 4, 10))],
      };
    // Copying the pick does real file work, and the cutting screen
    // never settles, so this pumps until [done].
    Future<void> waitFor(bool Function() done) async {
      for (var i = 0; i < 40 && !done(); i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
      }
    }

    Future<void> reopen() async {
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.popUntil((r) => r.isFirst);
      // The fake pick can't really be cut; its note would cover the
      // button next time.
      tester
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
          .removeCurrentSnackBar();
      await tester.pumpAndSettle();
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => const PhotosPickerScreen(movieId: 'm'),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    // Cut from the album: the picker opens on it next time.
    await tester.tap(find.text('Albums'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trip'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('original-new')));
    await tester.pump();
    await tester.tap(find.text('Cut 1 clip'));
    await waitFor(() => t.controller.settings.pickAlbumId == 'trip');
    expect(t.controller.settings.pickAlbumId, 'trip');
    await reopen();
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(find.byKey(const ValueKey('original-new')), findsOneWidget);
    expect(find.byKey(const ValueKey('original-old')), findsNothing);

    // Cut from the days: it opens on the days again.
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Days'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('original-new')));
    await tester.pump();
    await tester.tap(find.text('Cut 1 clip'));
    await waitFor(() => t.controller.settings.pickAlbumId == null);
    expect(t.controller.settings.pickAlbumId, isNull);
    await reopen();
    expect(find.text('Today'), findsOneWidget);

    // An album that's gone falls back to the days.
    await t.controller.setSettings(t.controller.settings.withPickAlbum('gone'));
    await reopen();
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('asks for access the first time', (tester) async {
    final t = await open(tester, access: PhotosAccess.notDetermined);
    expect(t.engine.calls, contains('requestPhotosAccess'));
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('with some photos shared, offers to share more', (tester) async {
    final t = await open(tester, access: PhotosAccess.limited);
    expect(find.text('The app sees only the photos you chose.'), findsOne);
    await tester.tap(find.text('Choose more'));
    await tester.pumpAndSettle();
    expect(t.engine.calls, contains('choosePhotos'));
  });

  testWidgets('without access, explains and offers Settings', (tester) async {
    final t = await open(
      tester,
      access: PhotosAccess.notDetermined,
      accessAfterAsking: PhotosAccess.denied,
    );
    expect(find.text('Allow access to Photos'), findsOneWidget);
    expect(find.text('Pick without access'), findsOneWidget);
    await tester.tap(find.text('Open Settings'));
    await tester.pump();
    expect(t.engine.calls, contains('openSettings'));
  });
}
