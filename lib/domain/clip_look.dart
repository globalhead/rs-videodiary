import 'package:meta/meta.dart';

import 'caption_font.dart';
import 'movie.dart';

/* *****************************************
 *
 * How a clip's picture and sound are changed from what was cut: turned in
 * quarter turns, mirrored, made lighter or darker, and made quieter. The
 * changes are written into the clip's file when it's saved; the clip also
 * keeps an unchanged copy, so they can be changed again later.
 *
 */
@immutable
class ClipLook {
  ///
  /// Creates the look. The defaults change nothing.
  ///
  const ClipLook({
    this.quarterTurns = 0,
    this.flipped = false,
    this.brightness = 0,
    this.volume = 1,
  });

  ///
  /// Reads a look saved by [toJson]. Missing values change nothing.
  ///
  factory ClipLook.fromJson(Map<String, Object?> json) => ClipLook(
    quarterTurns: (json['quarterTurns'] as int? ?? 0) % 4,
    flipped: json['flipped'] as bool? ?? false,
    brightness: (json['brightness'] as num? ?? 0).toDouble().clamp(-1, 1),
    volume: (json['volume'] as num? ?? 1).toDouble().clamp(0, 1),
  );

  /// Clockwise quarter turns, 0 to 3.
  final int quarterTurns;

  /// Mirrored left to right, after turning.
  final bool flipped;

  /// From -1 (darkest) to 1 (lightest); 0 leaves the picture as it is.
  final double brightness;

  /// The sound's loudness, from 0 (silent) to 1 (as recorded).
  final double volume;

  /// How much [brightness] lifts or lowers every colour, as a share of
  /// full white. Used the same way by the screen's preview and the
  /// iPhone's encoder, so both look alike.
  double get colourShift => brightness * 0.25;

  /// Whether the look changes nothing.
  bool get isPlain =>
      quarterTurns == 0 && !flipped && brightness == 0 && volume == 1;

  /// Whether the picture is on its side, so its width and height swap.
  bool get sideways => quarterTurns.isOdd;

  ///
  /// A copy with the given values changed.
  ///
  ClipLook copyWith({
    int? quarterTurns,
    bool? flipped,
    double? brightness,
    double? volume,
  }) => ClipLook(
    quarterTurns: (quarterTurns ?? this.quarterTurns) % 4,
    flipped: flipped ?? this.flipped,
    brightness: brightness ?? this.brightness,
    volume: volume ?? this.volume,
  );

  ///
  /// The look as JSON, the form [ClipLook.fromJson] reads back.
  ///
  Map<String, Object?> toJson() => {
    'quarterTurns': quarterTurns,
    'flipped': flipped,
    'brightness': brightness,
    'volume': volume,
  };

  ///
  /// Looks are equal when every value matches.
  ///
  @override
  bool operator ==(Object other) =>
      other is ClipLook &&
      other.quarterTurns == quarterTurns &&
      other.flipped == flipped &&
      other.brightness == brightness &&
      other.volume == volume;

  @override
  int get hashCode => Object.hash(quarterTurns, flipped, brightness, volume);
}

/* *****************************************
 *
 * A clip's own choice of font, size and place for its date and caption.
 * Each one left null follows the movie's settings.
 *
 */
@immutable
class ClipText {
  ///
  /// Creates the choice. The defaults follow the movie in everything.
  ///
  const ClipText({this.font, this.size, this.position});

  ///
  /// Reads a choice saved by [toJson]. Unknown values follow the movie.
  ///
  factory ClipText.fromJson(Map<String, Object?> json) {
    T? pick<T extends Enum>(List<T> values, Object? name) =>
        values.where((v) => v.name == name).firstOrNull;
    return ClipText(
      font: pick(CaptionFont.values, json['font']),
      size: pick(CaptionSize.values, json['size']),
      position: pick(CaptionPosition.values, json['position']),
    );
  }

  final CaptionFont? font;
  final CaptionSize? size;
  final CaptionPosition? position;

  /// Whether the clip follows the movie in everything.
  bool get followsMovie => font == null && size == null && position == null;

  ///
  /// The movie's [style] with this clip's own choices put in.
  ///
  MovieStyle applyTo(MovieStyle style) => style.copyWith(
    font: font ?? style.font,
    size: size ?? style.size,
    position: position ?? style.position,
  );

  ///
  /// The choice as JSON, the form [ClipText.fromJson] reads back. Values
  /// that follow the movie are left out.
  ///
  Map<String, Object?> toJson() => {
    'font': ?font?.name,
    'size': ?size?.name,
    'position': ?position?.name,
  };

  ///
  /// Choices are equal when every value matches.
  ///
  @override
  bool operator ==(Object other) =>
      other is ClipText &&
      other.font == font &&
      other.size == size &&
      other.position == position;

  @override
  int get hashCode => Object.hash(font, size, position);
}
