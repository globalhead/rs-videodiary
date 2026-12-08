import 'dart:convert';
import 'dart:io';

import '../domain/app_settings.dart';
import '../domain/clip.dart';
import '../domain/movie.dart';

/* *****************************************
 *
 * Everything the app keeps apart from the video files: the clips in the
 * library, the movies made from them, and the app's settings.
 *
 */
class LibraryData {
  ///
  /// Creates the data. With no arguments it is the empty state of a fresh
  /// install.
  ///
  const LibraryData({
    this.clips = const [],
    this.movies = const [],
    this.settings = const AppSettings(),
  });

  static const LibraryData empty = LibraryData();

  /// In the order they were added.
  final List<Clip> clips;

  /// In the order they were made.
  final List<Movie> movies;

  final AppSettings settings;
}

/* *****************************************
 *
 * Saves and loads [LibraryData].
 *
 */
abstract class LibraryStore {
  ///
  /// Reads what was saved, or the empty state when nothing was.
  ///
  Future<LibraryData> load();

  ///
  /// Replaces what was saved with [data].
  ///
  Future<void> save(LibraryData data);
}

/* *****************************************
 *
 * Keeps [LibraryData] in one JSON file next to the clips folder.
 *
 * Each save writes a temporary file and renames it over the old one, so a
 * crash halfway through a save leaves the previous version intact.
 *
 */
class FileLibraryStore implements LibraryStore {
  ///
  /// Creates a store that keeps its file in [directory].
  ///
  FileLibraryStore(this.directory);

  final Directory directory;

  /// Bump when the file layout changes, and teach [_decode] the old one.
  static const int schemaVersion = 1;

  File get _file => File('${directory.path}/library.json');
  File get _temp => File('${directory.path}/library.json.tmp');

  ///
  /// Reads the file. An unreadable file is kept aside for inspection
  /// instead of being overwritten by the next save, and the app starts
  /// empty so it still opens.
  ///
  @override
  Future<LibraryData> load() async {
    if (!await _file.exists()) return LibraryData.empty;
    final text = await _file.readAsString();
    try {
      return _decode(text);
    } on Object {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await _file.rename('${directory.path}/library.unreadable.$stamp.json');
      return LibraryData.empty;
    }
  }

  ///
  /// Writes [data] to a temporary file, then renames it over the real one,
  /// so the real file is always either the old or the new version.
  ///
  @override
  Future<void> save(LibraryData data) async {
    await directory.create(recursive: true);
    final json = jsonEncode({
      'schema': schemaVersion,
      'clips': [for (final c in data.clips) c.toJson()],
      'movies': [for (final m in data.movies) m.toJson()],
      'settings': data.settings.toJson(),
    });
    await _temp.writeAsString(json, flush: true);
    await _temp.rename(_file.path);
  }

  ///
  /// Turns the file's text back into data. Throws for a file written by a
  /// newer version of the app, rather than guessing at its layout.
  ///
  /// Sound used to be one switch per movie; a movie saved with it off has
  /// its clips' sound turned off instead.
  ///
  LibraryData _decode(String text) {
    final json = jsonDecode(text) as Map<String, Object?>;
    final schema = json['schema'] as int? ?? 1;
    if (schema > schemaVersion) {
      throw FormatException('Saved by a newer version (schema $schema)');
    }
    List<Object?> list(String key) => (json[key] as List<Object?>?) ?? const [];
    final silent = <Object?>{
      for (final m in list('movies').cast<Map<String, Object?>>())
        if ((m['style'] as Map<String, Object?>?)?['sound'] == false)
          ...?(m['clipIds'] as List<Object?>?),
    };
    return LibraryData(
      clips: [
        for (final c in list('clips').cast<Map<String, Object?>>())
          silent.contains(c['id']) && c['sound'] == null
              ? Clip.fromJson(c).copyWith(sound: false)
              : Clip.fromJson(c),
      ],
      movies: [
        for (final m in list('movies'))
          Movie.fromJson(m! as Map<String, Object?>),
      ],
      settings: AppSettings.fromJson(
        (json['settings'] as Map<String, Object?>?) ?? const {},
      ),
    );
  }
}

/* *****************************************
 *
 * Keeps [LibraryData] in memory only, for tests.
 *
 */
class MemoryLibraryStore implements LibraryStore {
  ///
  /// Creates a store that starts with [data].
  ///
  MemoryLibraryStore([this.data = LibraryData.empty]);

  LibraryData data;
  int saveCount = 0;

  ///
  /// Returns the data held in memory.
  ///
  @override
  Future<LibraryData> load() async => data;

  ///
  /// Keeps [data] and counts the save, so tests can check it happened.
  ///
  @override
  Future<void> save(LibraryData data) async {
    this.data = data;
    saveCount++;
  }
}
