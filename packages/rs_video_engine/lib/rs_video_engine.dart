import 'package:flutter/services.dart';

/* *****************************************
 *
 * What a picked or recorded item is: a video (Live Photos arrive as their
 * short video) or a still photo.
 *
 */
enum MediaKind { video, photo }

/* *****************************************
 *
 * A video or photo copied out of the Photos library or the camera into the
 * app's temporary folder, ready to be cut.
 *
 */
class PickedMedia {
  ///
  /// Creates the item for the file at [path].
  ///
  const PickedMedia({required this.path, required this.kind, this.takenAt});

  ///
  /// Reads what the iPhone side sends back for one item.
  ///
  factory PickedMedia.fromMap(Map<Object?, Object?> map) => PickedMedia(
    path: map['path']! as String,
    kind: map['kind'] == 'photo' ? MediaKind.photo : MediaKind.video,
    takenAt: switch (map['takenAt']) {
      final int ms => DateTime.fromMillisecondsSinceEpoch(ms),
      _ => null,
    },
  );

  final String path;
  final MediaKind kind;

  /// When the original was recorded or taken, if the file says so.
  final DateTime? takenAt;
}

/* *****************************************
 *
 * A video's length, its picture size the way it's shown (turned upright),
 * and whether it has sound.
 *
 */
class MediaInfo {
  ///
  /// Creates the description.
  ///
  const MediaInfo({
    required this.duration,
    required this.width,
    required this.height,
    required this.hasAudio,
  });

  ///
  /// Reads what the iPhone side sends back.
  ///
  factory MediaInfo.fromMap(Map<Object?, Object?> map) => MediaInfo(
    duration: Duration(milliseconds: map['durationMs']! as int),
    width: map['width']! as int,
    height: map['height']! as int,
    hasAudio: map['hasAudio']! as bool,
  );

  final Duration duration;
  final int width;
  final int height;
  final bool hasAudio;
}

/* *****************************************
 *
 * One clip in a movie to render: its file, and the picture of its date and
 * caption, if any, with where that picture goes in the frame.
 *
 */
class RenderClip {
  ///
  /// Creates the entry. [overlayPath] is a transparent PNG that is placed
  /// at [overlayRect], in pixels of the finished movie, top-left origin.
  ///
  const RenderClip({required this.path, this.overlayPath, this.overlayRect});

  final String path;
  final String? overlayPath;
  final Rect? overlayRect;

  ///
  /// The entry as the iPhone side reads it.
  ///
  Map<String, Object?> toMap() => {
    'path': path,
    if (overlayPath != null && overlayRect != null) ...{
      'overlayPath': overlayPath,
      'overlayX': overlayRect!.left,
      'overlayY': overlayRect!.top,
      'overlayWidth': overlayRect!.width,
      'overlayHeight': overlayRect!.height,
    },
  };
}

/* *****************************************
 *
 * Everything the iPhone side needs to render a movie: the clips in order,
 * the frame size, whether to keep the sound, and where to write the file.
 *
 */
class RenderJob {
  ///
  /// Creates the job.
  ///
  const RenderJob({
    required this.clips,
    required this.width,
    required this.height,
    required this.sound,
    required this.outputPath,
  });

  final List<RenderClip> clips;
  final int width;
  final int height;
  final bool sound;
  final String outputPath;

  ///
  /// The job as the iPhone side reads it.
  ///
  Map<String, Object?> toMap() => {
    'clips': [for (final c in clips) c.toMap()],
    'width': width,
    'height': height,
    'sound': sound,
    'outputPath': outputPath,
  };
}

/* *****************************************
 *
 * How saving to a Photos album went. [savedWithoutAlbum] means the phone
 * only allowed adding to the library, not making or filling an album.
 *
 */
enum AlbumSaveResult { saved, savedWithoutAlbum, notAllowed }

/* *****************************************
 *
 * Thrown when the user stops a render.
 *
 */
class RenderCancelled implements Exception {
  ///
  /// Creates the exception.
  ///
  const RenderCancelled();
}

/* *****************************************
 *
 * Everything the app asks of the phone's video side. The app only talks to
 * this interface, so tests can hand it a fake.
 *
 */
abstract class VideoEngine {
  ///
  /// Opens the Photos picker for videos, Live Photos and photos, and copies
  /// what was chosen into [tempDir]. Empty when nothing was picked.
  ///
  Future<List<PickedMedia>> pickFromLibrary({required String tempDir});

  ///
  /// Opens the camera to record a video and copies it into [tempDir]. Null
  /// when the user cancelled.
  ///
  Future<PickedMedia?> record({required String tempDir});

  ///
  /// Reads the length, upright picture size and sound of the video at
  /// [path].
  ///
  Future<MediaInfo> inspect(String path);

  ///
  /// Writes [count] small pictures spread evenly over the video at [path]
  /// into [dir], for the strip of frames on the cutting screen.
  ///
  Future<List<String>> filmstrip(
    String path, {
    required int count,
    required String dir,
  });

  ///
  /// Cuts [length] from the video at [source], starting at [start], into a
  /// new upright file at [dest] with a thumbnail at [thumbnail].
  ///
  Future<MediaInfo> cutVideo({
    required String source,
    required Duration start,
    required Duration length,
    required String dest,
    required String thumbnail,
  });

