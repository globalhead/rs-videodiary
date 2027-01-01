import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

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
  const PickedMedia({
    required this.path,
    required this.kind,
    this.takenAt,
    this.originalId,
    this.stillPath,
  });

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
    originalId: map['originalId'] as String?,
    stillPath: map['stillPath'] as String?,
  );

  final String path;
  final MediaKind kind;

  /// When the original was recorded or taken, if the file says so.
  final DateTime? takenAt;

  /// The Photos library's id for the original. Null for camera recordings.
  final String? originalId;

  /// A Live Photo's still picture, copied alongside its video at [path];
  /// null for anything else.
  final String? stillPath;
}

/* *****************************************
 *
 * How much of the Photos library the app may read: all of it, only the
 * items the user chose, nothing, or not asked yet.
 *
 */
enum PhotosAccess { full, limited, denied, notDetermined }

/* *****************************************
 *
 * What an item in the Photos library is, for the app's picker.
 *
 */
enum OriginalKind { video, live, photo }

/* *****************************************
 *
 * One video or photo in the Photos library, as the app's picker lists it.
 * Nothing is copied until it's picked.
 *
 */
class Original {
  ///
  /// Creates the item.
  ///
  const Original({
    required this.id,
    required this.kind,
    this.takenAt,
    this.duration,
  });

  ///
  /// Reads what the iPhone side sends back for one item.
  ///
  factory Original.fromMap(Map<Object?, Object?> map) => Original(
    id: map['id']! as String,
    kind: switch (map['kind']) {
      'video' => OriginalKind.video,
      'live' => OriginalKind.live,
      _ => OriginalKind.photo,
    },
    takenAt: switch (map['takenAt']) {
      final int ms => DateTime.fromMillisecondsSinceEpoch(ms),
      _ => null,
    },
    duration: switch (map['durationMs']) {
      final int ms => Duration(milliseconds: ms),
      _ => null,
    },
  );

  /// The Photos library's id for the item.
  final String id;
  final OriginalKind kind;

  /// When it was taken, if Photos knows.
  final DateTime? takenAt;

  /// A video's length; null for photos.
  final Duration? duration;
}

/* *****************************************
 *
 * An album in the Photos library, as the app's picker lists it: one that
 * Photos makes itself (such as Favorites or Videos) or one of the user's.
 *
 */
class Album {
  ///
  /// Creates the album entry.
  ///
  const Album({
    required this.id,
    required this.title,
    required this.count,
    required this.coverId,
    required this.own,
  });

  ///
  /// Reads what the iPhone side sends back for one album.
  ///
  factory Album.fromMap(Map<Object?, Object?> map) => Album(
    id: map['id']! as String,
    title: map['title'] as String? ?? '',
    count: map['count'] as int? ?? 0,
    coverId: map['coverId']! as String,
    own: map['own'] as bool? ?? false,
  );

  /// The Photos library's id for the album.
  final String id;

  /// Its name, in the phone's language for the ones Photos makes.
  final String title;

  /// How many videos and photos the app may see in it.
  final int count;

  /// The newest item's id, for the cover picture.
  final String coverId;

  /// Whether the user made it, rather than Photos.
  final bool own;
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
 * caption, if any, with where that picture goes in the frame, and
 * whether its sound is kept.
 *
 */
class RenderClip {
  ///
  /// Creates the entry. [overlayPath] is a file of raw pixels, 8-bit RGBA
  /// with premultiplied alpha, row by row, exactly as wide and high as
  /// [overlayRect]. It's placed at [overlayRect], in whole pixels of the
  /// finished movie, top-left origin. Raw pixels rather than a PNG, so the
  /// iPhone side never gets a wide-colour image it can't composite.
  ///
  const RenderClip({
    required this.path,
    this.sound = true,
    this.overlayPath,
    this.overlayRect,
  });

  final String path;
  final bool sound;
  final String? overlayPath;
  final Rect? overlayRect;

  ///
  /// The entry as the iPhone side reads it.
  ///
  Map<String, Object?> toMap() => {
    'path': path,
    'sound': sound,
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
 * the frame size, and where to write the file.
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
    required this.outputPath,
    this.speed = 1,
    this.beatHits = const [],
    this.beatEvery = 0,
  });

  final List<RenderClip> clips;
  final int width;
  final int height;
  final String outputPath;

  /// How fast the movie plays: 1 is normal, 2 twice as fast. Sound is
  /// sped up too, keeping its pitch.
  final double speed;

