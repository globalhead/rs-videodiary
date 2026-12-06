import 'clip.dart';
import 'movie.dart';

///
/// The movie's order after adding [added]: each new clip goes after the
/// last clip with the same or an earlier date, so a movie in date order
/// stays in date order. Clips already in the movie are skipped.
///
List<String> insertByDate(
  List<String> order,
  Map<String, Clip> clips,
  Iterable<Clip> added,
) {
  final result = [...order];
  final fresh = added.where((c) => !result.contains(c.id)).toList()
    ..sort(compareByDate);
  for (final clip in fresh) {
    var at = result.length;
    while (at > 0) {
      final before = clips[result[at - 1]];
      // A clip that can't be found has no date; step over it.
      if (before != null && !before.date.isAfter(clip.date)) break;
      at--;
    }
    result.insert(at, clip.id);
  }
  return result;
}

///
/// Orders clips by date, and clips of the same day by when they were added.
///
int compareByDate(Clip a, Clip b) {
  final byDate = a.date.compareTo(b.date);
  return byDate != 0 ? byDate : a.addedAt.compareTo(b.addedAt);
}

///
/// The order after dragging the clip at [from] to [to]. Both are positions
/// in [order]; [to] is where the clip ends up.
///
List<String> moveClip(List<String> order, int from, int to) {
  if (from == to) return order;
  final result = [...order];
  final id = result.removeAt(from);
  result.insert(to.clamp(0, result.length), id);
  return result;
}

///
/// The qualities a movie made of [clips] can be rendered at. 4K is offered
/// only when at least one clip is 4K, because scaling smaller clips up only
/// makes the file bigger, not sharper.
///
List<MovieQuality> availableQualities(Iterable<Clip> clips) => [
  MovieQuality.hd720,
  MovieQuality.hd1080,
  if (clips.any((c) => c.is4K)) MovieQuality.uhd4K,
];

///
/// The quality to render at: the movie's choice, or 1080p when it asks for
/// 4K and no clip is 4K any more.
///
MovieQuality effectiveQuality(MovieStyle style, Iterable<Clip> clips) =>
    availableQualities(clips).contains(style.quality)
    ? style.quality
    : MovieQuality.hd1080;

///
/// How long the movie made of [clips] plays.
///
Duration totalDuration(Iterable<Clip> clips) =>
    clips.fold(Duration.zero, (sum, c) => sum + c.duration);

///
/// The clip's length for a [chosen] length: the chosen length, kept
/// within [Clip.shortest] and [Clip.longest], or the whole original when
/// it's shorter.
///
Duration cutLength(Duration original, Duration chosen) {
  final length = clampLength(chosen);
  return original < length ? original : length;
}

///
/// [chosen] kept within [Clip.shortest] and [Clip.longest].
///
Duration clampLength(Duration chosen) => chosen < Clip.shortest
    ? Clip.shortest
    : chosen > Clip.longest
    ? Clip.longest
    : chosen;

///
/// The latest point a clip of [length] can start at in [original].
///
Duration latestStart(Duration original, Duration length) {
  final latest = original - length;
  return latest.isNegative ? Duration.zero : latest;
}

///
/// [start] moved, if needed, so a clip of [length] fits inside [original].
///
Duration clampStart(Duration start, Duration original, Duration length) {
  final latest = latestStart(original, length);
  if (start.isNegative) return Duration.zero;
  return start > latest ? latest : start;
}
