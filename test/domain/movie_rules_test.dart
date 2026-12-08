import 'package:flutter_test/flutter_test.dart';
import 'package:rs_videodiary/domain/clip.dart';
import 'package:rs_videodiary/domain/local_date.dart';
import 'package:rs_videodiary/domain/movie.dart';
import 'package:rs_videodiary/domain/movie_rules.dart';

import '../helpers.dart';

///
/// The movie rules: added clips go at the end, moving clips, the 4K rule, and
/// how long a cut clip is and where it may start.
///
void main() {
  final a = makeClip('a', const LocalDate(2026, 1, 1));
  final b = makeClip('b', const LocalDate(2026, 1, 5));
  final c = makeClip('c', const LocalDate(2026, 1, 9));
  group('appendClips', () {
    test('adds new clips at the end, whatever their date', () {
      // c is the latest; a and b, from earlier days, still go after it.
      expect(appendClips(['c'], ['a', 'b']), ['c', 'a', 'b']);
      expect(appendClips([], ['b', 'a']), ['b', 'a']);
    });

    test('leaves clips already in the movie where they are', () {
      expect(appendClips(['a', 'b'], ['a', 'c']), ['a', 'b', 'c']);
    });
  });

  test('compareByDate orders by day, then by when added', () {
    final same = makeClip(
      'd',
      const LocalDate(2026, 1, 5),
      addedAt: DateTime(2026, 12, 2),
    );
    final sorted = [c, same, a, b]..sort(compareByDate);
    expect(sorted.map((x) => x.id), ['a', 'b', 'd', 'c']);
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

  test('coverClip is the chosen clip while it stays, else the first', () {
    final b = makeClip('b', a.date);
    final movie = Movie(id: 'm', name: 'M', createdAt: DateTime(2026));
    expect(coverClip(movie, const []), isNull);
    expect(coverClip(movie, [a, b]), a);
    final chosen = movie.copyWith(coverClipId: 'b');
    expect(coverClip(chosen, [a, b]), b);
    expect(coverClip(chosen, [a]), a);
    expect(Movie.fromJson(chosen.toJson()).coverClipId, 'b');
  });

  test('totalDuration adds up the clips', () {
    expect(
      totalDuration([a, makeClip('x', a.date, seconds: 4)]),
      const Duration(seconds: 5),
    );
  });

  test('the movie gets shorter as its speed goes up', () {
    final clips = [a, makeClip('x', a.date, seconds: 5)];
    expect(
      movieLength(const MovieStyle(speed: 2), clips),
      const Duration(seconds: 3),
    );
    expect(movieLength(const MovieStyle(), clips), const Duration(seconds: 6));
  });
}
