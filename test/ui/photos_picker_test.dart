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
    test('a heading per day, rows of four, no date last', () {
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
      expect((rows[1] as ItemRow).items, hasLength(4));
      expect((rows[2] as ItemRow).items.single.id, 'a4');
      expect((rows[5] as DayHeading).day, isNull);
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
    expect(find.text('Nov 1, 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('Video, Used'), findsOneWidget);
    expect(find.bySemanticsLabel('Video'), findsNWidgets(2));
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