  /// The sounds in each beat, which lasts [beatEvery] seconds of the
  /// finished movie: each an app sound asset and the seconds after the
  /// beat's start it plays. Laid from the movie's start over the clips'
  /// own sound; none for no beat.
  final List<({String asset, double at})> beatHits;
  final double beatEvery;

  ///
  /// The job as the iPhone side reads it.
  ///
  Map<String, Object?> toMap() => {
    'clips': [for (final c in clips) c.toMap()],
    'width': width,
    'height': height,
    'outputPath': outputPath,
    'speed': speed,
    if (beatHits.isNotEmpty && beatEvery > 0) ...{
      'beatHits': [
        for (final hit in beatHits) {'asset': hit.asset, 'at': hit.at},
      ],
      'beatEvery': beatEvery,
    },
  };
}

/* *****************************************
 *
 * A movie loaded into the preview player: where each clip starts and how
 * long the whole movie is, in seconds as it plays, sped up or not.
 *
 */
class PreviewTimes {
  ///
  /// Creates the times.
  ///
  const PreviewTimes({required this.starts, required this.length});

  ///
  /// Reads the times from the Swift side's answer.
  ///
  factory PreviewTimes.fromMap(Map<Object?, Object?> map) => PreviewTimes(
    starts: [
      for (final s in map['starts'] as List<Object?>? ?? const [])
        (s as num).toDouble(),
    ],
    length: (map['length'] as num? ?? 0).toDouble(),
  );

  final List<double> starts;
  final double length;

  ///
  /// The clip playing at [seconds] of the movie.
  ///
  int clipAt(double seconds) {
    var index = 0;
    for (var i = 0; i < starts.length; i++) {
      if (starts[i] <= seconds) index = i;
    }
    return index;
  }
}

/* *****************************************
 *
 * What the preview player says while it plays: a new clip has started
 * ([clip] is its index), or the movie has played to its end ([clip] is
 * null).
 *
 */
class PreviewEvent {
  ///
  /// Creates the event.
  ///
  const PreviewEvent({this.clip});

  final int? clip;

