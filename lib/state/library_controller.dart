import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:rs_video_engine/rs_video_engine.dart';

import '../data/folders.dart';
import '../data/library_store.dart';
import '../domain/app_settings.dart';
import '../domain/clip.dart';
import '../domain/clip_look.dart';
import '../domain/local_date.dart';
import '../domain/movie.dart';
import '../domain/movie_rules.dart';
import '../domain/photo_effect.dart';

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
  /// The app's own settings.
  AppSettings get settings => _data.settings;

  ///
  /// Replaces the app's settings and saves them.
  ///
  Future<void> setSettings(AppSettings settings) async {
    _data = LibraryData(
      clips: _data.clips,
      movies: _data.movies,
      settings: settings,
    );
    notifyListeners();
    await store.save(_data);
  }

  ///
  /// The movies in the order the home screen shows them: newest first,
  /// unless the user has dragged them into another order.
  ///
  List<Movie> get moviesNewestFirst => _data.movies.reversed.toList();

  ///
  /// Moves the movie at [from] to [to], both positions on the home screen
  /// ([moviesNewestFirst]). Doesn't count as working on the movie.
  ///
  Future<void> moveMovie(int from, int to) async {
    if (from == to) return;
    final shown = moviesNewestFirst;
    final movie = shown.removeAt(from);
    shown.insert(to.clamp(0, shown.length), movie);
    await _update(
      LibraryData(clips: _data.clips, movies: shown.reversed.toList()),
    );
  }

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
  /// The shape of [movie]'s frame, width over height; landscape when the
  /// movie isn't known.
  ///
  double _frameOf(Movie? movie) =>
      (movie?.style.orientation ?? MovieOrientation.landscape).aspect;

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
  /// [length]. Its picture and sound are changed by [look], and its text
  /// uses [text]. The clip is kept only in the app; the original is only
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
    ClipLook look = const ClipLook(),
    ClipText text = const ClipText(),
    bool live = false,
  }) async {
    final id = _newId();
    final made = await _makeFiles(
      stem: id,
      media: media,
      start: start,
      length: clampLength(length),
      look: look,
      frame: _frameOf(movieById(movieId)),
    );
    final clip = Clip(
      id: id,
      fileName: '$id.mov',
      thumbnailName: '$id.jpg',
      date: date,
      duration: made.info.duration,
      width: made.info.width,
      height: made.info.height,
      hasAudio: made.info.hasAudio,
      source: source,
      addedAt: now,
      caption: cleanCaption(caption),
      originalId: media.originalId,
      live: live,
      start: media.kind == MediaKind.video && media.originalId != null
          ? start
          : null,
      baseName: made.baseName,
      look: look,
      text: text,
    );
    final movies = [
      for (final m in _data.movies)
        m.id == movieId
            ? m.copyWith(clipIds: appendClips(m.clipIds, [clip.id]))
            : m,
    ];
    await _update(LibraryData(clips: [..._data.clips, clip], movies: movies));
    if (settings.saveClipsToPhotos) {
      // A copy in Photos is a bonus: the clip is kept either way.
      try {
        await engine.saveToPhotos(videoPath(clip), album: AppSettings.album);
      } on Object {
        // Nothing to undo.
      }
    }
    return clip;
  }

  ///
  /// What the clip can be cut again from, copied into [tempDir] where
  /// needed: its original, when it's still in Photos and the app may read
  /// it; otherwise its base, the unchanged part it was cut from. A photo
  /// clip without its photo gets a still of its picture, so its length
  /// can still change.
  ///
  Future<EditSource> editSourceFor(Clip clip, {required String tempDir}) async {
    final originalId = clip.originalId;
    if (originalId != null) {
      final access = await engine.photosAccess();
      if (access == PhotosAccess.full || access == PhotosAccess.limited) {
        List<PickedMedia> copies;
        try {
          copies = await engine.copyOriginals([originalId], tempDir: tempDir);
        } on Object {
          copies = const [];
        }
        if (copies.isNotEmpty) {
          final copy = copies.first;
          final still = copy.stillPath;
          // A Live Photo used as a photo is cut again from its still.
          final media = clip.source == ClipSource.photo && still != null
              ? PickedMedia(
                  path: still,
                  kind: MediaKind.photo,
                  takenAt: copy.takenAt,
                  originalId: copy.originalId,
                )
              : copy;
          return EditSource(
            media: media,
            fromOriginal: true,
            start: media.kind == MediaKind.video
                ? clip.start ?? Duration.zero
                : Duration.zero,
            startKnown: media.kind != MediaKind.video || clip.start != null,
          );
        }
      }
    }
    final base = clip.baseName == null
        ? videoPath(clip)
        : folders.clipPath(clip.baseName!);
    if (clip.source == ClipSource.photo) {
      final still = '$tempDir/still.jpg';
      await engine.stillFrame(source: base, dest: still);
      return EditSource(
        media: PickedMedia(path: still, kind: MediaKind.photo),
        fromOriginal: false,
        start: Duration.zero,
      );
    }
    return EditSource(
      media: PickedMedia(path: base, kind: MediaKind.video),
      fromOriginal: false,
      start: clip.baseOffset,
    );
  }

  ///
  /// Makes the clip [clipId] again from [source] (see [editSourceFor]):
  /// [length] from [start], with [look], and gives it [date], [caption]
  /// and [text]. Its old files are replaced by new ones under a new name,
  /// so nothing shows a stale picture.
  ///
  Future<Clip?> recutClip({
    required String clipId,
    required EditSource source,
    required Duration start,
    required Duration length,
    required ClipLook look,
    required ClipText text,
    required LocalDate date,
    required String caption,
  }) async {
    final clip = clipById(clipId);
    if (clip == null) return null;
    final stem = '${clip.id}-${_newId().substring(0, 6)}';
    final frame = _frameOf(movieOf(clip.id));
    length = clampLength(length);
    final media = source.media;
    String? baseName;
    Duration baseOffset;
    Duration? originalStart;
    MediaInfo info;
    if (source.fromOriginal || media.kind == MediaKind.photo) {
      final made = await _makeFiles(
        stem: stem,
        media: media,
        start: start,
        length: length,
        look: look,
        frame: frame,
      );
      info = made.info;
      baseName = made.baseName;
      baseOffset = Duration.zero;
      originalStart = source.fromOriginal && media.kind == MediaKind.video
          ? start
          : null;
    } else {
      // Cut again from the base, which stays as it is. A clip edited for
      // the first time keeps its current file as its base.
      baseName = clip.baseName ?? '$stem.base.mov';
      if (clip.baseName == null) {
        await File(videoPath(clip)).copy(folders.clipPath(baseName));
      }
      final temp = await folders.freshTemp('recut');
      final plain = look.isPlain;
      final cut = plain
          ? folders.clipPath('$stem.mov')
          : '${temp.path}/cut.mov';
      info = await engine.cutVideo(
        source: folders.clipPath(baseName),
        start: start,
        length: length,
        dest: cut,
        thumbnail: plain
            ? folders.clipPath('$stem.jpg')
            : '${temp.path}/cut.jpg',
      );
      if (!plain) info = await _adjust(cut, info, stem, look, frame);
      baseOffset = start;
      final known = clip.start;
      originalStart = known == null ? null : known - clip.baseOffset + start;
    }
    final edited = Clip(
      id: clip.id,
      fileName: '$stem.mov',
      thumbnailName: '$stem.jpg',
      date: date,
      duration: info.duration,
      width: info.width,
      height: info.height,
      hasAudio: info.hasAudio,
      source: clip.source,
      addedAt: clip.addedAt,
      caption: cleanCaption(caption),
      originalId: clip.originalId,
      live: clip.live,
      sound: clip.sound,
      start: originalStart,
      baseName: baseName,
      baseOffset: baseOffset,
      look: look,
      text: text,
    );
    await _update(
      LibraryData(
        clips: [for (final c in _data.clips) c.id == clipId ? edited : c],
        movies: _data.movies,
      ),
    );
    await _deletePaths([
      videoPath(clip),
      thumbnailPath(clip),
      if (clip.baseName case final old? when old != baseName)
        folders.clipPath(old),
    ]);
    return edited;
  }

  ///
  /// Writes a clip's files under the name [stem]: [length] of [media] from
  /// [start], then changed by [look]. A clip with a plain look is its own
  /// base; otherwise the unchanged cut is kept as `[stem].base.mov`, whose
  /// name is returned. A filled picture is cropped to the [frame] shape.
  ///
  Future<({MediaInfo info, String? baseName})> _makeFiles({
    required String stem,
    required PickedMedia media,
    required Duration start,
    required Duration length,
    required ClipLook look,
    required double frame,
  }) async {
    final plain = look.isPlain;
    final cutName = plain ? '$stem.mov' : '$stem.base.mov';
    final temp = plain ? null : await folders.freshTemp('make');
    final thumbnail = temp == null
        ? folders.clipPath('$stem.jpg')
        : '${temp.path}/base.jpg';
    final info = media.kind == MediaKind.photo
        ? await engine.photoToClip(
            source: media.path,
            length: length,
            dest: folders.clipPath(cutName),
            thumbnail: thumbnail,
          )
        : await engine.cutVideo(
            source: media.path,
            start: start,
            length: length,
            dest: folders.clipPath(cutName),
            thumbnail: thumbnail,
          );
    if (plain) return (info: info, baseName: null);
    return (
      info: await _adjust(folders.clipPath(cutName), info, stem, look, frame),
      baseName: cutName,
    );
  }

  ///
  /// Writes the clip file `[stem].mov` and its thumbnail from the upright
  /// video at [source], whose details are [cut], changed by [look]. A
  /// filled picture is cropped to the [frame] shape.
  ///
  Future<MediaInfo> _adjust(
    String source,
    MediaInfo cut,
    String stem,
    ClipLook look,
    double frame,
  ) {
    final width = look.sideways ? cut.height : cut.width;
    final height = look.sideways ? cut.width : cut.height;
    final sound = look.sound.playedWith(look.effect);
    return engine.adjustClip(
      source: source,
      dest: folders.clipPath('$stem.mov'),
      thumbnail: folders.clipPath('$stem.jpg'),
      quarterTurns: look.quarterTurns,
      flipped: look.flipped,
      colourShift: look.colourShift,
      brilliance: look.brilliance,
      contrast: look.contrast,
      saturation: look.saturation,
      vibrance: look.vibrance,
      vignette: look.vignette,
      volume: look.volume,
      crop: height == 0 ? null : look.cropFor(width / height, frame: frame),
      effect: look.effect == PhotoEffect.none ? null : look.effect.name,
      soundAsset: sound?.asset,
    );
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
  /// Deletes the clips with [ids] and their files at once, and takes them
  /// out of every movie. The originals in Photos are not touched.
  ///
  Future<void> deleteClips(Set<String> ids) async {
    final gone = _data.clips.where((c) => ids.contains(c.id)).toList();
    if (gone.isEmpty) return;
    await _update(
      LibraryData(
        clips: _data.clips.where((c) => !ids.contains(c.id)).toList(),
        movies: [
          for (final m in _data.movies)
            m.copyWith(
              clipIds: m.clipIds.where((c) => !ids.contains(c)).toList(),
            ),
        ],
      ),
    );
    await _deleteFiles(gone);
  }

  ///
  /// Puts a copy of the clip, with its own files, date and caption, at
  /// the end of the movie [movieId]. Returns the copy.
  ///
  Future<Clip?> copyClipToMovie(String clipId, String movieId) async {
    final clip = clipById(clipId);
    if (clip == null || movieById(movieId) == null) return null;
    final copy = await _copyFiles(clip);
    await _update(
      LibraryData(
        clips: [..._data.clips, copy],
        movies: [
          for (final m in _data.movies)
            m.id == movieId
                ? m.copyWith(clipIds: appendClips(m.clipIds, [copy.id]))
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
  /// Makes a new movie called [name] with copies of the movie [id]'s
  /// clips, in the same order, with its settings and cover. Every clip
  /// gets its own files, so the two movies can then be changed apart.
  /// Returns the copy, or null when there's no movie [id].
  ///
  Future<Movie?> duplicateMovie(String id, String name) async {
    final movie = movieById(id);
    if (movie == null) return null;
    final copies = <String, Clip>{};
    for (final clip in clipsOf(movie)) {
      copies[clip.id] = await _copyFiles(clip);
    }
    final cover = copies[movie.coverClipId]?.id;
    final copy = Movie(
      id: _newId(),
      name: cleanName(name).isEmpty ? movie.name : cleanName(name),
      createdAt: now,
      clipIds: [for (final c in copies.values) c.id],
      style: movie.style,
      coverClipId: cover,
    );
    await _update(
      LibraryData(
        clips: [..._data.clips, ...copies.values],
        movies: [..._data.movies, copy],
      ),
    );
    return copy;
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
  /// Makes the clip [clipId] the movie's cover on the home screen.
  ///
  Future<void> setCover(String id, String clipId) =>
      _changeMovie(id, (m) => m.copyWith(coverClipId: clipId));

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
    return changed
        ? LibraryData(clips: clips, movies: movies, settings: data.settings)
        : data;
  }

  ///
  /// A copy of [clip] with a new id and its own copies of the files,
  /// its base included.
  ///
  Future<Clip> _copyFiles(Clip clip) async {
    final id = _newId();
    final base = clip.baseName;
    final copy = clip.copyWith(
      id: id,
      fileName: '$id.mov',
      thumbnailName: '$id.jpg',
      baseName: base == null ? null : '$id.base.mov',
    );
    await File(videoPath(clip)).copy(videoPath(copy));
    final thumbnail = File(thumbnailPath(clip));
    if (await thumbnail.exists()) await thumbnail.copy(thumbnailPath(copy));
    if (base != null) {
      final file = File(folders.clipPath(base));
      if (await file.exists()) {
        await file.copy(folders.clipPath(copy.baseName!));
      }
    }
    return copy;
  }

  ///
  /// Deletes the video, thumbnail and base files of [clips].
  ///
  Future<void> _deleteFiles(Iterable<Clip> clips) async {
    for (final clip in clips) {
      await _deletePaths([
        videoPath(clip),
        thumbnailPath(clip),
        if (clip.baseName case final base?) folders.clipPath(base),
      ]);
    }
  }

  ///
  /// Deletes the files at [paths] that exist.
  ///
  Future<void> _deletePaths(Iterable<String> paths) async {
    for (final path in paths) {
      final file = File(path);
      if (await file.exists()) await file.delete();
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
      settings: previous.settings,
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
  /// The settings are kept as they are; [setSettings] changes them.
  ///
  Future<void> _update(LibraryData data) async {
    _data = _stampChanged(_data, data);
    notifyListeners();
    await store.save(_data);
  }

  ///
  /// A random id, unique enough for one phone's clips and movies.
  ///
  String _newId() =>
      List.generate(12, (_) => _random.nextInt(16).toRadixString(16)).join();
}

/* *****************************************
 *
 * What a clip is cut again from when it's edited: its original, copied
 * in again from Photos, or its base. [start] is where the clip starts in
 * it now; [startKnown] is false for older clips cut from a video before
 * the app kept where they start, which then start at the beginning.
 *
 */
class EditSource {
  ///
  /// Creates the source.
  ///
  const EditSource({
    required this.media,
    required this.fromOriginal,
    required this.start,
    this.startKnown = true,
  });

  final PickedMedia media;
  final bool fromOriginal;
  final Duration start;
  final bool startKnown;
}
