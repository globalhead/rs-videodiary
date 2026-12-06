import 'package:meta/meta.dart';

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
  );

  /// The longest caption, in characters.
  static const int maxCaptionLength = 120;

  /// The shortest and longest clip that can be cut, in whole seconds.
  static const int minSeconds = 1;
  static const int maxSeconds = 20;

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

  /// Whether the clip is big enough to be worth a 4K movie.
  bool get is4K => (width > height ? width : height) >= 3840;

  ///
  /// A copy with a new [date] or [caption].
  ///
  Clip copyWith({LocalDate? date, String? caption}) => Clip(
    id: id,
    fileName: fileName,
    thumbnailName: thumbnailName,
    date: date ?? this.date,
    duration: duration,
    width: width,
    height: height,
    hasAudio: hasAudio,
    source: source,
    addedAt: addedAt,
    caption: caption ?? this.caption,
    originalId: originalId,
  );

  ///
  /// The same clip under a new [id] and file names, for a copy with its
  /// own files.
  ///
  Clip copyWithFiles({
    required String id,
    required String fileName,
    required String thumbnailName,
  }) => Clip(
    id: id,
    fileName: fileName,
    thumbnailName: thumbnailName,
    date: date,
    duration: duration,
    width: width,
    height: height,
    hasAudio: hasAudio,
    source: source,
    addedAt: addedAt,
    caption: caption,
    originalId: originalId,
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
  };
}