  /// Whether the movie has ended.
  bool get ended => clip == null;
}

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
  /// Opens the system Photos picker for videos, Live Photos and photos,
  /// and copies what was chosen into [tempDir]. Empty when nothing was
  /// picked. Needs no Photos access; used when the app may not read the
  /// library.
  ///
  Future<List<PickedMedia>> pickFromLibrary({required String tempDir});

  ///
  /// How much of the Photos library the app may read now.
  ///
  Future<PhotosAccess> photosAccess();

  ///
  /// Asks for Photos access (the system asks only once) and returns the
  /// answer.
  ///
  Future<PhotosAccess> requestPhotosAccess();

  ///
  /// The videos and photos the app may see, newest first; only those in
  /// the album [albumId] when given.
  ///
  Future<List<Original>> listOriginals({String? albumId});

  ///
  /// The albums with videos or photos the app may see: Photos' own first,
  /// then the user's.
  ///
  Future<List<Album>> listAlbums();

  ///
  /// A square JPEG thumbnail of about [size] pixels for the item [id], or
  /// null when it can't be read.
  ///
  Future<Uint8List?> thumbnail(String id, {required int size});

  ///
  /// Copies the items [ids] into [tempDir], in that order, ready to be
  /// cut. Items that can't be read are left out.
  ///
  Future<List<PickedMedia>> copyOriginals(
    List<String> ids, {
    required String tempDir,
  });

  ///
  /// Opens the system screen for choosing which photos the app may see,
  /// and waits until it closes. Only useful with limited access.
  ///
  Future<void> choosePhotos();

  ///
  /// Opens the app's page in the Settings app.
  ///
  Future<void> openSettings();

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
  /// Writes the upright clip at [source] to [dest] with its picture turned
  /// [quarterTurns] clockwise, then mirrored when [flipped], every colour
  /// lifted or lowered by [colourShift] (a share of white, such as 0.1),
  /// then [brilliance], [contrast], [saturation] and [vibrance] (each -1
  /// to 1) and a [vignette] (0 to 1) worked in as the app's Tone does,
  /// and its sound at [volume] (0 to 1). With [crop], only that part of
  /// the turned and mirrored picture is kept, in shares of its width and
  /// height from its top left corner. With [effect] (wiggle,
  /// shakeLeftRight, shakeUpDown, bounce or bounceIntoCamera), the picture
  /// moves over a dark grey background. Writes a thumbnail to [thumbnail].
  ///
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
  });

  ///
  /// Saves the first frame of the video at [source] as a JPEG at [dest].
  ///
  Future<void> stillFrame({required String source, required String dest});

  ///
  /// Saves a copy of the video at [path] to the camera roll, and into the
  /// album named [album] when given, which is made if it isn't there yet.
  /// Returns false when the user doesn't allow adding to Photos, or saving
  /// failed. Without full or limited Photos access the album is skipped.
  ///
  Future<bool> saveToPhotos(String path, {String? album});

  ///
  /// Plays the short sound bundled with the app as [asset] (its name in
  /// pubspec.yaml), as a system sound: quiet when the phone is on silent.
  /// With [asMedia], it plays like a video's sound instead, at the media
  /// volume, which is usually much louder than the ringer volume system
  /// sounds follow.
  ///
  Future<void> playSound(String asset, {bool asMedia = false});

  ///
  /// The size of the phone's storage and how much of it is free, in
  /// bytes.
  ///
  Future<({int total, int free})> diskSpace();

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

  ///
  /// Loads [job] into the preview player, laid out exactly as [render]
  /// would, and stops there at [at] seconds of the movie. The job's
  /// captions are left out; the app draws them itself. Throws
  /// [RenderCancelled] when a newer load took its place first.
  ///
  Future<PreviewTimes> openPreview(RenderJob job, {double at = 0});

  ///
  /// Plays the preview from where it is.
  ///
  Future<void> playPreview();

  ///
  /// Pauses the preview where it is.
  ///
  Future<void> pausePreview();

  ///
  /// Moves the preview to [seconds] of the movie.
  ///
  Future<void> seekPreview(double seconds);

  ///
  /// Where the preview is, in seconds of the movie.
  ///
  Future<double> previewPosition();

  ///
  /// Stops the preview and lets go of its movie.
  ///
  Future<void> closePreview();

  ///
  /// What the preview player says as it plays.
  ///
  Stream<PreviewEvent> get previewEvents;

  ///
  /// A view showing the preview player's picture, the movie fitted in it.
  ///
  Widget previewView();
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
  /// Asks the Swift side what Photos access the app has.
  ///
  @override
  Future<PhotosAccess> photosAccess() async =>
      _access(await _channel.invokeMethod<String>('photosAccess'));

  ///
  /// Asks the Swift side to ask for Photos access.
  ///
  @override
  Future<PhotosAccess> requestPhotosAccess() async =>
      _access(await _channel.invokeMethod<String>('requestPhotosAccess'));

  ///
  /// Asks the Swift side for the list of videos and photos.
  ///
  @override
  Future<List<Original>> listOriginals({String? albumId}) async {
    final items = await _channel.invokeListMethod<Map<Object?, Object?>>(
      'listOriginals',
      {'albumId': ?albumId},
    );
    return [
      for (final item in items ?? const <Map<Object?, Object?>>[])
        Original.fromMap(item),
    ];
  }

  ///
  /// Asks the Swift side for the albums.
  ///
  @override
  Future<List<Album>> listAlbums() async {
    final items = await _channel.invokeListMethod<Map<Object?, Object?>>(
      'listAlbums',
    );
    return [
      for (final item in items ?? const <Map<Object?, Object?>>[])
        Album.fromMap(item),
    ];
  }

  ///
  /// Asks the Swift side for one thumbnail.
  ///
  @override
  Future<Uint8List?> thumbnail(String id, {required int size}) =>
      _channel.invokeMethod<Uint8List>('thumbnail', {'id': id, 'size': size});

  ///
  /// Asks the Swift side to copy the picked items.
  ///
  @override
  Future<List<PickedMedia>> copyOriginals(
    List<String> ids, {
    required String tempDir,
  }) async {
    final items = await _channel.invokeListMethod<Map<Object?, Object?>>(
      'copyOriginals',
      {'ids': ids, 'tempDir': tempDir},
    );
    return [
      for (final item in items ?? const <Map<Object?, Object?>>[])
        PickedMedia.fromMap(item),
    ];
  }

  ///
  /// Asks the Swift side for the "choose photos" screen.
  ///
  @override
  Future<void> choosePhotos() => _channel.invokeMethod<void>('choosePhotos');

  ///
  /// Asks the Swift side to open Settings.
  ///
  @override
  Future<void> openSettings() => _channel.invokeMethod<void>('openSettings');

  ///
  /// The access word from the Swift side as a [PhotosAccess].
  ///
  static PhotosAccess _access(String? word) => switch (word) {
    'full' => PhotosAccess.full,
    'limited' => PhotosAccess.limited,
    'notDetermined' => PhotosAccess.notDetermined,
    _ => PhotosAccess.denied,
  };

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
  /// Asks the Swift side to change the clip's look.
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
  }) async => MediaInfo.fromMap(
    (await _channel.invokeMapMethod<Object?, Object?>('adjustClip', {
      'source': source,
      'dest': dest,
      'thumbnail': thumbnail,
      'quarterTurns': quarterTurns,
      'flipped': flipped,
      'colourShift': colourShift,
      'brilliance': brilliance,
      'contrast': contrast,
      'saturation': saturation,
      'vibrance': vibrance,
      'vignette': vignette,
      'volume': volume,
      if (crop != null) 'crop': [crop.left, crop.top, crop.width, crop.height],
      'effect': ?effect,
    }))!,
  );

  ///
  /// Asks the Swift side for the first frame.
  ///
  @override
  Future<void> stillFrame({required String source, required String dest}) =>
      _channel.invokeMethod<void>('stillFrame', {
        'source': source,
        'dest': dest,
      });

  ///
  /// Asks the Swift side to save to Photos.
  ///
  @override
  Future<bool> saveToPhotos(String path, {String? album}) async =>
      await _channel.invokeMethod<bool>('saveToPhotos', {
        'path': path,
        'album': ?album,
      }) ??
      false;

  ///
  /// Asks the Swift side to play the sound.
  ///
  @override
  Future<void> playSound(String asset, {bool asMedia = false}) =>
      _channel.invokeMethod<void>('playSound', {
        'asset': asset,
        if (asMedia) 'asMedia': true,
      });

  ///
  /// Asks the Swift side for the storage's size and free space.
  ///
  @override
  Future<({int total, int free})> diskSpace() async {
    final map = await _channel.invokeMapMethod<String, Object?>('diskSpace');
    return (
      total: (map?['total'] as num? ?? 0).toInt(),
      free: (map?['free'] as num? ?? 0).toInt(),
    );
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

  ///
  /// Asks the Swift side to load the preview.
  ///
  @override
  Future<PreviewTimes> openPreview(RenderJob job, {double at = 0}) async {
    _listen();
    try {
      final map = await _channel.invokeMapMethod<Object?, Object?>(
        'openPreview',
        {...job.toMap(), 'at': at},
      );
      return PreviewTimes.fromMap(map ?? const {});
    } on PlatformException catch (e) {
      if (e.code == 'cancelled') throw const RenderCancelled();
      rethrow;
    }
  }

  ///
  /// Asks the Swift side to play the preview.
  ///
  @override
  Future<void> playPreview() => _channel.invokeMethod<void>('playPreview');

  ///
  /// Asks the Swift side to pause the preview.
  ///
  @override
  Future<void> pausePreview() => _channel.invokeMethod<void>('pausePreview');

  ///
  /// Asks the Swift side to move the preview.
  ///
  @override
  Future<void> seekPreview(double seconds) =>
      _channel.invokeMethod<void>('seekPreview', {'seconds': seconds});

  ///
  /// Asks the Swift side where the preview is.
  ///
  @override
  Future<double> previewPosition() async =>
      await _channel.invokeMethod<double>('previewPosition') ?? 0;

  ///
  /// Asks the Swift side to stop the preview.
  ///
  @override
  Future<void> closePreview() => _channel.invokeMethod<void>('closePreview');

  /// Passes on what the Swift side says about the preview.
  static final _events = StreamController<PreviewEvent>.broadcast();

  ///
  /// What the preview player says, as the Swift side calls it in.
  ///
  @override
  Stream<PreviewEvent> get previewEvents {
    _listen();
    return _events.stream;
  }

  ///
  /// Starts taking the Swift side's calls about the preview, once.
  ///
  static void _listen() {
    if (_listening) return;
    _listening = true;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'previewClip':
          _events.add(PreviewEvent(clip: (call.arguments as num).toInt()));
        case 'previewEnded':
          _events.add(const PreviewEvent());
      }
    });
  }

  static bool _listening = false;

  ///
  /// The Swift side's view of the preview player. Only the iPhone has it.
  ///
  @override
  Widget previewView() => defaultTargetPlatform == TargetPlatform.iOS
      ? const UiKitView(viewType: 'rs_video_engine/preview')
      : const ColoredBox(color: Color(0xFF000000));
}