  ///
  /// Turns the photo at [source] into a silent clip of [length] at [dest],
  /// with a thumbnail at [thumbnail].
  ///
  Future<MediaInfo> photoToClip({
    required String source,
    required Duration length,
    required String dest,
    required String thumbnail,
  });

  ///
  /// Saves a copy of the video at [path] to the Photos album [album],
  /// making the album the first time.
  ///
  Future<AlbumSaveResult> saveToAlbum(String path, {required String album});

  ///
  /// Renders [job] into one movie file. Throws [RenderCancelled] when
  /// [cancelRender] stopped it.
  ///
  Future<void> render(RenderJob job);

  ///
  /// How far the running render is, from 0 to 1.
  ///
  Future<double> renderProgress();

  ///
  /// Stops the running render.
  ///
  Future<void> cancelRender();

  ///
  /// Opens the phone's share sheet for the file at [path].
  ///
  Future<void> share(String path);
}

/* *****************************************
 *
 * The real [VideoEngine]: forwards every call over a method channel to the
 * Swift side in ios/rs_video_engine.
 *
 */
class MethodChannelVideoEngine implements VideoEngine {
  ///
  /// Creates the engine on the plugin's channel.
  ///
  const MethodChannelVideoEngine();

  static const _channel = MethodChannel('rs_video_engine');

  ///
  /// Asks the Swift side for the Photos picker.
  ///
  @override
  Future<List<PickedMedia>> pickFromLibrary({required String tempDir}) async {
    final items = await _channel.invokeListMethod<Map<Object?, Object?>>(
      'pickFromLibrary',
      {'tempDir': tempDir},
    );
    return [
      for (final item in items ?? const <Map<Object?, Object?>>[])
        PickedMedia.fromMap(item),
    ];
  }

  ///
  /// Asks the Swift side for the camera.
  ///
  @override
  Future<PickedMedia?> record({required String tempDir}) async {
    final item = await _channel.invokeMapMethod<Object?, Object?>('record', {
      'tempDir': tempDir,
    });
    return item == null ? null : PickedMedia.fromMap(item);
  }

  ///
  /// Asks the Swift side to read the video's details.
  ///
  @override
  Future<MediaInfo> inspect(String path) async => MediaInfo.fromMap(
    (await _channel.invokeMapMethod<Object?, Object?>('inspect', {
      'path': path,
    }))!,
  );

  ///
  /// Asks the Swift side for the strip of frames.
  ///
  @override
  Future<List<String>> filmstrip(
    String path, {
    required int count,
    required String dir,
  }) async =>
      (await _channel.invokeListMethod<String>('filmstrip', {
        'path': path,
        'count': count,
        'dir': dir,
      })) ??
      const [];

  ///
  /// Asks the Swift side to cut the clip.
  ///
  @override
  Future<MediaInfo> cutVideo({
    required String source,
    required Duration start,
    required Duration length,
    required String dest,
    required String thumbnail,
  }) async => MediaInfo.fromMap(
    (await _channel.invokeMapMethod<Object?, Object?>('cutVideo', {
      'source': source,
      'startMs': start.inMilliseconds,
      'lengthMs': length.inMilliseconds,
      'dest': dest,
      'thumbnail': thumbnail,
    }))!,
  );

  ///
  /// Asks the Swift side to turn the photo into a clip.
  ///
  @override
  Future<MediaInfo> photoToClip({
    required String source,
    required Duration length,
    required String dest,
    required String thumbnail,
  }) async => MediaInfo.fromMap(
    (await _channel.invokeMapMethod<Object?, Object?>('photoToClip', {
      'source': source,
      'lengthMs': length.inMilliseconds,
      'dest': dest,
      'thumbnail': thumbnail,
    }))!,
  );

  ///
  /// Asks the Swift side to save to Photos.
  ///
  @override
  Future<AlbumSaveResult> saveToAlbum(
    String path, {
    required String album,
  }) async {
    final result = await _channel.invokeMethod<String>('saveToAlbum', {
      'path': path,
      'album': album,
    });
    return switch (result) {
      'saved' => AlbumSaveResult.saved,
      'savedWithoutAlbum' => AlbumSaveResult.savedWithoutAlbum,
      _ => AlbumSaveResult.notAllowed,
    };
  }

  ///
  /// Asks the Swift side to render, turning its "cancelled" error into
  /// [RenderCancelled].
  ///
  @override
  Future<void> render(RenderJob job) async {
    try {
      await _channel.invokeMethod<void>('render', job.toMap());
    } on PlatformException catch (e) {
      if (e.code == 'cancelled') throw const RenderCancelled();
      rethrow;
    }
  }

  ///
  /// Asks the Swift side how far the render is.
  ///
  @override
  Future<double> renderProgress() async =>
      await _channel.invokeMethod<double>('renderProgress') ?? 0;

  ///
  /// Asks the Swift side to stop the render.
  ///
  @override
  Future<void> cancelRender() => _channel.invokeMethod<void>('cancelRender');

  ///
  /// Asks the Swift side for the share sheet.
  ///
  @override
  Future<void> share(String path) =>
      _channel.invokeMethod<void>('share', {'path': path});
}
