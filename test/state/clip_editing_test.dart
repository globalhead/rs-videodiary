import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rs_video_engine/rs_video_engine.dart';
import 'package:rs_videodiary/data/library_store.dart';
import 'package:rs_videodiary/domain/app_settings.dart';
import 'package:rs_videodiary/domain/caption_font.dart';
import 'package:rs_videodiary/domain/clip.dart';
import 'package:rs_videodiary/domain/clip_look.dart';
import 'package:rs_videodiary/domain/local_date.dart';
import 'package:rs_videodiary/domain/movie.dart';
import 'package:rs_videodiary/state/library_controller.dart';

import '../helpers.dart';

const _original = PickedMedia(
  path: '/tmp/original.mov',
  kind: MediaKind.video,
  originalId: 'photos-1',
);

///
/// Editing clips after cutting: the look written into the file, the base
/// kept for later, and cutting again from the original or the base.
///
void main() {
  ///
  /// A controller with one empty movie, "m", and Photos access [access].
  ///
  Future<TestSetup> setUpMovie({
    PhotosAccess access = PhotosAccess.full,
  }) async {
    final t = await makeController(
      data: LibraryData(
        movies: [Movie(id: 'm', name: 'Year', createdAt: DateTime(2026))],
      ),
    );
    t.engine.access = access;
    return t;
  }

  ///
  /// Cuts a two-second clip from the original at 3 seconds.
  ///
  Future<Clip> cut(TestSetup t, {ClipLook look = const ClipLook()}) =>
      t.controller.cutClip(
        media: _original,
        source: ClipSource.video,
        start: const Duration(seconds: 3),
        length: const Duration(seconds: 2),
        date: const LocalDate(2026, 12, 1),
        caption: 'Hi',
        movieId: 'm',
        look: look,
      );

  ///
  /// Cuts [clip] again from [source] with [look] and the other values
  /// given.
  ///
  Future<Clip> recut(
    TestSetup t,
    Clip clip,
    EditSource source, {
    Duration start = Duration.zero,
    Duration length = const Duration(seconds: 2),
    ClipLook look = const ClipLook(),
    ClipText text = const ClipText(),
  }) async => (await t.controller.recutClip(
    clipId: clip.id,
    source: source,
    start: start,
    length: length,
    look: look,
    text: text,
    date: clip.date,
    caption: clip.caption,
  ))!;

  test('a plain cut is its own base and remembers where it starts', () async {
    final t = await setUpMovie();
    final clip = await cut(t);
    expect(clip.baseName, isNull);
    expect(clip.start, const Duration(seconds: 3));
    expect(t.engine.calls.where((c) => c.startsWith('adjustClip')), isEmpty);
  });

  test('a cut with a look keeps the unchanged cut as its base', () async {
    final t = await setUpMovie();
    final clip = await cut(
      t,
      look: const ClipLook(quarterTurns: 1, brightness: 0.4, volume: 0.5),
    );
    expect(clip.baseName, '${clip.id}.base.mov');
    expect(File(t.folders.clipPath(clip.baseName!)).existsSync(), isTrue);
    expect(File(t.controller.videoPath(clip)).readAsStringSync(), 'adjusted');
    // Turned on its side: the picture's width and height swap.
    expect((clip.width, clip.height), (1080, 1920));
    expect(t.engine.calls, contains('adjustClip 1 false 0.1 0.5'));
  });

  test('light and colour changes reach the engine', () async {
    final t = await setUpMovie();
    await cut(t, look: const ClipLook(contrast: 0.5, vignette: 0.25));
    expect(
      t.engine.calls,
      contains('adjustClip 0 false 0.0 1.0 contrast 0.5 vignette 0.25'),
    );
  });

  test('editing copies the original in again and moves the cut', () async {
    final t = await setUpMovie();
    final clip = await cut(t);
    final source = await t.controller.editSourceFor(
      clip,
      tempDir: (await t.folders.freshTemp('edit')).path,
    );
    expect(source.fromOriginal, isTrue);
    expect(source.start, const Duration(seconds: 3));
    expect(t.engine.calls, contains('copyOriginals photos-1'));

    final edited = await recut(
      t,
      clip,
      source,
      start: const Duration(seconds: 8),
      length: const Duration(milliseconds: 1500),
      look: const ClipLook(flipped: true),
      text: const ClipText(font: CaptionFont.caveat, size: CaptionSize.large),
    );
    expect(edited.id, clip.id);
    expect(edited.fileName, isNot(clip.fileName));
    expect(edited.start, const Duration(seconds: 8));
    expect(edited.duration, const Duration(milliseconds: 1500));
    expect(edited.look.flipped, isTrue);
    expect(edited.text.font, CaptionFont.caveat);
    expect(edited.caption, 'Hi');
    expect(t.controller.clipById(clip.id), same(edited));
    expect(t.controller.movieById('m')!.clipIds, [clip.id]);
    // The old files are gone, the new ones are there.
    expect(File(t.controller.videoPath(clip)).existsSync(), isFalse);
    expect(File(t.controller.videoPath(edited)).existsSync(), isTrue);
    expect(File(t.folders.clipPath(edited.baseName!)).existsSync(), isTrue);
  });

  test('without the original, the clip is cut again from its base', () async {
    final t = await setUpMovie(access: PhotosAccess.denied);
    final clip = await cut(t);
    final source = await t.controller.editSourceFor(
      clip,
      tempDir: (await t.folders.freshTemp('edit')).path,
    );
    expect(source.fromOriginal, isFalse);
    expect(source.media.path, t.controller.videoPath(clip));

    final first = await recut(
      t,
      clip,
      source,
      start: const Duration(milliseconds: 500),
      length: const Duration(seconds: 1),
    );
    // The first edit keeps the clip as it was cut as the base.
    expect(first.baseName, isNotNull);
    expect(File(t.folders.clipPath(first.baseName!)).existsSync(), isTrue);
    expect(first.baseOffset, const Duration(milliseconds: 500));
    expect(first.start, const Duration(milliseconds: 3500));

    // Editing again starts from the same base, where the cut is now.
    final again = await t.controller.editSourceFor(
      first,
      tempDir: (await t.folders.freshTemp('edit')).path,
    );
    expect(again.media.path, t.folders.clipPath(first.baseName!));
    expect(again.start, const Duration(milliseconds: 500));
    final second = await recut(t, first, again);
    expect(second.baseName, first.baseName);
    expect(second.start, const Duration(seconds: 3));
    expect(File(t.folders.clipPath(second.baseName!)).existsSync(), isTrue);
  });

  test('a photo clip without its photo is made from a still', () async {
    final t = await setUpMovie(access: PhotosAccess.denied);
    final clip = await t.controller.cutClip(
      media: const PickedMedia(path: '/tmp/p.heic', kind: MediaKind.photo),
      source: ClipSource.photo,
      start: Duration.zero,
      length: const Duration(seconds: 1),
      date: const LocalDate(2026, 12, 1),
      caption: '',
      movieId: 'm',
    );
    final source = await t.controller.editSourceFor(
      clip,
      tempDir: (await t.folders.freshTemp('edit')).path,
    );
    expect(source.media.kind, MediaKind.photo);
    expect(t.engine.calls, contains('stillFrame'));
    final longer = await recut(
      t,
      clip,
      source,
      length: const Duration(seconds: 4),
    );
    expect(longer.duration, const Duration(seconds: 4));
  });

  test('copies and deletes take the base along', () async {
    final t = await setUpMovie();
    final other = await t.controller.createMovie('Other');
    final clip = await cut(t, look: const ClipLook(flipped: true));
    final copy = (await t.controller.copyClipToMovie(clip.id, other.id))!;
    expect(copy.baseName, isNot(clip.baseName));
    expect(File(t.folders.clipPath(copy.baseName!)).existsSync(), isTrue);
    await t.controller.deleteClip(clip.id);
    expect(File(t.folders.clipPath(clip.baseName!)).existsSync(), isFalse);
    expect(File(t.folders.clipPath(copy.baseName!)).existsSync(), isTrue);
  });

  test('looks and text choices survive saving', () {
    final clip = makeClip('a', const LocalDate(2026, 1, 1)).copyWith(
      start: const Duration(seconds: 2),
      baseName: 'a.base.mov',
      baseOffset: const Duration(milliseconds: 250),
      look: const ClipLook(quarterTurns: 3, volume: 0.2),
      text: const ClipText(position: CaptionPosition.top),
    );
    final back = Clip.fromJson(clip.toJson());
    expect(back.start, const Duration(seconds: 2));
    expect(back.baseName, 'a.base.mov');
    expect(back.baseOffset, const Duration(milliseconds: 250));
    expect(back.look, clip.look);
    expect(back.text, clip.text);
    final plain = Clip.fromJson(makeClip('b', clip.date).toJson());
    expect(plain.look.isPlain, isTrue);
    expect(plain.text.followsMovie, isTrue);
    expect(
      const ClipText(font: CaptionFont.inter).applyTo(const MovieStyle()),
      const MovieStyle(font: CaptionFont.inter),
    );
  });

  test(
    'new clips go to the Photos album only when the setting is on',
    () async {
      final t = await setUpMovie();
      await cut(t);
      expect(t.engine.saved, isEmpty);
      await t.controller.setSettings(
        const AppSettings(saveClipsToPhotos: true),
      );
      final clip = await cut(t);
      expect(t.engine.saved, [
        'Simple Video Diary: ${t.controller.videoPath(clip)}',
      ]);
      // The setting is saved with the library, and edits keep it.
      expect(t.store.data.settings.saveClipsToPhotos, isTrue);
      await t.controller.renameMovie('m', 'Other');
      expect(t.controller.settings.saveClipsToPhotos, isTrue);
    },
  );

  test('duplicating a movie copies its clips, settings and cover', () async {
    final t = await setUpMovie();
    final first = await cut(t);
    final second = await cut(t);
    await t.controller.setCover('m', second.id);
    final copy = (await t.controller.duplicateMovie('m', 'Year copy'))!;
    expect(copy.name, 'Year copy');
    expect(copy.clipIds, hasLength(2));
    expect(copy.clipIds, isNot(contains(first.id)));
    expect(copy.style, t.controller.movieById('m')!.style);
    final copies = t.controller.clipsOf(copy);
    expect(copies.map((c) => c.caption), ['Hi', 'Hi']);
    expect(copy.coverClipId, copies[1].id);
    for (final clip in copies) {
      expect(File(t.controller.videoPath(clip)).existsSync(), isTrue);
    }
    // The original keeps its own clips.
    expect(t.controller.movieById('m')!.clipIds, [first.id, second.id]);
  });
}
