import 'dart:math' as math;

import 'package:meta/meta.dart';

import 'caption_font.dart';

/* *****************************************
 *
 * Where the date and caption sit on the picture. All three are aligned
 * left.
 *
 */
enum CaptionPosition { top, middle, bottom }

/* *****************************************
 *
 * Where across the frame the date and caption sit.
 *
 */
enum CaptionAlign { left, center, right }

/* *****************************************
 *
 * A beat laid under the whole movie, one every [seconds], or none. It suits a movie whose clips are all that long, or a multiple.
 *
 */
enum MovieBeat {
  none(0),
  half(0.5),
  one(1),
  oneAndHalf(1.5),
  two(2),
  three(3);

  ///
  /// Creates the entry.
  ///
  const MovieBeat(this.seconds);

  /// The time between hits in the finished movie; 0 for none.
  final double seconds;

  /// The time between hits written short, such as "1½ s"; empty for none.
  String get short => switch (this) {
    none => '',
    half => '½ s',
    oneAndHalf => '1½ s',
    _ => '${seconds.round()} s',
  };
}

/// One sound in a beat: the app's sound [asset], [at] seconds after the
/// beat starts.
typedef BeatHit = ({String asset, double at});

/* *****************************************
 *
 * What a movie's beat sounds like: the sounds played in each beat, and
 * when. The sounds are made by tool/make_beat_sounds.py. The preview and
 * the render both lay out the hits from [hitsIn], so they sound alike.
 *
 */
enum BeatSound {
  heartbeat,
  techno;

  static const _lub = 'assets/sounds/beat_heartLub.wav';
  static const _dub = 'assets/sounds/beat_heartDub.wav';
  static const _kick = 'assets/sounds/beat_technoKick.wav';
  static const _hat = 'assets/sounds/beat_technoHat.wav';

  /// Every sound file the beats use.
  static const assets = [_lub, _dub, _kick, _hat];

  ///
  /// The hits in one beat lasting [every] seconds. A heartbeat is a lub on
  /// the beat and a softer dub just after it, as close as a real heart's
  /// whatever the beat's length. Techno is a kick on the beat and an open
  /// hi-hat halfway to the next.
  ///
  List<BeatHit> hitsIn(double every) => switch (this) {
    heartbeat => [
      (asset: _lub, at: 0),
      (asset: _dub, at: math.min(0.24, every * 0.4)),
    ],
    techno => [(asset: _kick, at: 0), (asset: _hat, at: every / 2)],
  };
}

/* *****************************************
 *
 * A grey pill behind the date or the caption, which sets it apart from a
 * busy picture: none, or one of three strengths. [alpha] is how much of the pill's grey
 * covers the picture.
 *
 */
enum TextPill {
  none(0),
  light(0.35),
  medium(0.55),
  strong(0.8);

  ///
  /// Creates the entry.
  ///
  const TextPill(this.alpha);

  final double alpha;

  /// The pill's grey, before its [alpha].
  static const grey = 0xFF3A3A3C;
}

/* *****************************************
 *
 * How big the date and caption are. [heightShare] is the caption's font
 * size as a share of the frame's shorter side, so the text looks the same
 * at every resolution and either way up.
 *
 */
enum CaptionSize {
  small(0.04),
  medium(0.055),
  large(0.075);

  ///
  /// Creates the entry.
  ///
  const CaptionSize(this.heightShare);

  final double heightShare;
}

/* *****************************************
 *
 * The rendered movie's size. Every movie is landscape 16:9.
 *
 */
enum MovieQuality {
  hd720(1280, 720),
  hd1080(1920, 1080),
  uhd4K(3840, 2160);

  ///
  /// Creates the entry.
  ///
  const MovieQuality(this.width, this.height);

  final int width;
  final int height;
}

/* *****************************************
 *
 * Which way up a movie is: wide like a TV, or tall like a phone held
 * upright. Both are 16:9, turned.
 *
 */
enum MovieOrientation {
  landscape,
  portrait;

  ///
  /// The frame's width divided by its height.
  ///
  double get aspect => this == landscape ? 16 / 9 : 9 / 16;
}

