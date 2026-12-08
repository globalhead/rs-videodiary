import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rs_videodiary/data/library_store.dart';
import 'package:rs_videodiary/domain/app_settings.dart';
import 'package:rs_videodiary/domain/caption_font.dart';
import 'package:rs_videodiary/domain/clip_look.dart';
import 'package:rs_videodiary/domain/local_date.dart';
import 'package:rs_videodiary/domain/movie.dart';

import '../helpers.dart';

///
/// The JSON file store: saving and loading, a fresh install, and files it
/// can't read.
///
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('rsvd_store');
  });

  tearDown(() async {
    await dir.delete(recursive: true);
  });

  test('a fresh install loads empty', () async {
    final data = await FileLibraryStore(dir).load();
    expect(data.clips, isEmpty);
    expect(data.movies, isEmpty);
  });

  test('saves and loads clips and movies', () async {
    final store = FileLibraryStore(dir);
    await store.save(
      LibraryData(
        clips: [makeClip('a', const LocalDate(2026, 5, 1), caption: 'Hi')],
        movies: [
          Movie(
            id: 'm',
            name: 'May',
            createdAt: DateTime(2026, 5, 2),
            clipIds: const ['a'],
          ),
        ],
      ),
    );
    final data = await FileLibraryStore(dir).load();
    expect(data.clips.single.caption, 'Hi');
    expect(data.movies.single.clipIds, ['a']);
    expect(File('${dir.path}/library.json.tmp').existsSync(), isFalse);
  });

  test('clips keep their sound setting', () async {
    final store = FileLibraryStore(dir);
    await store.save(
      LibraryData(
        clips: [
          makeClip('a', const LocalDate(2026, 5, 1)).copyWith(sound: false),
          makeClip('b', const LocalDate(2026, 5, 1)),
        ],
      ),
    );
    final back = await store.load();
    expect(back.clips.map((c) => c.sound), [false, true]);
  });

  test(
    'a movie saved with its sound off turns its clips\' sound off',
    () async {
      await File('${dir.path}/library.json').writeAsString(
        r'''{"schema": 1, "clips": [{"id": "a", "file": "a.mov", "thumbnail": "a.jpg", "date": "2026-05-01", "durationMs": 1000, "width": 1920, "height": 1080, "hasAudio": true, "source": "video", "addedAt": "2026-05-01T00:00:00.000", "caption": ""}, {"id": "b", "file": "b.mov", "thumbnail": "b.jpg", "date": "2026-05-01", "durationMs": 1000, "width": 1920, "height": 1080, "hasAudio": true, "source": "video", "addedAt": "2026-05-01T00:00:00.000", "caption": ""}], "movies": [{"id": "m", "name": "Quiet", "createdAt": "2026-05-02T00:00:00.000", "clipIds": ["a"], "style": {"sound": false}}, {"id": "n", "name": "Loud", "createdAt": "2026-05-03T00:00:00.000", "clipIds": ["b"], "style": {"sound": true}}]}''',
      );
      final data = await FileLibraryStore(dir).load();
      expect(data.clips.map((c) => c.sound), [false, true]);
    },
  );

  test('keeps an unreadable file aside and starts empty', () async {
    await File('${dir.path}/library.json').writeAsString('{not json');
    final data = await FileLibraryStore(dir).load();
    expect(data.clips, isEmpty);
    final names = dir.listSync().map((f) => f.uri.pathSegments.last);
    expect(names.any((n) => n.startsWith('library.unreadable.')), isTrue);
    expect(names, isNot(contains('library.json')));
  });

  test('refuses a file from a newer version instead of guessing', () async {
    await File('${dir.path}/library.json')
        .writeAsString('{"schema": 99, "clips": [], "movies": []}');
    final data = await FileLibraryStore(dir).load();
    expect(data.clips, isEmpty);
    expect(
      dir.listSync().any((f) => f.path.contains('library.unreadable.')),
      isTrue,
    );
  });

  test('saves and loads the app settings, off when never set', () async {
    final store = FileLibraryStore(dir);
    expect((await store.load()).settings.saveClipsToPhotos, isFalse);
    expect((await store.load()).settings.soundEffects, isTrue);
    await store.save(
      const LibraryData(
        settings: AppSettings(
          saveClipsToPhotos: true,
          soundEffects: false,
          lastText: ClipText(font: CaptionFont.caveat),
        ),
      ),
    );
    expect((await store.load()).settings.saveClipsToPhotos, isTrue);
    expect((await store.load()).settings.soundEffects, isFalse);
    expect(
      (await store.load()).settings.lastText,
      const ClipText(font: CaptionFont.caveat),
    );
  });
}
