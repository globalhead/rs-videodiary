import 'package:flutter_test/flutter_test.dart';
import 'package:rs_videodiary/domain/clip.dart';
import 'package:rs_videodiary/domain/local_date.dart';
import 'package:rs_videodiary/domain/movie.dart';
import 'package:rs_videodiary/domain/movie_rules.dart';

import '../helpers.dart';

///
/// The movie rules: where added clips go, moving clips, the 4K rule, and
/// how long a cut clip is and where it may start.
///
void main() {
  final a = makeClip('a', const LocalDate(2026, 1, 1));
  final b = makeClip('b', const LocalDate(2026, 1, 5));
  final c = makeClip('c', const LocalDate(2026, 1, 9));
  final library = {
    for (final x in [a, b, c]) x.id: x,
  };

  group('insertByDate', () {
    test('keeps a movie in date order in date order', () {
      expect(insertByDate(['a', 'c'], library, [b]), ['a', 'b', 'c']);
      expect(insertByDate([], library, [c, a, b]), ['a', 'b', 'c']);
    });

    test('puts a clip after others of the same day', () {
      final same = makeClip(
        'd',
        const LocalDate(2026, 1, 5),
        addedAt: DateTime(2026, 12, 2),
      );
      expect(insertByDate(['a', 'b', 'c'], {...library, 'd': same}, [same]), [
        'a',
        'b',
        'd',
        'c',
      ]);
    });

    test('goes after the last earlier clip in a reordered movie', () {
      // The user moved c to the front; a new clip from 7 Jan goes after b.
      final d = makeClip('d', const LocalDate(2026, 1, 7));
      expect(insertByDate(['c', 'a', 'b'], {...library, 'd': d}, [d]), [
        'c',
        'a',
        'b',
        'd',
      ]);
    });

    test('skips clips already in the movie', () {
      expect(insertByDate(['a', 'b'], library, [a, b]), ['a', 'b']);
    });

    test('puts the earliest clip first', () {
      final early = makeClip('e', const LocalDate(2025, 6, 1));
      expect(insertByDate(['a', 'b'], {...library, 'e': early}, [early]), [
        'e',
        'a',
        'b',
      ]);
    });
  });

  test('moveClip moves one clip and keeps the rest in order', () {
    expect(moveClip(['a', 'b', 'c', 'd'], 0, 2), ['b', 'c', 'a', 'd']);
    expect(moveClip(['a', 'b', 'c', 'd'], 3, 0), ['d', 'a', 'b', 'c']);
    expect(moveClip(['a', 'b'], 1, 1), ['a', 'b']);
  });

  group('4K', () {
    test('is offered only when a clip is 4K', () {
      expect(availableQualities([a, b]), [
        MovieQuality.hd720,
        MovieQuality.hd1080,
      ]);
      final big = makeClip(
        'k',
        const LocalDate(2026, 1, 1),
        width: 2160,
        height: 3840,
      );
      expect(availableQualities([a, big]), contains(MovieQuality.uhd4K));
    });

    test('falls back to 1080p once no clip is 4K', () {
      const style = MovieStyle(quality: MovieQuality.uhd4K);
      expect(effectiveQuality(style, [a]), MovieQuality.hd1080);
      const small = MovieStyle(quality: MovieQuality.hd720);
      expect(effectiveQuality(small, [a]), MovieQuality.hd720);
    });
  });

  group('cutting', () {
    test('uses the chosen length, or all of a shorter original', () {
      expect(
        cutLength(const Duration(seconds: 30), const Duration(seconds: 5)),
        const Duration(seconds: 5),
      );
      expect(
        cutLength(
          const Duration(milliseconds: 2500),
          const Duration(seconds: 5),
        ),
        const Duration(milliseconds: 2500),
      );
    });

    test('lengths go in half seconds up to 5, then whole seconds', () {
      expect(Clip.lengths.take(4).map((d) => d.inMilliseconds), [
        1000,
        1500,
        2000,
        2500,
      ]);
      expect(Clip.lengths.skip(8).take(3).map((d) => d.inMilliseconds), [
        5000,
        6000,
        7000,
      ]);
      expect(Clip.lengths.last, const Duration(seconds: 20));
      expect(Clip.lengths, hasLength(24));
    });

    test('keeps the length between 1 and 20 seconds', () {
      expect(
        cutLength(const Duration(minutes: 5), Duration.zero),
        const Duration(seconds: 1),
      );
      expect(
        cutLength(const Duration(minutes: 5), const Duration(seconds: 99)),
        const Duration(seconds: 20),
      );
    });

    test('keeps the start inside the original', () {
      const original = Duration(seconds: 10);
      const length = Duration(seconds: 3);
      expect(
        clampStart(const Duration(seconds: 9), original, length),
        const Duration(seconds: 7),
      );
      expect(
        clampStart(const Duration(seconds: -1), original, length),
        Duration.zero,
      );
      expect(
        clampStart(const Duration(seconds: 2), original, length),
        const Duration(seconds: 2),
      );
      expect(latestStart(const Duration(seconds: 2), length), Duration.zero);
    });
  });

  test('totalDuration adds up the clips', () {
    expect(
      totalDuration([a, makeClip('x', a.date, seconds: 4)]),
      const Duration(seconds: 5),
    );
  });
}
