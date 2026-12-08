import 'package:flutter_test/flutter_test.dart';
import 'package:rs_videodiary/domain/caption_font.dart';
import 'package:rs_videodiary/domain/clip.dart';
import 'package:rs_videodiary/domain/local_date.dart';
import 'package:rs_videodiary/domain/movie.dart';

import '../helpers.dart';

///
/// Clips, movies and movie settings survive a trip through JSON, and odd
/// saved values fall back to defaults.
///
void main() {
  test('a clip survives JSON', () {
    final clip = makeClip(
      'abc',
      const LocalDate(2026, 3, 14),
      caption: 'Pi day 🥧',
      seconds: 7,
    );
    final back = Clip.fromJson(clip.toJson());
    expect(back.id, 'abc');
    expect(back.date, const LocalDate(2026, 3, 14));
    expect(back.caption, 'Pi day 🥧');
    expect(back.duration, const Duration(seconds: 7));
    expect(back.source, ClipSource.video);
    expect(back.addedAt, clip.addedAt);
    expect(back.live, isFalse);
    expect(clip.toJson().containsKey('live'), isFalse);
  });

  test('a clip from a Live Photo stays one, also when copied', () {
    final clip = Clip.fromJson({
      ...makeClip('l', const LocalDate(2026, 3, 14)).toJson(),
      'live': true,
    });
    expect(clip.live, isTrue);
    expect(Clip.fromJson(clip.toJson()).live, isTrue);
    expect(clip.copyWith(caption: 'x').live, isTrue);
  });

  test('a movie and its settings survive JSON', () {
    final movie = Movie(
      id: 'm',
      name: 'Summer',
      createdAt: DateTime(2026, 12, 4),
      clipIds: const ['a', 'b'],
      style: const MovieStyle(
        showDates: false,
        position: CaptionPosition.top,
        size: CaptionSize.large,
        font: CaptionFont.caveat,
        quality: MovieQuality.hd720,
        orientation: MovieOrientation.portrait,
        speed: 1.75,
      ),
    );
    final back = Movie.fromJson(movie.toJson());
    expect(back.name, 'Summer');
    expect(back.clipIds, ['a', 'b']);
    expect(back.style, movie.style);
  });

  test('unknown or missing settings fall back to the defaults', () {
    final style = MovieStyle.fromJson(const {
      'font': 'comicSans',
      'size': 'huge',
      'showCaptions': false,
    });
    expect(style.font, CaptionFont.sora);
    expect(style.size, CaptionSize.medium);
    expect(style.showCaptions, isFalse);
    expect(style.showDates, isTrue);
    expect(style.orientation, MovieOrientation.landscape);
    expect(style.speed, 1);
    // A speed out of range is brought back into it.
    expect(MovieStyle.fromJson(const {'speed': 9}).speed, MovieStyle.maxSpeed);
    expect(MovieStyle.fromJson(const {'speed': 0.5}).speed, 1);
  });

  test("a portrait movie's frame is the quality turned upright", () {
    const style = MovieStyle(
      quality: MovieQuality.uhd4K,
      orientation: MovieOrientation.portrait,
    );
    expect(style.frameSize, (width: 2160, height: 3840));
    expect(const MovieStyle().frameSize, (width: 1920, height: 1080));
    expect(MovieOrientation.portrait.aspect, 9 / 16);
  });

  test('there are ten caption fonts', () {
    expect(CaptionFont.values, hasLength(10));
  });

  test('a clip is 4K by its long side', () {
    final d = const LocalDate(2026, 1, 1);
    expect(makeClip('a', d, width: 3840, height: 2160).is4K, isTrue);
    expect(makeClip('b', d, width: 2160, height: 3840).is4K, isTrue);
    expect(makeClip('c', d, width: 1920, height: 1080).is4K, isFalse);
  });
}
