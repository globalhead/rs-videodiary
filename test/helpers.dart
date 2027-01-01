import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter/widgets.dart';
import 'package:rs_video_engine/rs_video_engine.dart';
import 'package:rs_videodiary/data/folders.dart';
import 'package:rs_videodiary/data/library_store.dart';
import 'package:rs_videodiary/domain/clip.dart';
import 'package:rs_videodiary/domain/local_date.dart';
import 'package:rs_videodiary/state/library_controller.dart';

/* *****************************************
 *
 * A clock the tests can move, so "now" is whatever a test needs.
 *
 */
class FakeClock {
  ///
  /// Creates the clock, stopped at [now].
  ///
  FakeClock(this.now);

  DateTime now;

  ///
  /// The clock's current time, so the clock can be passed as a function.
  ///
  DateTime call() => now;
}

/* *****************************************
 *
 * A [VideoEngine] that does no video work: it writes small placeholder
 * files where real clips would go and remembers every call.
 *
 */
class FakeVideoEngine implements VideoEngine {
  /// What the next picker or camera call returns.
  List<PickedMedia> picked = const [];
  PickedMedia? recorded;

  /// What saving to Photos answers.
  bool photosAllowed = true;

  /// The size the fake clips claim to have.
  int width = 1920;
  int height = 1080;

  /// When set, cutting throws, as a broken file would.
  bool failCuts = false;

  /// When set, rendering throws [RenderCancelled].
  bool cancelRenders = false;

  /// When set, rendering fails with this message, as the iPhone's
  /// exporter would.
  String? failRenders;

  final List<String> calls = [];
  final List<String> saved = [];
  RenderJob? lastJob;

  /// What each file written so far holds, by path.
  final written = <String, MediaInfo>{};

  ///
  /// Returns [picked].
  ///
  @override
  Future<List<PickedMedia>> pickFromLibrary({required String tempDir}) async {
    calls.add('pickFromLibrary');
    return picked;
  }

  /// What the app's own picker sees.
  PhotosAccess access = PhotosAccess.full;
  PhotosAccess accessAfterAsking = PhotosAccess.full;
  List<Original> originals = const [];

  /// The albums, and what each holds, by album id.
  List<Album> albums = const [];
  Map<String, List<Original>> albumItems = const {};

  ///
  /// Returns [access].
  ///
  @override
  Future<PhotosAccess> photosAccess() async => access;

  ///
  /// Gives [accessAfterAsking].
  ///
  @override
  Future<PhotosAccess> requestPhotosAccess() async {
    calls.add('requestPhotosAccess');
    return access = accessAfterAsking;
  }

  ///
  /// Returns [originals], or an album's items from [albumItems].
  ///
  @override
  Future<List<Original>> listOriginals({String? albumId}) async =>
      albumId == null ? originals : albumItems[albumId] ?? const [];

  ///
  /// Returns [albums].
  ///
  @override
  Future<List<Album>> listAlbums() async => albums;

  ///
  /// Has no pictures.
  ///
  @override
  Future<Uint8List?> thumbnail(String id, {required int size}) async => null;

  ///
  /// Writes a placeholder file per id and describes it as a video.
  ///
  @override
  Future<List<PickedMedia>> copyOriginals(
    List<String> ids, {
    required String tempDir,
  }) async {
    calls.add('copyOriginals ${ids.join(',')}');
    return [
      for (final id in ids)
        PickedMedia(
          path: '$tempDir/$id.mov',
          kind: MediaKind.video,
          originalId: id,
        ),
    ];
  }

  ///
  /// Remembers the call.
  ///
  @override
  Future<void> choosePhotos() async => calls.add('choosePhotos');

  ///
  /// Remembers the call.
  ///
  @override
  Future<void> openSettings() async => calls.add('openSettings');

  ///
  /// Returns [recorded].
  ///
  @override
  Future<PickedMedia?> record({required String tempDir}) async {
    calls.add('record');
    return recorded;
  }

  ///
  /// Claims every video is 30 seconds long.
  ///
  @override
  Future<MediaInfo> inspect(String path) async {
    calls.add('inspect');
    return MediaInfo(
      duration: const Duration(seconds: 30),
      width: width,
      height: height,
      hasAudio: true,
    );
  }

  ///
  /// Returns no frames.
  ///
  @override
  Future<List<String>> filmstrip(
    String path, {
    required int count,
    required String dir,
  }) async => const [];

