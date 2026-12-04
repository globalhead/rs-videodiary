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

/// The Photos album that gets a backup copy of every new clip.
const clipsAlbum = 'RS Video Diary Clips';

/// The Photos album that rendered movies are saved to.
const moviesAlbum = 'RS Video Diary';

/* *****************************************
 *
 * A clip that was just cut, and how saving its backup copy to Photos went.
 *
 */
class CutOutcome {
  ///
  /// Creates the outcome.
  ///
  const CutOutcome(this.clip, this.backup);

  final Clip clip;
  final AlbumSaveResult backup;
}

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

  /// Newest date first, as the library shows them.
  List<Clip> get clipsNewestFirst =>
      [..._data.clips]..sort((a, b) => compareByDate(b, a));

  /// Newest first, as the home screen lists them.
  List<Movie> get moviesNewestFirst => _data.movies.reversed.toList();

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
  /// The movie's clips in playing order.
  ///
  List<Clip> clipsOf(Movie movie) => [
    for (final id in movie.clipIds) ?clipById(id),
  ];

  ///
  /// The movies that use the clip with [clipId].
  ///
  List<Movie> moviesUsing(String clipId) =>
      _data.movies.where((m) => m.clipIds.contains(clipId)).toList();

  ///
  /// Where the clip's video file is.
  ///
  String videoPath(Clip clip) => folders.clipPath(clip.fileName);

  ///
  /// Where the clip's thumbnail is.
  ///
  String thumbnailPath(Clip clip) => folders.clipPath(clip.thumbnailName);

  ///
  /// Reads the saved library and movies.
  ///
  Future<void> load() async {
    _data = await store.load();
    _loaded = true;
    notifyListeners();
  }

  ///
  /// Cuts a clip from [media] and adds it to the library, and to the movie
  /// [intoMovieId] when given. A video is cut from [start] for [seconds],
  /// or less when it's shorter; a photo shows for [seconds]. Then a backup
  /// copy goes to the Photos album.
  ///
  Future<CutOutcome> cutClip({
    required PickedMedia media,
    required ClipSource source,
    required Duration start,
    required int seconds,
    required LocalDate date,
    required String caption,
    String? intoMovieId,
  }) async {
    final id = _newId();
    final fileName = '$id.mov';
    final thumbnailName = '$id.jpg';
    final length = Duration(
      seconds: seconds.clamp(Clip.minSeconds, Clip.maxSeconds),
    );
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
    );
    final movies = [
      for (final m in _data.movies)
        m.id == intoMovieId
            ? m.copyWith(clipIds: insertByDate(m.clipIds, _clipMap(), [clip]))
            : m,
    ];
    await _update(LibraryData(clips: [..._data.clips, clip], movies: movies));
    final backup = await _backUp(clip);
    return CutOutcome(clip, backup);
  }

  ///
  /// Changes the clip's [date] and [caption]. The caption is cleaned the
  /// same way as when the clip was cut.
  ///
  Future<void> editClip(String id, {LocalDate? date, String? caption}) async {
    await _update(
      LibraryData(
        clips: [
          for (final c in _data.clips)
            c.id == id
                ? c.copyWith(
                    date: date,
                    caption: caption == null ? null : cleanCaption(caption),
                  )
                : c,
        ],
        movies: _data.movies,
      ),
    );
  }

  ///
  /// Deletes the clip from the library and from every movie that uses it,
  /// then deletes its files. The backup copy in Photos stays.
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
    for (final path in [videoPath(clip), thumbnailPath(clip)]) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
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
  /// Deletes the movie. Its clips stay in the library.
  ///
  Future<void> deleteMovie(String id) async {
    await _update(
      LibraryData(
        clips: _data.clips,
        movies: _data.movies.where((m) => m.id != id).toList(),
      ),
    );
  }

  ///
  /// Replaces the movie's settings.
  ///
  Future<void> setStyle(String id, MovieStyle style) =>
      _changeMovie(id, (m) => m.copyWith(style: style));

  ///
  /// Adds library clips to the movie, each after the last clip with the
  /// same or an earlier date.
  ///
  Future<void> addClipsToMovie(String id, Iterable<String> clipIds) {
    final map = _clipMap();
    final clips = [for (final c in clipIds) ?map[c]];
    return _changeMovie(
      id,
      (m) => m.copyWith(clipIds: insertByDate(m.clipIds, map, clips)),
    );
  }

  ///
  /// Takes the clip out of the movie. It stays in the library and in every
  /// other movie.
  ///
  Future<void> removeClipFromMovie(String id, String clipId) => _changeMovie(
    id,
    (m) => m.copyWith(clipIds: m.clipIds.where((c) => c != clipId).toList()),
  );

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
  /// Saves a copy of the new clip to the clips album. A failure there never
  /// loses the clip itself, so it is reported, not thrown.
  ///
  Future<AlbumSaveResult> _backUp(Clip clip) async {
    try {
      return await engine.saveToAlbum(videoPath(clip), album: clipsAlbum);
    } on Object {
      return AlbumSaveResult.notAllowed;
    }
  }

  ///
  /// The clips by id.
  ///
  Map<String, Clip> _clipMap() => {for (final c in _data.clips) c.id: c};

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
    _data = data;
    notifyListeners();
    await store.save(data);
  }

  ///
  /// A random id, unique enough for one phone's clips and movies.
  ///
  String _newId() =>
      List.generate(12, (_) => _random.nextInt(16).toRadixString(16)).join();
}
