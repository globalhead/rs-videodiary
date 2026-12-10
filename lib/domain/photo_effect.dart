import 'dart:math' as math;

/// Where a photo is moved to at one moment: shifted by [dx] and [dy]
/// (shares of the frame's width and height; positive is right and down),
/// turned clockwise by [turn] radians and enlarged by [scale], all around
/// the frame's middle.
typedef PhotoMotion = ({double dx, double dy, double turn, double scale});

/* *****************************************
 *
 * A movement given to a photo clip so it isn't just a still picture. The
 * same sums run on the screen's preview and in the iPhone's encoder
 * (PhotoEffect.swift), so both move alike. The intros move only at the
 * start and are at rest from [restsAfter] on; the others start at rest
 * and keep moving. The clip's thumbnail is taken where the photo is at
 * rest, so it shows the photo as it is. Where a movement uncovers the
 * frame's edge, [background] shows.
 *
 */
enum PhotoEffect {
  none,
  bounceIn,
  shakeLeftRightIn,
  shakeUpDownIn,
  bounceIntoCameraIn,
  expandIn,
  spinIn,
  swipeInLeft,
  swipeInRight,
  swipeInFromAbove,
  swipeInFromBelow,
  wiggle;

  /// What shows where a moving photo uncovers its frame: a dark grey.
  static const int background = 0xFF2C2C2E;

  /// The photo at rest.
  static const PhotoMotion still = (dx: 0, dy: 0, turn: 0, scale: 1);

  /// How small expandIn and spinIn start, as a share of the frame. Not
  /// nothing, so the picture can still be drawn.
  static const smallest = 0.01;

  ///
  /// Seconds after which an intro is at rest for good, a whole number of
  /// its moves so it settles smoothly; 0 for the effect that starts at
  /// rest instead.
  ///
  double get restsAfter => switch (this) {
    bounceIn => 3 / 6.4,
    shakeLeftRightIn || shakeUpDownIn => 0.5,
    bounceIntoCameraIn => 3 / 4.8,
    expandIn || spinIn => 0.3,
    swipeInLeft ||
    swipeInRight ||
    swipeInFromAbove ||
    swipeInFromBelow => 0.175,
    _ => 0,
  };

  ///
  /// Where the photo is [seconds] into the clip.
  ///
  PhotoMotion at(double seconds) {
    final t = seconds;
    // The intros fade out their movement and then stay at rest; [ease]
    // slows a sweep or growth as it arrives.
    final double fade = restsAfter == 0
        ? 1.0
        : 1 - math.min(1.0, t / restsAfter);
    final ease = fade * fade * fade;
    switch (this) {
      case none:
        return still;
      case bounceIn:
        // Three hops, each lower, 6.4 a second.
        return (
          dx: 0,
          dy: -0.12 * fade * math.sin(math.pi * 6.4 * t).abs(),
          turn: 0,
          scale: 1,
        );
      case shakeLeftRightIn:
        // Six shakes in half a second, dying away.
        return (
          dx: 0.05 * fade * math.sin(2 * math.pi * 12 * t),
          dy: 0,
          turn: 0,
          scale: 1,
        );
      case shakeUpDownIn:
        return (
          dx: 0,
          dy: 0.05 * fade * math.sin(2 * math.pi * 12 * t),
          turn: 0,
          scale: 1,
        );
      case bounceIntoCameraIn:
        // Three springs towards the camera, each smaller.
        return (
          dx: 0,
          dy: 0,
          turn: 0,
          scale: 1 + 0.25 * fade * math.sin(math.pi * 4.8 * t).abs(),
        );
      case expandIn:
        // Grows from the middle to the whole frame.
        return (dx: 0, dy: 0, turn: 0, scale: math.max(smallest, 1 - ease));
      case spinIn:
        // Grows from the middle while turning once around.
        return (
          dx: 0,
          dy: 0,
          turn: -2 * math.pi * ease,
          scale: math.max(smallest, 1 - ease),
        );
      case swipeInLeft:
        // Swept in from beyond the right edge, moving left.
        return (dx: ease, dy: 0, turn: 0, scale: 1);
      case swipeInRight:
        // From beyond the left edge, moving right.
        return (dx: -ease, dy: 0, turn: 0, scale: 1);
      case swipeInFromAbove:
        // From beyond the top edge, moving down.
        return (dx: 0, dy: -ease, turn: 0, scale: 1);
      case swipeInFromBelow:
        // From beyond the bottom edge, moving up.
        return (dx: 0, dy: ease, turn: 0, scale: 1);
      case wiggle:
        // Rocks about three degrees each way, four times a second.
        return (
          dx: 0,
          dy: 0,
          turn: 0.05 * math.sin(2 * math.pi * 4 * t),
          scale: 1,
        );
    }
  }
}
