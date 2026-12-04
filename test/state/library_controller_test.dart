import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rs_video_engine/rs_video_engine.dart';
import 'package:rs_videodiary/data/library_store.dart';
import 'package:rs_videodiary/domain/clip.dart';
import 'package:rs_videodiary/domain/local_date.dart';
import 'package:rs_videodiary/domain/movie.dart';
import 'package:rs_videodiary/state/library_controller.dart';

import '../helpers.dart';

const _video = PickedMedia(path: '/tmp/original.mov', kind: MediaKind.video);
const _photo = PickedMedia(path: '/tmp/photo.heic', kind: MediaKind.photo);

///
/// The controller: cutting clips, editing and deleting them, and making
/// and changing movies.
///
void main() {
  group('cutting', () {
    test('cuts a video into the library and backs it up', () async {
      final t = await makeController();
      final outcome = await t.controller.cutClip(
        media: _video,
        source: ClipSource.video,
        start: const Duration(seconds: 3),
        seconds: 5,
        date: const LocalDate(2026, 7, 4),
        caption: '  Fireworks  ',
      );
      final clip = outcome.clip;
      expect(t.engine.calls, contains('cutVideo 3000 5000'));
      expect(clip.caption, 'Fireworks');
      expect(clip.date, const LocalDate(2026, 7, 4));
      expect(clip.duration, const Duration(seconds: 5));
      expect(File(t.controller.videoPath(clip)).existsSync(), isTrue);
      expect(t.engine.saved.single.album, clipsAlbum);
      expect(outcome.backup, AlbumSaveResult.saved);
      expect(t.store.data.clips.single.id, clip.id);
    });

    test('turns a photo into a silent clip of the chosen length', () async {
      final t = await makeController();
      final outcome = await t.controller.cutClip(
        media: _photo,
        source: ClipSource.photo,
        start: Duration.zero,
        seconds: 3,
        date: const LocalDate(2026, 7, 4),
        caption: '',
      );
      expect(t.engine.calls, contains('photoToClip 3000'));
      expect(outcome.clip.hasAudio, isFalse);
      expect(outcome.clip.source, ClipSource.photo);
    });

    test('adds the new clip to a movie in date order', () async {
      final early = makeClip('e', const LocalDate(2026, 1, 1));
      final late = makeClip('l', const LocalDate(2026, 12, 1));
      final t = await makeController(
        data: LibraryData(
          clips: [early, late],
          movies: [
            Movie(
              id: 'm',
              name: 'Year',
              createdAt: DateTime(2026),
              clipIds: const ['e', 'l'],
            ),
          ],
        ),
      );
      final outcome = await t.controller.cutClip(
        media: _video,
        source: ClipSource.video,
        start: Duration.zero,
        seconds: 1,
        date: const LocalDate(2026, 6, 1),
        caption: '',
        intoMovieId: 'm',
      );
      expect(t.controller.movieById('m')!.clipIds, ['e', outcome.clip.id, 'l']);
    });

    test('keeps the clip when the backup to Photos fails', () async {
      final t = await makeController();
      t.engine.albumResult = AlbumSaveResult.notAllowed;
      final outcome = await t.controller.cutClip(
        media: _video,
        source: ClipSource.camera,
        start: Duration.zero,
        seconds: 1,
        date: const LocalDate(2026, 7, 4),
        caption: '',
      );
      expect(outcome.backup, AlbumSaveResult.notAllowed);
      expect(t.controller.clipsNewestFirst, hasLength(1));
    });

    test('a failed cut adds nothing', () async {
      final t = await makeController();
      t.engine.failCuts = true;
      await expectLater(
        t.controller.cutClip(
          media: _video,
          source: ClipSource.video,
          start: Duration.zero,
          seconds: 1,
          date: const LocalDate(2026, 7, 4),
          caption: '',
        ),
        throwsException,
      );
      expect(t.controller.clipsNewestFirst, isEmpty);
    });

    test('cuts captions to 120 characters', () {
      final long = 'x' * 130;
      expect(LibraryController.cleanCaption(long), hasLength(120));
      expect(LibraryController.cleanCaption('${'🎉' * 121} '), '🎉' * 120);
    });
  });

  group('clips', () {
    test('editing changes date and caption', () async {
      final t = await makeController(
        data: LibraryData(clips: [makeClip('a', const LocalDate(2026, 1, 1))]),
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

    test('the library lists the newest date first', () async {
      final t = await makeController(
        data: LibraryData(
          clips: [
            makeClip('old', const LocalDate(2025, 1, 1)),
            makeClip('new', const LocalDate(2026, 1, 1)),
          ],
        ),
      );
      expect(t.controller.clipsNewestFirst.map((c) => c.id), ['new', 'old']);
    });

    test(
      'deleting removes it from every movie and deletes its files',
      () async {
        final t = await makeController();
        final clip = (await t.controller.cutClip(
          media: _video,
          source: ClipSource.video,
          start: Duration.zero,
          seconds: 1,
          date: const LocalDate(2026, 1, 1),
          caption: '',
        )).clip;
        final one = await t.controller.createMovie('One');
        final two = await t.controller.createMovie('Two');
        await t.controller.addClipsToMovie(one.id, [clip.id]);
        await t.controller.addClipsToMovie(two.id, [clip.id]);
        expect(t.controller.moviesUsing(clip.id), hasLength(2));

        await t.controller.deleteClip(clip.id);
        expect(t.controller.clipById(clip.id), isNull);
        expect(t.controller.movieById(one.id)!.clipIds, isEmpty);
        expect(t.controller.movieById(two.id)!.clipIds, isEmpty);
        expect(File(t.controller.videoPath(clip)).existsSync(), isFalse);
        expect(File(t.controller.thumbnailPath(clip)).existsSync(), isFalse);
      },
    );
  });

  group('movies', () {
    late TestSetup t;

    setUp(() async {
      t = await makeController(
        data: LibraryData(
          clips: [
            makeClip('a', const LocalDate(2026, 1, 1)),
            makeClip('b', const LocalDate(2026, 1, 2)),
            makeClip('c', const LocalDate(2026, 1, 3)),
          ],
        ),
      );
    });

    test('a new movie is empty and listed first', () async {
      await t.controller.createMovie('First');
      final second = await t.controller.createMovie('  Second  ');
      expect(second.name, 'Second');
      expect(second.clipIds, isEmpty);
      expect(t.controller.moviesNewestFirst.first.id, second.id);
    });

    test('removing a clip from one movie keeps it in the other', () async {
      final one = await t.controller.createMovie('One');
      final two = await t.controller.createMovie('Two');
      await t.controller.addClipsToMovie(one.id, ['a', 'b']);
      await t.controller.addClipsToMovie(two.id, ['a']);
      await t.controller.removeClipFromMovie(one.id, 'a');
      expect(t.controller.movieById(one.id)!.clipIds, ['b']);
      expect(t.controller.movieById(two.id)!.clipIds, ['a']);
      expect(t.controller.clipById('a'), isNotNull);
    });

    test('clips are added by date, then moved by dragging', () async {
      final movie = await t.controller.createMovie('M');
      await t.controller.addClipsToMovie(movie.id, ['c', 'a', 'b']);
      expect(t.controller.movieById(movie.id)!.clipIds, ['a', 'b', 'c']);
      await t.controller.moveClipInMovie(movie.id, 2, 0);
      expect(t.controller.movieById(movie.id)!.clipIds, ['c', 'a', 'b']);
    });

    test('renaming ignores a blank name', () async {
      final movie = await t.controller.createMovie('Keep');
      await t.controller.renameMovie(movie.id, '   ');
      expect(t.controller.movieById(movie.id)!.name, 'Keep');
      await t.controller.renameMovie(movie.id, 'New');
      expect(t.controller.movieById(movie.id)!.name, 'New');
    });

    test('deleting a movie keeps its clips', () async {
      final movie = await t.controller.createMovie('Gone');
      await t.controller.addClipsToMovie(movie.id, ['a']);
      await t.controller.deleteMovie(movie.id);
      expect(t.controller.movieById(movie.id), isNull);
      expect(t.controller.clipById('a'), isNotNull);
    });

    test('settings are saved per movie', () async {
      final movie = await t.controller.createMovie('S');
      await t.controller.setStyle(
        movie.id,
        const MovieStyle(showDates: false, size: CaptionSize.large),
      );
      final style = t.controller.movieById(movie.id)!.style;
      expect(style.showDates, isFalse);
      expect(style.size, CaptionSize.large);
    });
  });
}
