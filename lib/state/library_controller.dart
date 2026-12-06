import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:rs_video_engine/rs_video_engine.dart';

import '../data/folders.dart';
import '../data/library_store.dart';
import '../domain/clip.dart';
import '../domain/local_date.dart';
import '../domain/movie.dart';
import '../domain/movie_rules.dart';

/// The name of the movie that collects clips from before every clip
/// belonged to a movie. The same word in English and German.
const looseClipsMovie = 'Clips';

/* *****************************************
 *
 * The one place that changes the library and the movies.
 *
 * Every change is saved straight away. Clip files are written by the
 * [VideoEngine] into the clips folder and deleted here with their clip.
 *
 */
class LibraryController extends ChangeNotifier {
  ///
  /// Creates the controller. Tests pass their own [clock] and [random] so
  /// dates and ids are predictable.
  ///
  LibraryController({
    required this.store,
    required this.engine,
    required this.folders,
    required this.localeName,
    DateTime Function()? clock,
    math.Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? math.Random();

  final LibraryStore store;
  final VideoEngine engine;
  final Folders folders;
  final DateTime Function() _clock;

  /// The phone's locale, such as `de_DE`. Decides how dates are written.
  String localeName;
  final math.Random _random;

  LibraryData _data = LibraryData.empty;
  bool _loaded = false;

  bool get isLoaded => _loaded;

  DateTime get now => _clock();
  LocalDate get today => LocalDate.fromDateTime(_clock());

  /// Newest first, as the home screen lists them.
  List<Movie> get moviesNewestFirst => _data.movies.reversed.toList();

  ///
  /// The movies, the one last worked on first.
  ///
  List<Movie> get moviesRecentFirst =>
      moviesNewestFirst
        ..sort((a, b) => b.lastWorkedOn.compareTo(a.lastWorkedOn));

  ///
  /// The clip with [id], or null when it was deleted.
  ///
  Clip? clipById(String id) => _data.clips.where((c) => c.id == id).firstOrNull;

  ///
  /// The movie with [id], or null when it was deleted.
  ///
  Movie? movieById(String id) =>
      _data.movies.where((m) => m.id == id).firstOrNull;

  ///
  /// The movie's clips in playing order, or only those in [only].
  ///
  List<Clip> clipsOf(Movie movie, {Set<String>? only}) => [
    for (final id in movie.clipIds)
      if (only == null || only.contains(id)) ?clipById(id),
  ];

  ///
  /// The Photos ids of the originals the movie's clips were cut from.
  ///
  Set<String> originalsIn(Movie movie) => {
    for (final clip in clipsOf(movie)) ?clip.originalId,
  };

  ///
  /// The movie the clip with [clipId] belongs to, or null.
  ///
  Movie? movieOf(String clipId) =>
      _data.movies.where((m) => m.clipIds.contains(clipId)).firstOrNull;

  ///
  /// Where the clip's video file is.
  ///
  String videoPath(Clip clip) => folders.clipPath(clip.fileName);

  ///
  /// Where the clip's thumbnail is.
  ///
  String thumbnailPath(Clip clip) => folders.clipPath(clip.thumbnailName);

  ///
  /// Reads the saved movies and their clips.
  ///
  /// Every clip belongs to exactly one movie. Data from before that rule
  /// is put right once: a clip used in several movies gets its own copy
  /// for each, and clips in no movie go into a new movie called "Clips",
  /// so none are lost.
  ///
  Future<void> load() async {
    final data = await store.load();
    final fixed = await _oneMoviePerClip(data);
    _data = fixed;
    _loaded = true;
    notifyListeners();
    if (!identical(fixed, data)) await store.save(fixed);
  }

  ///
  /// Cuts a clip from [media] into the movie [movieId], after the last
  /// clip with the same or an earlier date. A video is cut from [start]
  /// for [length], or less when it's shorter; a photo shows for
  /// [length]. The clip is kept only in the app; the original is only
  /// read.
  ///
  Future<Clip> cutClip({
    required PickedMedia media,
    required ClipSource source,
    required Duration start,
    required Duration length,
    required LocalDate date,
    required String caption,
    required String movieId,
  }) async {
    final id = _newId();
    final fileName = '$id.mov';
    final thumbnailName = '$id.jpg';
    length = clampLength(length);
    final info = media.kind == MediaKind.photo
        ? await engine.photoToClip(
            source: media.path,
            length: length,
            dest: folders.clipPath(fileName),
            thumbnail: folders.clipPath(thumbnailName),
          )
        : await engine.cutVideo(
            source: media.path,
            start: start,
            length: length,
            dest: folders.clipPath(fileName),
            thumbnail: folders.clipPath(thumbnailName),
          );
    final clip = Clip(
      id: id,
      fileName: fileName,
      thumbnailName: thumbnailName,
      date: date,
      duration: info.duration,
      width: info.width,
      height: info.height,
      hasAudio: info.hasAudio,
      source: source,
      addedAt: now,
      caption: cleanCaption(caption),
      originalId: media.originalId,
    );
    final movies = [
      for (final m in _data.movies)
        m.id == movieId
            ? m.copyWith(clipIds: insertByDate(m.clipIds, _clipMap(), [clip]))
            : m,
    ];
    await _update(LibraryData(clips: [..._data.clips, clip], movies: movies));
    return clip;
  }

  ///
  /// Changes the clip's [date], [caption] or [sound]. The caption is
  /// cleaned the same way as when the clip was cut.
  ///
  Future<void> editClip(
    String id, {
    LocalDate? date,
    String? caption,
    bool? sound,
  }) async {
    await _update(
      LibraryData(
        clips: [
          for (final c in _data.clips)
            c.id == id
                ? c.copyWith(
                    date: date,
                    caption: caption == null ? null : cleanCaption(caption),
                    sound: sound,
                  )
                : c,
        ],
        movies: _data.movies,
      ),
    );
  }

  ///
  /// Deletes the clip from its movie, and its files with it.
  ///
  Future<void> deleteClip(String id) async {
    final clip = clipById(id);
    if (clip == null) return;
    await _update(
      LibraryData(
        clips: _data.clips.where((c) => c.id != id).toList(),
        movies: [
          for (final m in _data.movies)
            m.copyWith(clipIds: m.clipIds.where((c) => c != id).toList()),
        ],
      ),
    );
    await _deleteFiles([clip]);
  }

  ///
  /// Puts a copy of the clip, with its own files, date and caption, into
  /// the movie [movieId], after the last clip with the same or an earlier
  /// date. Returns the copy.
  ///
  Future<Clip?> copyClipToMovie(String clipId, String movieId) async {
    final clip = clipById(clipId);
    if (clip == null || movieById(movieId) == null) return null;
    final copy = await _copyFiles(clip);
    final map = {..._clipMap(), copy.id: copy};
    await _update(
      LibraryData(
        clips: [..._data.clips, copy],
        movies: [
          for (final m in _data.movies)
            m.id == movieId
                ? m.copyWith(clipIds: insertByDate(m.clipIds, map, [copy]))
                : m,
        ],
      ),
    );
    return copy;
  }

  ///
  /// Puts a copy of the clip into each of the movies [movieIds], as
  /// [copyClipToMovie] does, and returns the movies that got one.
  ///
  Future<List<Movie>> postClipToMovies(
    String clipId,
    Iterable<String> movieIds,
  ) async {
    final posted = <Movie>[];
    for (final id in movieIds) {
      try {
        final copy = await copyClipToMovie(clipId, id);
        if (copy != null) posted.add(movieById(id)!);
      } on FileSystemException {
        // Leave this movie out; the others still get their copy.
      }
    }
    return posted;
  }

  ///
  /// Makes a new, empty movie called [name] and returns it.
  ///
  Future<Movie> createMovie(String name) async {
    final movie = Movie(id: _newId(), name: cleanName(name), createdAt: now);
    await _update(
      LibraryData(clips: _data.clips, movies: [..._data.movies, movie]),
    );
    return movie;
  }

  ///
  /// Renames the movie. A blank name keeps the old one.
  ///
  Future<void> renameMovie(String id, String name) async {
    final clean = cleanName(name);
    if (clean.isEmpty) return;
    await _changeMovie(id, (m) => m.copyWith(name: clean));
  }

  ///
  /// Deletes the movie with its clips and their files.
  ///
  Future<void> deleteMovie(String id) async {
    final movie = movieById(id);
    if (movie == null) return;
    final gone = clipsOf(movie);
    final ids = movie.clipIds.toSet();
    await _update(
      LibraryData(
        clips: _data.clips.where((c) => !ids.contains(c.id)).toList(),
        movies: _data.movies.where((m) => m.id != id).toList(),
      ),
    );
    await _deleteFiles(gone);
  }

  ///
  /// Replaces the movie's settings.
  ///
  Future<void> setStyle(String id, MovieStyle style) =>
      _changeMovie(id, (m) => m.copyWith(style: style));

  ///
  /// Moves the clip at [from] to [to] in the movie's order.
  ///
  Future<void> moveClipInMovie(String id, int from, int to) => _changeMovie(
    id,
    (m) => m.copyWith(clipIds: moveClip(m.clipIds, from, to)),
  );

  ///
  /// A caption with spaces trimmed, cut to [Clip.maxCaptionLength]
  /// characters, so it is never longer than the field allows.
  ///
  static String cleanCaption(String caption) =>
      _cut(caption.trim(), Clip.maxCaptionLength);

  ///
  /// A movie name with spaces trimmed and cut to [Movie.maxNameLength].
  ///
  static String cleanName(String name) =>
      _cut(name.trim(), Movie.maxNameLength);

  ///
  /// [text] cut to [max] characters, counting what people see as one
  /// character (such as an emoji) as one.
  ///
  static String _cut(String text, int max) {
    final runes = text.runes;
    if (runes.length <= max) return text;
    return String.fromCharCodes(runes.take(max)).trim();
  }

  ///
  /// The clips by id.
  ///
  Map<String, Clip> _clipMap() => {for (final c in _data.clips) c.id: c};

  ///
  /// [data] with every clip in exactly one movie (see [load]), or [data]
  /// itself when nothing needed fixing.
  ///
  Future<LibraryData> _oneMoviePerClip(LibraryData data) async {
    final byId = {for (final c in data.clips) c.id: c};
    final used = <String>{};
    final clips = <Clip>[];
    final movies = <Movie>[];
    var changed = false;
    for (final movie in data.movies) {
      final ids = <String>[];
      for (final id in movie.clipIds) {
        final clip = byId[id];
        if (clip == null) {
          changed = true;
        } else if (used.add(id)) {
          clips.add(clip);
          ids.add(id);
        } else {
          final copy = await _copyFiles(clip);
          clips.add(copy);
          ids.add(copy.id);
          changed = true;
        }
      }
      movies.add(changed ? movie.copyWith(clipIds: ids) : movie);
    }
    final loose = data.clips.where((c) => !used.contains(c.id)).toList()
      ..sort(compareByDate);
    if (loose.isNotEmpty) {
      clips.addAll(loose);
      movies.add(
        Movie(
          id: _newId(),
          name: looseClipsMovie,
          createdAt: now,
          clipIds: [for (final c in loose) c.id],
        ),
      );
      changed = true;
    }
    return changed ? LibraryData(clips: clips, movies: movies) : data;
  }

  ///
  /// A copy of [clip] with a new id and its own copies of the files.
  ///
  Future<Clip> _copyFiles(Clip clip) async {
    final id = _newId();
    final copy = clip.copyWithFiles(
      id: id,
      fileName: '$id.mov',
      thumbnailName: '$id.jpg',
    );
    await File(videoPath(clip)).copy(videoPath(copy));
    final thumbnail = File(thumbnailPath(clip));
    if (await thumbnail.exists()) await thumbnail.copy(thumbnailPath(copy));
    return copy;
  }

  ///
  /// Deletes the video and thumbnail files of [clips].
  ///
  Future<void> _deleteFiles(Iterable<Clip> clips) async {
    for (final clip in clips) {
      for (final path in [videoPath(clip), thumbnailPath(clip)]) {
        final file = File(path);
        if (await file.exists()) await file.delete();
      }
    }
  }

  ///
  /// [next] with each movie that differs from [previous], or whose clips
  /// did, marked as changed now. A movie that changes is a new object, and
  /// so is a clip; unchanged ones are passed along as they are.
  ///
  LibraryData _stampChanged(LibraryData previous, LibraryData next) {
    final oldMovies = {for (final m in previous.movies) m.id: m};
    final oldClips = {for (final c in previous.clips) c.id: c};
    final newClips = {for (final c in next.clips) c.id: c};
    final at = now;
    return LibraryData(
      clips: next.clips,
      movies: [
        for (final m in next.movies)
          identical(oldMovies[m.id], m) &&
                  m.clipIds.every((id) => identical(oldClips[id], newClips[id]))
              ? m
              : m.copyWith(changedAt: at),
      ],
    );
  }

  ///
  /// Applies [change] to the movie with [id] and saves.
  ///
  Future<void> _changeMovie(String id, Movie Function(Movie) change) => _update(
    LibraryData(
      clips: _data.clips,
      movies: [for (final m in _data.movies) m.id == id ? change(m) : m],
    ),
  );

  ///
  /// Makes [data] the current state, tells the screens, and saves it.
  ///
  Future<void> _update(LibraryData data) async {
    _data = _stampChanged(_data, data);
    notifyListeners();
    await store.save(data);
  }

  ///
  /// A random id, unique enough for one phone's clips and movies.
  ///
  String _newId() =>
      List.generate(12, (_) => _random.nextInt(16).toRadixString(16)).join();
}
