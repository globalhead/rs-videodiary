import 'dart:math' as math;

import 'clip_look.dart';

/* *****************************************
 *
 * The sums that change a clip's light and colour, and where its vignette
 * darkens. The screen's live preview runs the same sums in
 * shaders/look.frag and the iPhone's encoder in Tone.swift, so the saved
 * clip looks as the preview did. Change all three together.
 *
 * Colours are sRGB values from 0 to 1, worked on in this order:
 * brightness, brilliance, contrast, saturation, vibrance.
 *
 */
abstract final class Tone {
  /// How bright each colour counts as, for keeping tones while colours
  /// change (Rec. 709).
  static const lumaRed = 0.2126;
  static const lumaGreen = 0.7152;
  static const lumaBlue = 0.0722;

  /// How far, as shares of half the frame's diagonal, the vignette starts
  /// and reaches its full darkness (at the corners).
  static const vignetteInner = 0.4;
  static const vignetteOuter = 1.0;

  /// How dark the corners get at full vignette: this share of black.
  static const vignetteDarkest = 0.75;

  ///
  /// One colour changed by [look]'s light and colour settings.
  ///
  static (double, double, double) apply(
    ClipLook look,
    double red,
    double green,
    double blue,
  ) {
    var r = red + look.colourShift;
    var g = green + look.colourShift;
    var b = blue + look.colourShift;

    // Brilliance: a curve on brightness that moves the dark half most and
    // leaves black and white alone; the colour keeps its hue.
    final luma = _luma(r, g, b).clamp(0.0, 1.0);
    if (luma > 0) {
      final lifted =
          luma + look.brilliance * 0.6 * luma * (1 - luma) * (1 - luma);
      final ratio = lifted / luma;
      r *= ratio;
      g *= ratio;
      b *= ratio;
    }

    final spread = math.max(0.0, 1 + look.contrast * 0.8);
    r = (r - 0.5) * spread + 0.5;
    g = (g - 0.5) * spread + 0.5;
    b = (b - 0.5) * spread + 0.5;

    final grey = _luma(r, g, b);
    final strength = math.max(0.0, 1 + look.saturation);
    r = grey + (r - grey) * strength;
    g = grey + (g - grey) * strength;
    b = grey + (b - grey) * strength;

    // Vibrance: as saturation, scaled by how muted the colour still is.
    final muted =
        1 -
        (math.max(r, math.max(g, b)) - math.min(r, math.min(g, b))).clamp(
          0.0,
          1.0,
        );
    final grey2 = _luma(r, g, b);
    final boost = math.max(0.0, 1 + look.vibrance * muted);
    r = grey2 + (r - grey2) * boost;
    g = grey2 + (g - grey2) * boost;
    b = grey2 + (b - grey2) * boost;

    return (r.clamp(0.0, 1.0), g.clamp(0.0, 1.0), b.clamp(0.0, 1.0));
  }

  ///
  /// How much black the vignette lays over a point [distance] from the
  /// frame's centre, as a share of half the frame's diagonal: nothing
  /// inside [vignetteInner], rising evenly to [vignetteDarkest] times
  /// [amount] at [vignetteOuter].
  ///
  static double vignetteAt(double amount, double distance) {
    final t = ((distance - vignetteInner) / (vignetteOuter - vignetteInner))
        .clamp(0.0, 1.0);
    return amount * vignetteDarkest * t;
  }

  static double _luma(double r, double g, double b) =>
      r * lumaRed + g * lumaGreen + b * lumaBlue;
}
