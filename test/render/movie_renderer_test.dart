import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:rs_video_engine/rs_video_engine.dart';
import 'package:rs_videodiary/data/folders.dart';
import 'package:rs_videodiary/domain/clip.dart';
import 'package:rs_videodiary/domain/local_date.dart';
import 'package:rs_videodiary/domain/movie.dart';
import 'package:rs_videodiary/render/movie_renderer.dart';
import 'package:rs_videodiary/ui/overlay/caption_layout.dart';

import '../helpers.dart';

///
/// The caption layout shared by preview and movie, and the job the
/// renderer hands to the iPhone side.
///
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting();
  });

  const frame = Size(1920, 1080);
  final withText = makeClip(
    'a',
    const LocalDate(2026, 12, 4),
    caption: 'Snow!',
  );
  final noCaption = makeClip('b', const LocalDate(2026, 12, 5));

  group('CaptionLayout', () {
    CaptionLayout layout(MovieStyle style, [Clip? clip]) => CaptionLayout(
      frame: frame,
      style: style,
      clip: clip ?? withText,
      localeName: 'en_US',
    );

    test('places the text at the chosen height, aligned left', () {
      final top = layout(const MovieStyle(position: CaptionPosition.top));
      final middle = layout(const MovieStyle(position: CaptionPosition.middle));
      final bottom = layout(const MovieStyle(position: CaptionPosition.bottom));
      expect(top.textBounds.top, lessThan(frame.height * 0.2));
      expect(middle.textBounds.center.dy, closeTo(frame.height / 2, 1));
      expect(bottom.textBounds.bottom, greaterThan(frame.height * 0.8));
      expect(top.textBounds.left, closeTo(frame.width * 0.05, 0.01));
      expect(top.dateOffset.dy, lessThan(top.captionOffset.dy));
    });

    test('a date pill sits behind the date, inside the text area', () {
      final plain = layout(const MovieStyle());
      expect(plain.datePill, isNull);
      final pilled = layout(const MovieStyle(datePill: TextPill.medium));
      final pill = pilled.datePill!;
      expect(pill.alpha, TextPill.medium.alpha);
      // The date is inside its pill, and the pill above the caption.
      expect(pill.rect.left, lessThan(pilled.dateOffset.dx));
      expect(pill.rect.right, greaterThan(pilled.dateOffset.dx + 1));
      expect(pill.rect.top, lessThan(pilled.dateOffset.dy));
      expect(pill.rect.bottom, lessThanOrEqualTo(pilled.captionOffset.dy));
      // Its left edge stays at the margin, as the text's did.
      expect(pill.rect.left, closeTo(plain.textBounds.left, 0.01));
      expect(pilled.paintBounds.contains(pill.rect.center), isTrue);
      // No dates, no pill.
      expect(
        layout(const MovieStyle(showDates: false, datePill: TextPill.strong))
            .datePill,
        isNull,
      );
      // Saved and read back.
      const style = MovieStyle(datePill: TextPill.light);
      expect(MovieStyle.fromJson(style.toJson()), style);
      expect(MovieStyle.fromJson(const {}).datePill, TextPill.none);
    });

    test('a caption pill hugs the caption, apart from the date pill', () {
      final plain = layout(const MovieStyle());
      expect(plain.captionPill, isNull);
      final pilled = layout(
        const MovieStyle(
          datePill: TextPill.light,
          captionPill: TextPill.strong,
        ),
      );
      final pill = pilled.captionPill!;
      expect(pill.alpha, TextPill.strong.alpha);
      // The caption is inside its pill, which starts at the margin.
      expect(pill.rect.left, closeTo(plain.textBounds.left, 0.01));
      expect(pill.rect.left, lessThan(pilled.captionOffset.dx));
      expect(pill.rect.top, lessThan(pilled.captionOffset.dy));
      expect(
        pill.rect.bottom,
        greaterThan(pilled.captionOffset.dy + pilled.caption!.height),
      );
      // Below the date's pill, without touching it.
      expect(pill.rect.top, greaterThan(pilled.datePill!.rect.bottom));
      expect(pilled.paintBounds.contains(pill.rect.bottomRight), isTrue);
      // No captions, no pill.
      expect(
        layout(
          const MovieStyle(showCaptions: false, captionPill: TextPill.medium),
        ).captionPill,
        isNull,
      );
      // Saved and read back.
      const style = MovieStyle(captionPill: TextPill.medium);
      expect(MovieStyle.fromJson(style.toJson()), style);
      expect(MovieStyle.fromJson(const {}).captionPill, TextPill.none);
    });

    test('sits left, centred or right across the frame', () {
      final left = layout(const MovieStyle());
      final center = layout(const MovieStyle(align: CaptionAlign.center));
      final right = layout(const MovieStyle(align: CaptionAlign.right));
      expect(center.textBounds.center.dx, closeTo(frame.width / 2, 1));
      expect(right.textBounds.right, closeTo(frame.width * 0.95, 0.01));
      expect(left.textBounds.left, lessThan(center.textBounds.left));
    });

    test('grows with the size setting', () {
      final small = layout(const MovieStyle(size: CaptionSize.small));
      final large = layout(const MovieStyle(size: CaptionSize.large));
      expect(large.textBounds.height, greaterThan(small.textBounds.height));
    });

    test('leaves out hidden or empty parts', () {
      expect(layout(const MovieStyle(showDates: false)).date, isNull);
      expect(layout(const MovieStyle(showCaptions: false)).caption, isNull);
      expect(
        layout(const MovieStyle(showDates: false), noCaption).isEmpty,
        isTrue,
      );
    });

    test('writes the date in the phone language', () {
      expect(movieDate(withText, 'en_US'), 'Dec 4, 2026');
      expect(movieDate(withText, 'de_DE'), '4. Dez. 2026');
    });
  });

  testWidgets('renders with a picture only for clips with text', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final t = await makeController();
      final renderer = MovieRenderer(
        engine: t.engine,
        folders: t.folders,
        localeName: 'en_US',
      );
      final movie = Movie(
        id: 'm',
        name: 'Snow: day/night',
        createdAt: DateTime(2026),
        style: const MovieStyle(showDates: false, quality: MovieQuality.uhd4K),
      );
      final output = await renderer.render(
        movie: movie,
        clips: [withText, noCaption.copyWith(sound: false)],
        videoPath: (c) => '/clips/${c.fileName}',
      );
      final job = t.engine.lastJob!;
      // No clip is 4K, so it renders at 1080p.
      expect(job.width, 1920);
      expect(job.height, 1080);
      expect(job.clips.map((c) => c.sound), [true, false]);
      expect(job.clips.map((c) => c.path), ['/clips/a.mov', '/clips/b.mov']);
      expect(job.clips[0].overlayPath, isNotNull);
      // Raw RGBA: four bytes for every pixel of the whole-pixel rect.
      final rect = job.clips[0].overlayRect!;
      expect(rect.width, rect.width.roundToDouble());
      expect(
        File(job.clips[0].overlayPath!).lengthSync(),
        rect.width * rect.height * 4,
      );
      expect(job.clips[0].overlayRect!.left, greaterThanOrEqualTo(0));
      expect(job.clips[1].overlayPath, isNull);
      expect(output, endsWith('/Snow daynight.mov'));
    });
  });

  testWidgets('a portrait movie renders tall, its text inside the frame', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final t = await makeController();
      final renderer = MovieRenderer(
        engine: t.engine,
        folders: t.folders,
        localeName: 'en_US',
      );
      final movie = Movie(
        id: 'm',
        name: 'Tall',
        createdAt: DateTime(2026),
        style: const MovieStyle(
          orientation: MovieOrientation.portrait,
          speed: 2,
          beat: MovieBeat.two,
          beatSound: BeatSound.techno,
        ),
      );
      await renderer.render(
        movie: movie,
        clips: [withText],
        videoPath: (c) => '/clips/${c.fileName}',
      );
      final job = t.engine.lastJob!;
      expect(job.width, 1080);
      expect(job.height, 1920);
      expect(job.speed, 2);
      expect(job.toMap()['speed'], 2);
      // The beat goes along as its sounds, when each plays in a beat, and
      // how long a beat is: techno has a hi-hat halfway through.
      expect(job.toMap()['beatHits'], [
        {'asset': 'assets/sounds/beat_technoKick.wav', 'at': 0},
        {'asset': 'assets/sounds/beat_technoHat.wav', 'at': 1},
      ]);
      expect(job.toMap()['beatEvery'], 2);
      expect(job.clips[0].overlayRect!.right, lessThanOrEqualTo(1080));
    });
  });

  test('without a beat, the job asks for none', () {
    const job = RenderJob(clips: [], width: 1, height: 1, outputPath: 'x');
    expect(job.toMap().containsKey('beatHits'), isFalse);
    const style = MovieStyle(beat: MovieBeat.half, beatSound: BeatSound.techno);
    expect(MovieStyle.fromJson(style.toJson()), style);
    expect(MovieStyle.fromJson(const {}).beat, MovieBeat.none);
    // Movies saved with a sound that's gone get the heartbeat.
    expect(
      MovieStyle.fromJson(const {'beat': 'one', 'beatSound': 'cowbell'})
          .beatSound,
      BeatSound.heartbeat,
    );
    for (final asset in BeatSound.assets) {
      expect(File(asset).existsSync(), isTrue, reason: asset);
    }
    // A heartbeat's dub follows the lub closely, and stays inside a short
    // beat.
    expect(BeatSound.heartbeat.hitsIn(3)[1].at, 0.24);
    expect(BeatSound.heartbeat.hitsIn(0.5)[1].at, 0.2);
  });

  test('the preview plays the render\'s layout, without the captions', () {
    final renderer = MovieRenderer(
      engine: FakeVideoEngine(),
      folders: Folders(root: Directory('/r'), temp: Directory('/t')),
      localeName: 'en_US',
    );
    final movie = Movie(
      id: 'm',
      name: 'Year',
      createdAt: DateTime(2026),
      style: const MovieStyle(
        speed: 2,
        beat: MovieBeat.half,
        beatSound: BeatSound.techno,
        orientation: MovieOrientation.portrait,
      ),
    );
    final job = renderer.previewJob(
      movie: movie,
      clips: [withText, noCaption.copyWith(sound: false)],
      videoPath: (c) => '/v/${c.id}.mov',
    );
    expect(job.clips.map((c) => c.path), ['/v/a.mov', '/v/b.mov']);
    expect(job.clips.map((c) => c.sound), [true, false]);
    expect(job.clips.every((c) => c.overlayPath == null), isTrue);
    expect((job.width, job.height), (720, 1280));
    expect(job.speed, 2);
    expect(job.beatEvery, MovieBeat.half.seconds);
    expect(job.beatHits, BeatSound.techno.hitsIn(MovieBeat.half.seconds));
    expect(job.outputPath, '/t/preview/preview.mov');
    // Where each clip starts in the player's movie.
    const times = PreviewTimes(starts: [0, 2.5, 7], length: 9);
    expect(
      [
        for (final s in [0.0, 2.4, 2.5, 8.0]) times.clipAt(s),
      ],
      [0, 0, 1, 2],
    );
  });

  test('file names keep letters, digits, spaces and dashes', () {
    expect(MovieRenderer.fileNameFor('Sommer ☀️ 2026!'), 'Sommer  2026');
    expect(MovieRenderer.fileNameFor('???'), 'Movie');
    expect(MovieRenderer.fileNameFor('Año-1'), 'Año-1');
  });
}
