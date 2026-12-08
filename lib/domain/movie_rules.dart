import 'clip.dart';
import 'movie.dart';

///
/// The movie's order after adding [added] at the end, in the order given.
/// Clips already in the movie stay where they are.
///
List<String> appendClips(List<String> order, Iterable<String> added) => [
  ...order,
  for (final id in {...added})
    if (!order.contains(id)) id,
];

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
/// The clip that shows [movie] on the home screen, out of its [clips] in
/// order: the chosen cover while it's still in the movie, otherwise the
/// first clip. Null when the movie has no clips.
///
Clip? coverClip(Movie movie, List<Clip> clips) {
  if (clips.isEmpty) return null;
  for (final clip in clips) {
    if (clip.id == movie.coverClipId) return clip;
  }
  return clips.first;
}

///
/// How long the movie made of [clips] plays.
///
Duration totalDuration(Iterable<Clip> clips) =>
    clips.fold(Duration.zero, (sum, c) => sum + c.duration);

///
/// How long the rendered movie of [clips] is at [style]'s playback speed.
///
Duration movieLength(MovieStyle style, Iterable<Clip> clips) =>
    totalDuration(clips) * (1 / style.speed);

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
