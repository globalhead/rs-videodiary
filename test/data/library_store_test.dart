import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rs_videodiary/data/library_store.dart';
import 'package:rs_videodiary/domain/local_date.dart';
import 'package:rs_videodiary/domain/movie.dart';

import '../helpers.dart';

///
/// The JSON file store: saving and loading, a fresh install, and files it
/// can't read.
///
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('rsvd_store');
  });

  tearDown(() async {
    await dir.delete(recursive: true);
  });

  test('a fresh install loads empty', () async {
    final data = await FileLibraryStore(dir).load();
    expect(data.clips, isEmpty);
    expect(data.movies, isEmpty);
  });

  test('saves and loads clips and movies', () async {
    final store = FileLibraryStore(dir);
    await store.save(
      LibraryData(
        clips: [makeClip('a', const LocalDate(2026, 5, 1), caption: 'Hi')],
        movies: [
          Movie(
            id: 'm',
            name: 'May',
            createdAt: DateTime(2026, 5, 2),
            clipIds: const ['a'],
          ),
        ],
      ),
    );
    final data = await FileLibraryStore(dir).load();
    expect(data.clips.single.caption, 'Hi');
    expect(data.movies.single.clipIds, ['a']);
    expect(File('${dir.path}/library.json.tmp').existsSync(), isFalse);
  });

  test('keeps an unreadable file aside and starts empty', () async {
    await File('${dir.path}/library.json').writeAsString('{not json');
    final data = await FileLibraryStore(dir).load();
    expect(data.clips, isEmpty);
    final names = dir.listSync().map((f) => f.uri.pathSegments.last);
    expect(names.any((n) => n.startsWith('library.unreadable.')), isTrue);
    expect(names, isNot(contains('library.json')));
  });

  test('refuses a file from a newer version instead of guessing', () async {
    await File('${dir.path}/library.json')
        .writeAsString('{"schema": 99, "clips": [], "movies": []}');
    final data = await FileLibraryStore(dir).load();
    expect(data.clips, isEmpty);
    expect(
      dir.listSync().any((f) => f.path.contains('library.unreadable.')),
      isTrue,
    );
  });
}