  ///
  /// Writes placeholder files and reports the asked-for length.
  ///
  @override
  Future<MediaInfo> cutVideo({
    required String source,
    required Duration start,
    required Duration length,
    required String dest,
    required String thumbnail,
  }) async {
    calls.add('cutVideo ${start.inMilliseconds} ${length.inMilliseconds}');
    return _write(dest, thumbnail, length, hasAudio: true);
  }

  ///
  /// Writes placeholder files and reports a silent clip.
  ///
  @override
  Future<MediaInfo> photoToClip({
    required String source,
    required Duration length,
    required String dest,
    required String thumbnail,
  }) async {
    calls.add('photoToClip ${length.inMilliseconds}');
    return _write(dest, thumbnail, length, hasAudio: false);
  }

  ///
  /// Copies the source's placeholder and reports it, turned when the look
  /// turns it on its side.
  ///
  @override
  Future<MediaInfo> adjustClip({
    required String source,
    required String dest,
    required String thumbnail,
    required int quarterTurns,
    required bool flipped,
    required double colourShift,
    double brilliance = 0,
    double contrast = 0,
    double saturation = 0,
    double vibrance = 0,
    double vignette = 0,
    required double volume,
    ({double left, double top, double width, double height})? crop,
    String? effect,
  }) async {
    calls.add(
      'adjustClip $quarterTurns $flipped $colourShift $volume'
      '${_tone(brilliance, contrast, saturation, vibrance, vignette)}'
      '${effect == null ? '' : ' effect $effect'}'
      '${crop == null ? '' : ' crop ${crop.left.toStringAsFixed(3)} '
                '${crop.top.toStringAsFixed(3)} '
                '${crop.width.toStringAsFixed(3)} '
                '${crop.height.toStringAsFixed(3)}'}',
    );
    final info = written[source]!;
    final width = quarterTurns.isOdd ? info.height : info.width;
    final height = quarterTurns.isOdd ? info.width : info.height;
    final turned = MediaInfo(
      duration: info.duration,
      width: crop == null ? width : (width * crop.width).round(),
      height: crop == null ? height : (height * crop.height).round(),
      hasAudio: info.hasAudio,
    );
    await File(dest).writeAsString('adjusted');
    await File(thumbnail).writeAsString('thumb');
    return written[dest] = turned;
  }

  ///
  /// Writes a placeholder picture.
  ///
  @override
  Future<void> stillFrame({
    required String source,
    required String dest,
  }) async {
    calls.add('stillFrame');
    await File(dest).writeAsString('still');
  }

  ///
  /// Remembers the save and answers [photosAllowed].
  ///
  @override
  Future<bool> saveToPhotos(String path, {String? album}) async {
    if (photosAllowed) saved.add(album == null ? path : '$album: $path');
    return photosAllowed;
  }

  ///
  /// Remembers which sound was played.
  ///
  @override
  Future<void> playSound(String asset, {bool asMedia = false}) async =>
      calls.add('playSound $asset${asMedia ? ' as media' : ''}');

  @override
  Future<({int total, int free})> diskSpace() async =>
      (total: 64000000000, free: 20000000000);

  ///
  /// Remembers the job and writes an empty movie file.
  ///
  @override
  Future<void> render(RenderJob job) async {
    lastJob = job;
    if (cancelRenders) throw const RenderCancelled();
    if (failRenders case final message?) {
      throw PlatformException(code: 'failed', message: message);
    }
    await File(job.outputPath).writeAsString('movie');
  }

  ///
  /// Always done.
  ///
  @override
  Future<double> renderProgress() async => 1;

  ///
  /// Does nothing.
  ///
  @override
  Future<void> cancelRender() async => calls.add('cancelRender');

  ///
  /// Remembers the call.
  ///
  @override
  Future<void> share(String path) async => calls.add('share');

  /// Every movie loaded into the preview, in order.
  final previewJobs = <RenderJob>[];

  /// Where the preview player is, in seconds of the movie.
  double previewAt = 0;

  /// What the preview player says; a test adds events to act as it.
  final previewSays = StreamController<PreviewEvent>.broadcast();

  ///
  /// Remembers the job and lays its clips out as 30 s each, at its speed.
  ///
  @override
  Future<PreviewTimes> openPreview(RenderJob job, {double at = 0}) async {
    previewJobs.add(job);
    previewAt = at;
    calls.add('openPreview $at');
    final each = 30 / job.speed;
    return PreviewTimes(
      starts: [for (var i = 0; i < job.clips.length; i++) i * each],
      length: job.clips.length * each,
    );
  }

  ///
  /// Remembers the call.
  ///
  @override
  Future<void> playPreview() async => calls.add('playPreview');

  ///
  /// Remembers the call.
  ///
  @override
  Future<void> pausePreview() async => calls.add('pausePreview');

  ///
  /// Remembers where it went.
  ///
  @override
  Future<void> seekPreview(double seconds) async {
    calls.add('seekPreview $seconds');
    previewAt = seconds;
  }

  ///
  /// Returns [previewAt].
  ///
  @override
  Future<double> previewPosition() async => previewAt;

  ///
  /// Remembers the call.
  ///
  @override
  Future<void> closePreview() async => calls.add('closePreview');

  ///
  /// What the test says through [previewSays].
  ///
  @override
  Stream<PreviewEvent> get previewEvents => previewSays.stream;

  ///
  /// A black box where the picture would be.
  ///
  @override
  Widget previewView() =>
      const ColoredBox(key: ValueKey('preview-view'), color: Color(0xFF000000));

  ///
  /// Writes the two placeholder files and describes the clip.
  ///
  Future<MediaInfo> _write(
    String dest,
    String thumbnail,
    Duration length, {
    required bool hasAudio,
  }) async {
    if (failCuts) throw Exception('broken');
    await File(dest).writeAsString('clip');
    await File(thumbnail).writeAsString('thumb');
    return written[dest] = MediaInfo(
      duration: length,
      width: width,
      height: height,
      hasAudio: hasAudio,
    );
  }

  /// The light and colour changes for a recorded call, only the ones that
  /// change something, so older calls read as they did.
  static String _tone(
    double brilliance,
    double contrast,
    double saturation,
    double vibrance,
    double vignette,
  ) => [
    if (brilliance != 0) ' brilliance $brilliance',
    if (contrast != 0) ' contrast $contrast',
    if (saturation != 0) ' saturation $saturation',
    if (vibrance != 0) ' vibrance $vibrance',
    if (vignette != 0) ' vignette $vignette',
  ].join();
}

