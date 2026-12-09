import CoreImage

/* *****************************************
 *
 * A clip's light and colour changes and its vignette, worked on the
 * picture as the clip is written. The same sums as the app's
 * lib/domain/tone.dart and the preview's shaders/look.frag, so the saved
 * clip looks as the preview did. Change all three together.
 *
 * The sums work on sRGB values, as the preview's do, so the picture is
 * turned from Core Image's linear colours to sRGB and back around them.
 *
 */
struct Tone {
  var shift: Double = 0
  var brilliance: Double = 0
  var contrast: Double = 0
  var saturation: Double = 0
  var vibrance: Double = 0
  var vignette: Double = 0

  /// Whether this changes nothing, so the picture can be left alone.
  var isPlain: Bool {
    shift == 0 && brilliance == 0 && contrast == 0 && saturation == 0 && vibrance == 0
      && vignette == 0
  }

  ///
  /// [image], a frame [size] big with its corner at the origin, with the
  /// light, colour and vignette changed.
  ///
  func apply(to image: CIImage, size: CGSize) -> CIImage {
    guard !isPlain, let kernel = Self.kernel else { return image }
    let srgb = image.applyingFilter("CILinearToSRGBToneCurve")
    let centre = CIVector(x: size.width / 2, y: size.height / 2)
    let halfDiagonal = max(1, hypot(size.width, size.height) / 2)
    let arguments: [Any] = [
      srgb, shift, brilliance, contrast, saturation, vibrance, centre, halfDiagonal, vignette,
    ]
    guard let out = kernel.apply(extent: srgb.extent, arguments: arguments) else {
      return image
    }
    return out.applyingFilter("CISRGBToneCurveToLinear")
  }

  /// The sums, in Core Image's kernel language. The vignette is nothing
  /// inside 0.4 of half the diagonal and darkest (0.75 black at full
  /// strength) at the corners.
  private static let kernel: CIColorKernel? = CIColorKernel(
    source: """
      kernel vec4 tone(__sample s, float shift, float brilliance, float contrast,
                       float saturation, float vibrance, vec2 centre,
                       float halfDiagonal, float vignette) {
        vec3 luma = vec3(0.2126, 0.7152, 0.0722);
        float a = s.a;
        if (a <= 0.0) { return s; }
        vec3 c = s.rgb / a + vec3(shift);

        float l = clamp(dot(c, luma), 0.0, 1.0);
        if (l > 0.0) {
          float lifted = l + brilliance * 0.6 * l * (1.0 - l) * (1.0 - l);
          c = c * (lifted / l);
        }

        float spread = max(0.0, 1.0 + contrast * 0.8);
        c = (c - vec3(0.5)) * spread + vec3(0.5);

        float grey = dot(c, luma);
        c = vec3(grey) + (c - vec3(grey)) * max(0.0, 1.0 + saturation);

        float muted = 1.0 - clamp(max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)), 0.0, 1.0);
        float grey2 = dot(c, luma);
        c = vec3(grey2) + (c - vec3(grey2)) * max(0.0, 1.0 + vibrance * muted);

        c = clamp(c, 0.0, 1.0);
        float d = distance(destCoord(), centre) / halfDiagonal;
        float t = clamp((d - 0.4) / 0.6, 0.0, 1.0);
        c = c * (1.0 - vignette * 0.75 * t);
        return vec4(c * a, a);
      }
      """)
}
