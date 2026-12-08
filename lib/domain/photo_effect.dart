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
 * (MediaTools.swift), so both move alike. Every effect starts at rest, so
 * the clip's first frame, its thumbnail, is the photo as it is. Where a
 * movement uncovers the frame's edge, [background] shows.
 *
 */
enum PhotoEffect {
  none,
  wiggle,
  shakeLeftRight,
  shakeUpDown,
  bounce,
  bounceIntoCamera;

  /// What shows where a moving photo uncovers its frame: a dark grey.
  static const int background = 0xFF2C2C2E;

  /// The photo at rest.
  static const PhotoMotion still = (dx: 0, dy: 0, turn: 0, scale: 1);

  ///
  /// Where the photo is [seconds] into the clip.
  ///
  PhotoMotion at(double seconds) {
    final t = seconds;
    switch (this) {
      case none:
        return still;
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
        // Hops up off the bottom and lands, 1.6 times a second.
        return (
          dx: 0,
          dy: -0.06 * math.sin(math.pi * 1.6 * t).abs(),
          turn: 0,
          scale: 1,
        );
      case bounceIntoCamera:
        // Springs towards the camera and back, 1.2 times a second.
        return (
          dx: 0,
          dy: 0,
          turn: 0,
          scale: 1 + 0.15 * math.sin(math.pi * 1.2 * t).abs(),
        );
    }
  }
}
