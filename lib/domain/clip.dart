import 'package:meta/meta.dart';

import 'clip_look.dart';
import 'local_date.dart';

/* *****************************************
 *
 * Where a clip was cut from: a video or Live Photo from Photos, a
 * still photo, or a video recorded in the app's camera.
 *
 */
enum ClipSource { video, photo, camera }

/* *****************************************
 *
 * One short clip in a movie: its own video file, cut from an original that
 * may since have been deleted, with a date and a caption. A clip belongs
 * to exactly one movie; using it in another movie makes a copy.
 *
 * A clip that was edited after cutting also keeps its base: the part of
 * the original it was cut from, unchanged, so the edit can be redone or
 * the cut moved even when the original is gone from Photos.
 *
 */
@immutable
class Clip {
  ///
  /// Creates a clip. Files are named relative to the clips folder, so the
  /// clips survive the app's folder moving between installs.
  ///
  const Clip({
    required this.id,
    required this.fileName,
    required this.thumbnailName,
    required this.date,
    required this.duration,
    required this.width,
    required this.height,
    required this.hasAudio,
    required this.source,
    required this.addedAt,
    this.caption = '',
    this.originalId,
    this.live = false,
    this.sound = true,
    this.start,
    this.baseName,
    this.baseOffset = Duration.zero,
    this.look = const ClipLook(),
    this.text = const ClipText(),
  });

  ///
  /// Reads a clip saved by [toJson].
  ///
  factory Clip.fromJson(Map<String, Object?> json) => Clip(
    id: json['id']! as String,
    fileName: json['file']! as String,
    thumbnailName: json['thumbnail']! as String,
    date: LocalDate.parse(json['date']! as String),
    duration: Duration(milliseconds: json['durationMs']! as int),
    width: json['width']! as int,
    height: json['height']! as int,
    hasAudio: json['hasAudio']! as bool,
    source: ClipSource.values.byName(json['source']! as String),
    addedAt: DateTime.parse(json['addedAt']! as String),
    caption: json['caption'] as String? ?? '',
    originalId: json['originalId'] as String?,
    live: json['live'] as bool? ?? false,
    sound: json['sound'] as bool? ?? true,
    start: switch (json['startMs']) {
      final int ms => Duration(milliseconds: ms),
      _ => null,
    },
    baseName: json['base'] as String?,
    baseOffset: Duration(milliseconds: json['baseOffsetMs'] as int? ?? 0),
    look: ClipLook.fromJson(
      (json['look'] as Map<String, Object?>?) ?? const {},
    ),
    text: ClipText.fromJson(
      (json['text'] as Map<String, Object?>?) ?? const {},
    ),
  );

  /// The longest caption, in characters.
  static const int maxCaptionLength = 120;

  /// The lengths a clip can be cut to: half-second steps from 1 to 5
  /// seconds, then whole seconds up to 20.
  static final List<Duration> lengths = List.unmodifiable([
    for (var ms = 1000; ms <= 5000; ms += 500) Duration(milliseconds: ms),
    for (var s = 6; s <= 20; s++) Duration(seconds: s),
  ]);

  /// The shortest and longest clip that can be cut.
  static Duration get shortest => lengths.first;
  static Duration get longest => lengths.last;

  final String id;
  final String fileName;
  final String thumbnailName;
  final LocalDate date;
  final Duration duration;

  /// The picture size, upright, in pixels.
  final int width;
  final int height;

  final bool hasAudio;
  final ClipSource source;
  final DateTime addedAt;

  /// Empty when there is none.
  final String caption;

  /// The Photos library's id for the original the clip was cut from. Null
  /// for camera recordings and when Photos didn't say.
  final String? originalId;

  /// Whether the clip was cut from a Live Photo, as its video or its
  /// still. False for clips cut before this was kept.
  final bool live;

  /// Whether the clip's sound plays in the movie. Clips start with it on.
  final bool sound;

  /// Where in the original video the clip starts. Null for photos, camera
  /// recordings and clips cut before this was kept.
  final Duration? start;

  /// The file of the clip's base, relative to the clips folder; null until
  /// the clip is first edited, when the clip's own file is still its base.
  final String? baseName;

  /// Where in the base the clip starts.
  final Duration baseOffset;

  /// How the picture and sound are changed from the base.
  final ClipLook look;

  /// The clip's own font, size and place for its text.
  final ClipText text;

  /// Whether the clip is big enough to be worth a 4K movie.
  bool get is4K => (width > height ? width : height) >= 3840;

  ///
  /// A copy with the given values changed. [start] and [baseName] can only
  /// be changed to another value, not back to null.
  ///
  Clip copyWith({
    String? id,
    String? fileName,
    String? thumbnailName,
    LocalDate? date,
    Duration? duration,
    int? width,
    int? height,
    bool? hasAudio,
    String? caption,
    bool? sound,
    Duration? start,
    String? baseName,
    Duration? baseOffset,
    ClipLook? look,
    ClipText? text,
  }) => Clip(
    id: id ?? this.id,
    fileName: fileName ?? this.fileName,
    thumbnailName: thumbnailName ?? this.thumbnailName,
    date: date ?? this.date,
    duration: duration ?? this.duration,
    width: width ?? this.width,
    height: height ?? this.height,
    hasAudio: hasAudio ?? this.hasAudio,
    source: source,
    addedAt: addedAt,
    caption: caption ?? this.caption,
    originalId: originalId,
    live: live,
    sound: sound ?? this.sound,
    start: start ?? this.start,
    baseName: baseName ?? this.baseName,
    baseOffset: baseOffset ?? this.baseOffset,
    look: look ?? this.look,
    text: text ?? this.text,
  );

  ///
  /// The clip as JSON, the form [Clip.fromJson] reads back.
  ///
  Map<String, Object?> toJson() => {
    'id': id,
    'file': fileName,
    'thumbnail': thumbnailName,
    'date': date.toIso(),
    'durationMs': duration.inMilliseconds,
    'width': width,
    'height': height,
    'hasAudio': hasAudio,
    'source': source.name,
    'addedAt': addedAt.toIso8601String(),
    'caption': caption,
    'originalId': ?originalId,
    if (live) 'live': true,
    'sound': sound,
    'startMs': ?start?.inMilliseconds,
    'base': ?baseName,
    if (baseOffset != Duration.zero) 'baseOffsetMs': baseOffset.inMilliseconds,
    if (!look.isPlain) 'look': look.toJson(),
    if (!text.followsMovie) 'text': text.toJson(),
  };
}
