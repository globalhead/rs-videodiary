import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rs_video_engine/rs_video_engine.dart';
import 'package:rs_videodiary/data/library_store.dart';
import 'package:rs_videodiary/domain/clip.dart';
import 'package:rs_videodiary/domain/local_date.dart';
import 'package:rs_videodiary/domain/movie.dart';
import 'package:rs_videodiary/state/library_controller.dart';

import '../helpers.dart';

const _video = PickedMedia(
  path: '/tmp/original.mov',
  kind: MediaKind.video,
  originalId: 'photos-1',
);
const _photo = PickedMedia(path: '/tmp/photo.heic', kind: MediaKind.photo);

///
/// The controller: cutting clips into movies, editing, copying and
/// deleting them, and making and changing movies.
///
void main() {
  ///
  /// A controller with one empty movie, "m".
  ///
  Future<TestSetup> withMovie({List<Clip> clips = const []}) => makeController(
    data: LibraryData(
      clips: clips,
      movies: [
        Movie(
          id: 'm',
          name: 'Year',
          createdAt: DateTime(2026),
          clipIds: [for (final c in clips) c.id],
        ),
      ],
    ),
  );

  ///
  /// Cuts a one-second clip dated [date] from the test video into [movieId].
  ///
  Future<Clip> cut(
    TestSetup t,
    LocalDate date, {
    String movieId = 'm',
    String caption = '',
  }) => t.controller.cutClip(
    media: _video,
    source: ClipSource.video,
    start: Duration.zero,
    length: const Duration(seconds: 1),
    date: date,
    caption: caption,
    movieId: movieId,
  );

  group('cutting', () {
    test('cuts a video into the movie and nowhere else', () async {
      final t = await withMovie();
      final clip = await t.controller.cutClip(
        media: _video,
        source: ClipSource.video,
        start: const Duration(seconds: 3),
        length: const Duration(seconds: 5),
        date: const LocalDate(2026, 7, 4),
        caption: '  Fireworks  ',
        movieId: 'm',
      );
      expect(t.engine.calls, contains('cutVideo 3000 5000'));
      expect(clip.caption, 'Fireworks');
      expect(clip.date, const LocalDate(2026, 7, 4));
      expect(clip.duration, const Duration(seconds: 5));
      expect(clip.originalId, 'photos-1');
      expect(File(t.controller.videoPath(clip)).existsSync(), isTrue);
      expect(t.engine.saved, isEmpty);
      expect(t.controller.movieById('m')!.clipIds, [clip.id]);
      expect(t.store.data.clips.single.id, clip.id);
    });

    test('turns a photo into a silent clip of the chosen length', () async {
      final t = await withMovie();
      final clip = await t.controller.cutClip(
        media: _photo,
        source: ClipSource.photo,
        start: Duration.zero,
        length: const Duration(seconds: 3),
        date: const LocalDate(2026, 7, 4),
        caption: '',
        movieId: 'm',
      );
      expect(t.engine.calls, contains('photoToClip 3000'));
      expect(clip.hasAudio, isFalse);
      expect(clip.source, ClipSource.photo);
    });

    test('puts the new clip at the end, whatever its date', () async {
      final t = await withMovie(
        clips: [
          makeClip('e', const LocalDate(2026, 1, 1)),
          makeClip('l', const LocalDate(2026, 12, 1)),
        ],
      );
      final clip = await cut(t, const LocalDate(2026, 6, 1));
      expect(t.controller.movieById('m')!.clipIds, ['e', 'l', clip.id]);
    });

    test('a failed cut adds nothing', () async {
      final t = await withMovie();
      t.engine.failCuts = true;
      await expectLater(cut(t, const LocalDate(2026, 7, 4)), throwsException);
      expect(t.controller.movieById('m')!.clipIds, isEmpty);
    });

    test('remembers which originals a movie used', () async {
      final t = await withMovie();
      await cut(t, const LocalDate(2026, 7, 4));
      await cut(t, const LocalDate(2026, 7, 5));
      final movie = t.controller.movieById('m')!;
      expect(t.controller.originalsIn(movie), {'photos-1'});
    });

    test('cuts captions to 120 characters', () {
      final long = 'x' * 130;
      expect(LibraryController.cleanCaption(long), hasLength(120));
      expect(LibraryController.cleanCaption('${'🎉' * 121} '), '🎉' * 120);
    });
  });

  group('clips', () {
    test('editing changes date and caption', () async {
      final t = await withMovie(
        clips: [makeClip('a', const LocalDate(2026, 1, 1))],
      );
      await t.controller.editClip(
        'a',
        date: const LocalDate(2026, 2, 2),
        caption: ' New ',
      );
      final clip = t.controller.clipById('a')!;
      expect(clip.date, const LocalDate(2026, 2, 2));
      expect(clip.caption, 'New');
    });

    test('deleting takes it out of its movie and deletes its files', () async {
      final t = await withMovie();
      final clip = await cut(t, const LocalDate(2026, 1, 1));
      await t.controller.deleteClip(clip.id);
      expect(t.controller.clipById(clip.id), isNull);
      expect(t.controller.movieById('m')!.clipIds, isEmpty);
      expect(File(t.controller.videoPath(clip)).existsSync(), isFalse);
      expect(File(t.controller.thumbnailPath(clip)).existsSync(), isFalse);
    });

    test('copying makes an own copy in the other movie', () async {
      final t = await withMovie();
      final other = await t.controller.createMovie('Other');
      final clip = await cut(t, const LocalDate(2026, 1, 1), caption: 'Hi');
      final copy = (await t.controller.copyClipToMovie(clip.id, other.id))!;
      expect(copy.id, isNot(clip.id));
      expect(copy.caption, 'Hi');
      expect(copy.originalId, clip.originalId);
      expect(t.controller.movieById(other.id)!.clipIds, [copy.id]);
      expect(t.controller.movieById('m')!.clipIds, [clip.id]);
      expect(File(t.controller.videoPath(copy)).existsSync(), isTrue);

      // The copy lives on its own.
      await t.controller.editClip(copy.id, caption: 'Changed');
      await t.controller.deleteClip(clip.id);
      expect(t.controller.clipById(copy.id)!.caption, 'Changed');
      expect(File(t.controller.videoPath(copy)).existsSync(), isTrue);
    });

    test('posting puts its own copy into each chosen movie', () async {
      final t = await withMovie();
      final a = await t.controller.createMovie('A');
      final b = await t.controller.createMovie('B');
      final clip = await cut(t, const LocalDate(2026, 1, 1), caption: 'Hi');
      final posted = await t.controller.postClipToMovies(clip.id, [
        a.id,
        'gone',
        b.id,
      ]);
      expect(posted.map((m) => m.name), ['A', 'B']);
      final copyA = t.controller.movieById(a.id)!.clipIds.single;
      final copyB = t.controller.movieById(b.id)!.clipIds.single;
      expect({clip.id, copyA, copyB}, hasLength(3));
      expect(t.controller.clipById(copyB)!.caption, 'Hi');
    });
  });

  group('last worked on', () {
    test('a movie counts as worked on when it or its clips change', () async {
      final clip = makeClip('c', const LocalDate(2026, 1, 1));
      final t = await makeController(
        data: LibraryData(
          clips: [clip],
          movies: [
            Movie(id: 'a', name: 'A', createdAt: DateTime(2026, 1)),
            Movie(
              id: 'b',
              name: 'B',
              createdAt: DateTime(2026, 2),
              clipIds: const ['c'],
            ),
          ],
        ),
      );
      final c = t.controller;
      expect(c.moviesRecentFirst.map((m) => m.id), ['b', 'a']);

      await c.renameMovie('a', 'Renamed');
      expect(c.movieById('a')!.changedAt, DateTime(2026, 12, 4, 10));
      expect(c.movieById('b')!.changedAt, isNull);
      expect(c.moviesRecentFirst.map((m) => m.id), ['a', 'b']);

      await c.editClip('c', caption: 'New');
      expect(c.movieById('b')!.changedAt, DateTime(2026, 12, 4, 10));
    });

    test('survives saving', () {
      final movie = Movie(
        id: 'm',
        name: 'M',
        createdAt: DateTime(2026),
        changedAt: DateTime(2026, 6, 1),
      );
      expect(Movie.fromJson(movie.toJson()).lastWorkedOn, DateTime(2026, 6, 1));
      expect(
        Movie.fromJson({...movie.toJson()}..remove('changedAt')).lastWorkedOn,
        DateTime(2026),
      );
    });
  });

  group('movies', () {
    late TestSetup t;

    setUp(() async {
      t = await withMovie(
        clips: [
          makeClip('a', const LocalDate(2026, 1, 1)),
          makeClip('b', const LocalDate(2026, 1, 2)),
          makeClip('c', const LocalDate(2026, 1, 3)),
        ],
      );
    });

    test('a new movie is empty and listed first', () async {
      final second = await t.controller.createMovie('  Second  ');
      expect(second.name, 'Second');
      expect(second.clipIds, isEmpty);
      expect(t.controller.moviesNewestFirst.first.id, second.id);
    });

    test('movies are moved by dragging, without counting as work', () async {
      final b = await t.controller.createMovie('B');
      final c = await t.controller.createMovie('C');
      List<String> names() =>
          t.controller.moviesNewestFirst.map((m) => m.name).toList();
      final before = t.controller.movieById(c.id)!.changedAt;
      expect(names().take(2), ['C', 'B']);
      // C from the top to the bottom, then the bottom one to the top.
      await t.controller.moveMovie(0, 2);
      expect(names().first, 'B');
      expect(names().last, 'C');
      await t.controller.moveMovie(2, 0);
      expect(names().take(2), ['C', 'B']);
      expect(t.controller.movieById(c.id)!.changedAt, before);
      expect(b.id, isNot(c.id));
    });

    test('clips are moved by dragging', () async {
      await t.controller.moveClipInMovie('m', 2, 0);
      expect(t.controller.movieById('m')!.clipIds, ['c', 'a', 'b']);
    });

    test('renaming ignores a blank name', () async {
      await t.controller.renameMovie('m', '   ');
      expect(t.controller.movieById('m')!.name, 'Year');
      await t.controller.renameMovie('m', 'New');
      expect(t.controller.movieById('m')!.name, 'New');
    });

    test('deleting a movie deletes its clips and their files', () async {
      final clip = await cut(t, const LocalDate(2026, 2, 1));
      await t.controller.deleteMovie('m');
      expect(t.controller.movieById('m'), isNull);
      expect(t.controller.clipById('a'), isNull);
      expect(t.store.data.clips, isEmpty);
      expect(File(t.controller.videoPath(clip)).existsSync(), isFalse);
    });

    test('settings are saved per movie', () async {
      await t.controller.setStyle(
        'm',
        const MovieStyle(showDates: false, size: CaptionSize.large),
      );
      final style = t.controller.movieById('m')!.style;
      expect(style.showDates, isFalse);
      expect(style.size, CaptionSize.large);
    });
  });

  group('data from before every clip had one movie', () {
    test('a clip in two movies gets its own copy for the second', () async {
      final t = await makeController(
        data: LibraryData(
          clips: [makeClip('a', const LocalDate(2026, 1, 1), caption: 'Hi')],
          movies: [
            Movie(
              id: 'm1',
              name: 'One',
              createdAt: DateTime(2026),
              clipIds: const ['a'],
            ),
            Movie(
              id: 'm2',
              name: 'Two',
              createdAt: DateTime(2026),
              clipIds: const ['a'],
            ),
          ],
        ),
        files: true,
      );
      final one = t.controller.movieById('m1')!.clipIds;
      final two = t.controller.movieById('m2')!.clipIds;
      expect(one, ['a']);
      expect(two.single, isNot('a'));
      final copy = t.controller.clipById(two.single)!;
      expect(copy.caption, 'Hi');
      expect(File(t.controller.videoPath(copy)).existsSync(), isTrue);
      expect(t.store.data.clips, hasLength(2));
    });

    test('clips in no movie go into a movie called "Clips"', () async {
      final t = await makeController(
        data: LibraryData(
          clips: [
            makeClip('late', const LocalDate(2026, 3, 1)),
            makeClip('early', const LocalDate(2026, 1, 1)),
          ],
        ),
        files: true,
      );
      final movie = t.controller.moviesNewestFirst.single;
      expect(movie.name, looseClipsMovie);
      expect(movie.clipIds, ['early', 'late']);
      expect(t.store.data.movies, hasLength(1));
    });

    test('tidy data is left as it is', () async {
      final data = LibraryData(
        clips: [makeClip('a', const LocalDate(2026, 1, 1))],
        movies: [
          Movie(
            id: 'm',
            name: 'M',
            createdAt: DateTime(2026),
            clipIds: const ['a'],
          ),
        ],
      );
      final t = await makeController(data: data);
      expect(identical(t.store.data, data), isTrue);
    });
  });
}
