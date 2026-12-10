import 'package:meta/meta.dart';

import 'caption_font.dart';
import 'movie.dart';
import 'photo_effect.dart';
import 'photo_sound.dart';

/// The part of a picture that shows, in shares of its width and height
/// (0 to 1) measured from its top left corner.
typedef CropBox = ({double left, double top, double width, double height});

/* *****************************************
 *
 * How a clip's picture and sound are changed from what was cut: turned in
 * quarter turns, mirrored, its light and colour changed, darkened at the
 * edges, enlarged to fill the movie's frame and moved within it, made
 * quieter, and a photo given a short sound. The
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
    this.brilliance = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.vibrance = 0,
    this.vignette = 0,
    this.volume = 1,
    this.fill = false,
    this.zoom = 1,
    this.panX = 0,
    this.panY = 0,
    this.effect = PhotoEffect.none,
    this.sound = PhotoSound.none,
  });

  /// The most a filled picture can be enlarged.
  static const double maxZoom = 4;

  /// The shape of a landscape movie's frame, used when no other is given.
  static const double frameAspect = 16 / 9;

  ///
  /// Reads a look saved by [toJson]. Missing values change nothing.
  ///
  factory ClipLook.fromJson(Map<String, Object?> json) => ClipLook(
    quarterTurns: (json['quarterTurns'] as int? ?? 0) % 4,
    flipped: json['flipped'] as bool? ?? false,
    brightness: (json['brightness'] as num? ?? 0).toDouble().clamp(-1, 1),
    brilliance: (json['brilliance'] as num? ?? 0).toDouble().clamp(-1, 1),
    contrast: (json['contrast'] as num? ?? 0).toDouble().clamp(-1, 1),
    saturation: (json['saturation'] as num? ?? 0).toDouble().clamp(-1, 1),
    vibrance: (json['vibrance'] as num? ?? 0).toDouble().clamp(-1, 1),
    vignette: (json['vignette'] as num? ?? 0).toDouble().clamp(0, 1),
    volume: (json['volume'] as num? ?? 1).toDouble().clamp(0, 1),
    fill: json['fill'] as bool? ?? false,
    zoom: (json['zoom'] as num? ?? 1).toDouble().clamp(1, maxZoom),
    panX: (json['panX'] as num? ?? 0).toDouble().clamp(-1, 1),
    panY: (json['panY'] as num? ?? 0).toDouble().clamp(-1, 1),
    effect:
        PhotoEffect.values.where((e) => e.name == json['effect']).firstOrNull ??
        PhotoEffect.none,
    sound:
        PhotoSound.values.where((e) => e.name == json['sound']).firstOrNull ??
        PhotoSound.none,
  );

  /// Clockwise quarter turns, 0 to 3.
  final int quarterTurns;

  /// Mirrored left to right, after turning.
  final bool flipped;

  /// From -1 (darkest) to 1 (lightest); 0 leaves the picture as it is.
  final double brightness;

  /// From -1 to 1: lifts the shadows and dark middle tones (or sinks
  /// them), keeping black and white where they are.
  final double brilliance;

  /// From -1 (flat) to 1 (punchy): spreads tones away from middle grey.
  final double contrast;

  /// From -1 (grey) to 1: makes every colour stronger or weaker.
  final double saturation;

  /// From -1 to 1: like [saturation], but mostly for colours that are
  /// still muted, so skin and already-strong colours change less.
  final double vibrance;

  /// From 0 (none) to 1: darkens the frame towards its corners.
  final double vignette;

  /// The sound's loudness, from 0 (silent) to 1 (as recorded).
  final double volume;

  /// Whether the picture fills the whole frame, cut off where it doesn't
  /// fit, instead of showing whole with black bars.
  final bool fill;

  /// How much a filled picture is enlarged beyond just filling the frame,
  /// from 1 to [maxZoom].
  final double zoom;

  /// Where a filled picture sits, from -1 (its left edge showing) to 1
  /// (its right edge showing); 0 is the middle.
  final double panX;

  /// Where a filled picture sits, from -1 (its top showing) to 1 (its
  /// bottom showing); 0 is the middle.
  final double panY;

  /// How a photo clip moves; videos keep [PhotoEffect.none].
  final PhotoEffect effect;

  /// The short sound a photo clip makes; videos keep [PhotoSound.none].
  final PhotoSound sound;

  /// How much [brightness] lifts or lowers every colour, as a share of
  /// full white. Used the same way by the screen's preview and the
  /// iPhone's encoder, so both look alike.
  double get colourShift => brightness * 0.25;

  /// Whether any of the light and colour settings is changed, so the
  /// picture's colours need working on.
  bool get hasTone =>
      brightness != 0 ||
      brilliance != 0 ||
      contrast != 0 ||
      saturation != 0 ||
      vibrance != 0;

  /// Whether the look changes nothing.
  bool get isPlain =>
      quarterTurns == 0 &&
      !flipped &&
      !hasTone &&
      vignette == 0 &&
      volume == 1 &&
      !fill &&
      effect == PhotoEffect.none &&
      sound == PhotoSound.none;

  /// Whether the picture is on its side, so its width and height swap.
  bool get sideways => quarterTurns.isOdd;

  ///
  /// The part of the turned and mirrored picture that fills the frame,
  /// for a picture [aspect] times as wide as it's high. Null when the
  /// picture shows whole. The screen's preview and the iPhone's encoder
  /// both use it, so they show the same part.
  ///
  CropBox? cropFor(double aspect, {double frame = frameAspect}) {
    if (!fill || aspect <= 0) return null;
    // Just filling the frame: a wider picture loses its sides, a taller
    // one its top and bottom. Enlarging shows less of both.
    final width = (aspect > frame ? frame / aspect : 1) / zoom;
    final height = (aspect > frame ? 1 : aspect / frame) / zoom;
    return (
      left: (1 - width) * (panX + 1) / 2,
      top: (1 - height) * (panY + 1) / 2,
      width: width,
      height: height,
    );
  }

  ///
  /// A copy with the given values changed.
  ///
  ClipLook copyWith({
    int? quarterTurns,
    bool? flipped,
    double? brightness,
    double? brilliance,
    double? contrast,
    double? saturation,
    double? vibrance,
    double? vignette,
    double? volume,
    bool? fill,
    double? zoom,
    double? panX,
    double? panY,
    PhotoEffect? effect,
    PhotoSound? sound,
  }) => ClipLook(
    quarterTurns: (quarterTurns ?? this.quarterTurns) % 4,
    flipped: flipped ?? this.flipped,
    brightness: brightness ?? this.brightness,
    brilliance: brilliance ?? this.brilliance,
    contrast: contrast ?? this.contrast,
    saturation: saturation ?? this.saturation,
    vibrance: vibrance ?? this.vibrance,
    vignette: vignette ?? this.vignette,
    volume: volume ?? this.volume,
    fill: fill ?? this.fill,
    zoom: (zoom ?? this.zoom).clamp(1, maxZoom),
    panX: (panX ?? this.panX).clamp(-1, 1),
    panY: (panY ?? this.panY).clamp(-1, 1),
    effect: effect ?? this.effect,
    sound: sound ?? this.sound,
  );

  ///
  /// The look as JSON, the form [ClipLook.fromJson] reads back.
  ///
  Map<String, Object?> toJson() => {
    'quarterTurns': quarterTurns,
    'flipped': flipped,
    'brightness': brightness,
    'brilliance': brilliance,
    'contrast': contrast,
    'saturation': saturation,
    'vibrance': vibrance,
    'vignette': vignette,
    'volume': volume,
    'fill': fill,
    'zoom': zoom,
    'panX': panX,
    'panY': panY,
    'effect': effect.name,
    'sound': sound.name,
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
      other.brilliance == brilliance &&
      other.contrast == contrast &&
      other.saturation == saturation &&
      other.vibrance == vibrance &&
      other.vignette == vignette &&
      other.volume == volume &&
      other.fill == fill &&
      other.zoom == zoom &&
      other.panX == panX &&
      other.panY == panY &&
      other.effect == effect &&
      other.sound == sound;

  @override
  int get hashCode => Object.hash(
    quarterTurns,
    flipped,
    brightness,
    brilliance,
    contrast,
    saturation,
    vibrance,
    vignette,
    volume,
    fill,
    zoom,
    panX,
    panY,
    effect,
    sound,
  );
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
  const ClipText({this.font, this.size, this.position, this.align});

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
      align: pick(CaptionAlign.values, json['align']),
    );
  }

  final CaptionFont? font;
  final CaptionSize? size;
  final CaptionPosition? position;
  final CaptionAlign? align;

  /// Whether the clip follows the movie in everything.
  bool get followsMovie =>
      font == null && size == null && position == null && align == null;

  ///
  /// The movie's [style] with this clip's own choices put in.
  ///
  MovieStyle applyTo(MovieStyle style) => style.copyWith(
    font: font ?? style.font,
    size: size ?? style.size,
    position: position ?? style.position,
    align: align ?? style.align,
  );

  ///
  /// The choice as JSON, the form [ClipText.fromJson] reads back. Values
  /// that follow the movie are left out.
  ///
  Map<String, Object?> toJson() => {
    'font': ?font?.name,
    'size': ?size?.name,
    'position': ?position?.name,
    'align': ?align?.name,
  };

  ///
  /// Choices are equal when every value matches.
  ///
  @override
  bool operator ==(Object other) =>
      other is ClipText &&
      other.font == font &&
      other.size == size &&
      other.position == position &&
      other.align == align;

  @override
  int get hashCode => Object.hash(font, size, position, align);
}
