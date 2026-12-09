// The live preview of a clip's light and colour on the cutting screen.
// The same sums as lib/domain/tone.dart and the iPhone's Tone.swift, so
// the saved clip looks as the preview did. Change all three together.
// The vignette is drawn separately, over the frame.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uShift;
uniform float uBrilliance;
uniform float uContrast;
uniform float uSaturation;
uniform float uVibrance;
uniform sampler2D uTexture;

out vec4 fragColor;

const vec3 kLuma = vec3(0.2126, 0.7152, 0.0722);

void main() {
  vec2 uv = FlutterFragCoord().xy / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  vec4 s = texture(uTexture, uv);
  float a = s.a;
  if (a <= 0.0) {
    fragColor = vec4(0.0);
    return;
  }
  vec3 c = s.rgb / a + vec3(uShift);

  float luma = clamp(dot(c, kLuma), 0.0, 1.0);
  if (luma > 0.0) {
    float lifted = luma + uBrilliance * 0.6 * luma * (1.0 - luma) * (1.0 - luma);
    c *= lifted / luma;
  }

  float spread = max(0.0, 1.0 + uContrast * 0.8);
  c = (c - vec3(0.5)) * spread + vec3(0.5);

  float grey = dot(c, kLuma);
  c = vec3(grey) + (c - vec3(grey)) * max(0.0, 1.0 + uSaturation);

  float muted = 1.0 - clamp(max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b)), 0.0, 1.0);
  float grey2 = dot(c, kLuma);
  c = vec3(grey2) + (c - vec3(grey2)) * max(0.0, 1.0 + uVibrance * muted);

  c = clamp(c, 0.0, 1.0);
  fragColor = vec4(c * a, a);
}