///
/// A clip for tests, made without any files.
///
Clip makeClip(
  String id,
  LocalDate date, {
  String caption = '',
  int seconds = 1,
  int width = 1920,
  int height = 1080,
  DateTime? addedAt,
  String? originalId,
  ClipSource source = ClipSource.video,
}) => Clip(
  id: id,
  fileName: '$id.mov',
  thumbnailName: '$id.jpg',
  date: date,
  duration: Duration(seconds: seconds),
  width: width,
  height: height,
  hasAudio: source != ClipSource.photo,
  source: source,
  addedAt: addedAt ?? DateTime(2026, 12, 1),
  caption: caption,
  originalId: originalId,
);

/// What [makeController] returns: the controller and what's behind it.
typedef TestSetup = ({
  LibraryController controller,
  FakeVideoEngine engine,
  MemoryLibraryStore store,
  Folders folders,
});

///
/// A loaded controller for tests: in-memory storage, a fake engine, real
/// folders in a fresh temporary directory, and a clock on 4 Dec 2026.
/// With [files], placeholder files are written for the clips in [data]
/// before loading.
///
Future<TestSetup> makeController({
  LibraryData data = LibraryData.empty,
  DateTime? now,
  bool files = false,
}) async {
  final root = await Directory.systemTemp.createTemp('rsvd_test');
  final folders = Folders(
    root: Directory('${root.path}/root'),
    temp: Directory('${root.path}/temp'),
  );
  await folders.ensure();
  if (files) {
    for (final clip in data.clips) {
      await File(folders.clipPath(clip.fileName)).writeAsString('clip');
      await File(folders.clipPath(clip.thumbnailName)).writeAsString('thumb');
    }
  }
  final engine = FakeVideoEngine();
  final store = MemoryLibraryStore(data);
  final controller = LibraryController(
    store: store,
    engine: engine,
    folders: folders,
    localeName: 'en_US',
    clock: FakeClock(now ?? DateTime(2026, 12, 4, 10)).call,
  );
  await controller.load();
  return (
    controller: controller,
    engine: engine,
    store: store,
    folders: folders,
  );
}
