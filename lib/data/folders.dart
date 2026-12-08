import 'dart:io';

import 'package:path_provider/path_provider.dart';

/* *****************************************
 *
 * Where the app keeps its files.
 *
 * [clips] holds every clip and its thumbnail. It is inside the app's own
 * storage, which the phone's backup includes. [temp] holds picked
 * originals, frame strips and rendered movies until they're not needed.
 *
 */
class Folders {
  ///
  /// Creates the folders object for [root] (library file and clips) and
  /// [temp].
  ///
  Folders({required this.root, required this.temp});

  final Directory root;
  final Directory temp;

  Directory get clips => Directory('${root.path}/clips');

  ///
  /// The app's real folders on the phone, created if missing.
  ///
  static Future<Folders> onDevice() async {
    final support = await getApplicationSupportDirectory();
    final cache = await getTemporaryDirectory();
    final folders = Folders(
      root: support,
      temp: Directory('${cache.path}/rsvd'),
    );
    await folders.ensure();
    return folders;
  }

  ///
  /// Creates the clips and temporary folders when they don't exist yet.
  ///
  Future<void> ensure() async {
    await clips.create(recursive: true);
    await temp.create(recursive: true);
  }

  ///
  /// The full path of a file in the clips folder.
  ///
  String clipPath(String name) => '${clips.path}/$name';

  ///
  /// A new, empty subfolder of [temp] named [name], for one job's files.
  ///
  Future<Directory> freshTemp(String name) async {
    final dir = Directory('${temp.path}/$name');
    if (await dir.exists()) await dir.delete(recursive: true);
    return dir.create(recursive: true);
  }

  ///
  /// How many bytes the app's files take up: the library, the clips and
  /// whatever is in [temp].
  ///
  Future<int> usedBytes() async {
    var total = 0;
    for (final dir in [root, temp]) {
      if (!await dir.exists()) continue;
      await for (final entity in dir.list(recursive: true)) {
        if (entity is File) {
          try {
            total += await entity.length();
          } on FileSystemException {
            // Deleted while counting; it no longer takes space.
          }
        }
      }
    }
    return total;
  }

  ///
  /// Empties [temp]. Run at start-up, when nothing can still need it.
  ///
  Future<void> clearTemp() async {
    if (await temp.exists()) await temp.delete(recursive: true);
    await temp.create(recursive: true);
  }
}