/* *****************************************
 *
 * A movie's settings: what text shows on the clips and how, and the
 * orientation, quality and playback speed to render at. Whether sound plays is set on each clip.
 *
 */
@immutable
class MovieStyle {
  ///
  /// Creates the settings. The defaults are what a new movie starts with.
  ///
  const MovieStyle({
    this.showDates = true,
    this.showCaptions = true,
    this.position = CaptionPosition.bottom,
    this.size = CaptionSize.medium,
    this.font = CaptionFont.sora,
    this.quality = MovieQuality.hd1080,
    this.orientation = MovieOrientation.landscape,
    this.align = CaptionAlign.left,
    this.speed = 1,
    this.datePill = TextPill.none,
    this.captionPill = TextPill.none,
    this.beat = MovieBeat.none,
    this.beatSound = BeatSound.heartbeat,
  });

  /// The fastest a movie can be played: three times its normal speed.
  static const double maxSpeed = 3;

  ///
  /// Reads settings saved by [toJson]. Unknown values fall back to the
  /// defaults instead of failing.
  ///
  factory MovieStyle.fromJson(Map<String, Object?> json) {
    const d = MovieStyle();
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.where((v) => v.name == name).firstOrNull ?? fallback;
    return MovieStyle(
      showDates: json['showDates'] as bool? ?? d.showDates,
      showCaptions: json['showCaptions'] as bool? ?? d.showCaptions,
      position: pick(CaptionPosition.values, json['position'], d.position),
      size: pick(CaptionSize.values, json['size'], d.size),
      font: pick(CaptionFont.values, json['font'], d.font),
      quality: pick(MovieQuality.values, json['quality'], d.quality),
      orientation: pick(
        MovieOrientation.values,
        json['orientation'],
        d.orientation,
      ),
      align: pick(CaptionAlign.values, json['align'], d.align),
      speed: (json['speed'] as num? ?? d.speed).toDouble().clamp(1, maxSpeed),
      datePill: pick(TextPill.values, json['datePill'], d.datePill),
      captionPill: pick(TextPill.values, json['captionPill'], d.captionPill),
      beat: pick(MovieBeat.values, json['beat'], d.beat),
      beatSound: pick(BeatSound.values, json['beatSound'], d.beatSound),
    );
  }

  final bool showDates;
  final bool showCaptions;
  final CaptionPosition position;
  final CaptionSize size;
  final CaptionFont font;
  final MovieQuality quality;
  final MovieOrientation orientation;
  final CaptionAlign align;

  /// How fast the movie plays: 1 is normal, up to [maxSpeed].
  final double speed;

  /// The grey pill behind the date, or none.
  final TextPill datePill;

  /// The grey pill behind the caption, or none.
  final TextPill captionPill;

  /// The drum beat under the movie, or none.
  final MovieBeat beat;

  /// The percussion hit the beat is made of.
  final BeatSound beatSound;

  ///
  /// The size of the rendered frame in pixels: the quality's size, turned
  /// upright for a portrait movie.
  ///
  ({int width, int height}) get frameSize =>
      orientation == MovieOrientation.landscape
      ? (width: quality.width, height: quality.height)
      : (width: quality.height, height: quality.width);

  ///
  /// A copy with the given settings changed.
  ///
  MovieStyle copyWith({
    bool? showDates,
    bool? showCaptions,
    CaptionPosition? position,
    CaptionSize? size,
    CaptionFont? font,
    MovieQuality? quality,
    MovieOrientation? orientation,
    CaptionAlign? align,
    double? speed,
    TextPill? datePill,
    TextPill? captionPill,
    MovieBeat? beat,
    BeatSound? beatSound,
  }) => MovieStyle(
    showDates: showDates ?? this.showDates,
    showCaptions: showCaptions ?? this.showCaptions,
    position: position ?? this.position,
    size: size ?? this.size,
    font: font ?? this.font,
    quality: quality ?? this.quality,
    orientation: orientation ?? this.orientation,
    align: align ?? this.align,
    speed: speed ?? this.speed,
    datePill: datePill ?? this.datePill,
    captionPill: captionPill ?? this.captionPill,
    beat: beat ?? this.beat,
    beatSound: beatSound ?? this.beatSound,
  );

