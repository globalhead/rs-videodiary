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
  swipeInLeft,
  swipeInRight,
  wiggle,
  shakeLeftRight,
  shakeUpDown,
  bounce,
  bounceIntoCamera;

  /// What shows where a moving photo uncovers its frame: a dark grey.
  static const int background = 0xFF2C2C2E;

  /// The photo at rest.
  static const PhotoMotion still = (dx: 0, dy: 0, turn: 0, scale: 1);

  /// How small expandIn starts, as a share of the frame. Not nothing, so
  /// the picture can still be drawn.
  static const smallest = 0.01;

  ///
  /// Seconds after which an intro is at rest for good, a whole number of
  /// its moves so it settles smoothly; 0 for the effects that start at
  /// rest instead.
  ///
  double get restsAfter => switch (this) {
    bounceIn => 3 / 3.2,
    shakeLeftRightIn || shakeUpDownIn => 1,
    bounceIntoCameraIn => 3 / 2.4,
    expandIn => 0.6,
    swipeInLeft || swipeInRight => 0.35,
    _ => 0,
  };

  ///
  /// Where the photo is [seconds] into the clip.
  ///
  PhotoMotion at(double seconds) {
    final t = seconds;
    // The intros fade out their movement and then stay at rest.
    final double fade = restsAfter == 0
        ? 1.0
        : 1 - math.min(1.0, t / restsAfter);
    switch (this) {
      case none:
        return still;
      case bounceIn:
        // Three hops, from twice as high as bounce's down to nothing.
        return (
          dx: 0,
          dy: -0.12 * fade * math.sin(math.pi * 3.2 * t).abs(),
          turn: 0,
          scale: 1,
        );
      case shakeLeftRightIn:
        // Six shakes in a second, dying away.
        return (
          dx: 0.05 * fade * math.sin(2 * math.pi * 6 * t),
          dy: 0,
          turn: 0,
          scale: 1,
        );
      case shakeUpDownIn:
        return (
          dx: 0,
          dy: 0.05 * fade * math.sin(2 * math.pi * 6 * t),
          turn: 0,
          scale: 1,
        );
      case bounceIntoCameraIn:
        // Three springs towards the camera, each smaller.
        return (
          dx: 0,
          dy: 0,
          turn: 0,
          scale: 1 + 0.25 * fade * math.sin(math.pi * 2.4 * t).abs(),
        );
      case swipeInLeft:
        // Swept in fast from beyond the right edge, moving left, slowing
        // as it lands.
        return (dx: fade * fade * fade, dy: 0, turn: 0, scale: 1);
      case swipeInRight:
        // The same from beyond the left edge, moving right.
        return (dx: -fade * fade * fade, dy: 0, turn: 0, scale: 1);
      case expandIn:
        // Grows from the middle to the whole frame, slowing as it arrives.
        return (
          dx: 0,
          dy: 0,
          turn: 0,
          scale: math.max(smallest, 1 - fade * fade * fade).toDouble(),
        );
      case wiggle:
        // Rocks about three degrees each way, four times a second.
        return (
          dx: 0,
          dy: 0,
          turn: 0.05 * math.sin(2 * math.pi * 4 * t),
          scale: 1,
        );
      case shakeLeftRight:
        // Six times a second each way, as does shakeUpDown.
        return (
          dx: 0.03 * math.sin(2 * math.pi * 6 * t),
          dy: 0,
          turn: 0,
          scale: 1,
        );
      case shakeUpDown:
        return (
          dx: 0,
          dy: 0.03 * math.sin(2 * math.pi * 6 * t),
          turn: 0,
          scale: 1,
        );
      case bounce:
        // Hops up off the bottom and lands, 3.2 times a second.
        return (
          dx: 0,
          dy: -0.06 * math.sin(math.pi * 3.2 * t).abs(),
          turn: 0,
          scale: 1,
        );
      case bounceIntoCamera:
        // Springs towards the camera and back, 2.4 times a second.
        return (
          dx: 0,
          dy: 0,
          turn: 0,
          scale: 1 + 0.15 * math.sin(math.pi * 2.4 * t).abs(),
        );
    }
  }
}