  ///
  /// The settings as JSON, the form [MovieStyle.fromJson] reads back.
  ///
  Map<String, Object?> toJson() => {
    'showDates': showDates,
    'showCaptions': showCaptions,
    'position': position.name,
    'size': size.name,
    'font': font.name,
    'quality': quality.name,
    'orientation': orientation.name,
    'align': align.name,
    'speed': speed,
    'datePill': datePill.name,
    'captionPill': captionPill.name,
    'beat': beat.name,
    'beatSound': beatSound.name,
  };

  ///
  /// Settings are equal when every value matches.
  ///
  @override
  bool operator ==(Object other) =>
      other is MovieStyle &&
      other.showDates == showDates &&
      other.showCaptions == showCaptions &&
      other.position == position &&
      other.size == size &&
      other.font == font &&
      other.quality == quality &&
      other.orientation == orientation &&
      other.align == align &&
      other.speed == speed &&
      other.datePill == datePill &&
      other.captionPill == captionPill &&
      other.beat == beat &&
      other.beatSound == beatSound;

  @override
  int get hashCode => Object.hash(
    showDates,
    showCaptions,
    position,
    size,
    font,
    quality,
    orientation,
    align,
    speed,
    datePill,
    captionPill,
    beat,
    beatSound,
  );
}

/* *****************************************
 *
 * A movie: a name, its own clips in the order they play, and its
 * settings. Each clip belongs to one movie only.
 *
 */
@immutable
class Movie {
  ///
  /// Creates a movie.
  ///
  const Movie({
    required this.id,
    required this.name,
    required this.createdAt,
    this.clipIds = const [],
    this.style = const MovieStyle(),
    this.changedAt,
    this.coverClipId,
  });

  ///
  /// Reads a movie saved by [toJson].
  ///
  factory Movie.fromJson(Map<String, Object?> json) => Movie(
    id: json['id']! as String,
    name: json['name']! as String,
    createdAt: DateTime.parse(json['createdAt']! as String),
    clipIds: [
      for (final id in (json['clips'] as List<Object?>?) ?? const [])
        id! as String,
    ],
    style: MovieStyle.fromJson(
      (json['style'] as Map<String, Object?>?) ?? const {},
    ),
    changedAt: switch (json['changedAt']) {
      final String at => DateTime.parse(at),
      _ => null,
    },
    coverClipId: json['cover'] as String?,
  );

  /// The longest name, in characters.
  static const int maxNameLength = 40;

  final String id;
  final String name;
  final DateTime createdAt;

  /// In playing order.
  final List<String> clipIds;

  final MovieStyle style;

  /// When the movie or one of its clips last changed; null until then.
  final DateTime? changedAt;

  /// The clip chosen to show the movie on the home screen; null when none
  /// was chosen, and then the first clip shows.
  final String? coverClipId;

  /// When the movie was last worked on: changed, or else made.
  DateTime get lastWorkedOn => changedAt ?? createdAt;

  ///
  /// A copy with a new [name], [clipIds], [style], [changedAt] or
  /// [coverClipId].
  ///
  Movie copyWith({
    String? name,
    List<String>? clipIds,
    MovieStyle? style,
    DateTime? changedAt,
    String? coverClipId,
  }) => Movie(
    id: id,
    name: name ?? this.name,
    createdAt: createdAt,
    clipIds: clipIds ?? this.clipIds,
    style: style ?? this.style,
    changedAt: changedAt ?? this.changedAt,
    coverClipId: coverClipId ?? this.coverClipId,
  );

  ///
  /// The movie as JSON, the form [Movie.fromJson] reads back.
  ///
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt.toIso8601String(),
    'clips': clipIds,
    'style': style.toJson(),
    'changedAt': ?changedAt?.toIso8601String(),
    'cover': ?coverClipId,
  };
}
