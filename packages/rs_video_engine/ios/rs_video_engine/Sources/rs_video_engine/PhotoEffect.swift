import CoreImage
import Foundation

/* *****************************************
 *
 * A movement given to a photo clip. The sums match PhotoEffect in the
 * app's Dart code (lib/domain/photo_effect.dart), which runs the screen's
 * preview, so the clip moves as the preview did. The intros move only at
 * the start and are at rest from `restsAfter` on; the others start at
 * rest. The thumbnail is taken where the photo is at rest.
 *
 */
enum PhotoEffect: String {
  case bounceIn
  case shakeLeftRightIn
  case shakeUpDownIn
  case bounceIntoCameraIn
  case expandIn
  case spinIn
  case swipeInLeft
  case swipeInRight
  case swipeInFromAbove
  case swipeInFromBelow
  case wiggle

  /// What shows where the moving photo uncovers its frame: dark grey,
  /// 0x2C2C2E.
  static let background = CIColor(
    red: 44.0 / 255, green: 44.0 / 255, blue: 46.0 / 255)

  /// How small expandIn and spinIn start, as a share of the frame.
  static let smallest = 0.01

  /// Seconds after which an intro is at rest for good; 0 for the effect
  /// that starts at rest instead.
  var restsAfter: Double {
    switch self {
    case .bounceIn: return 3 / 6.4
    case .shakeLeftRightIn, .shakeUpDownIn: return 0.5
    case .bounceIntoCameraIn: return 3 / 4.8
    case .expandIn, .spinIn: return 0.3
    case .swipeInLeft, .swipeInRight, .swipeInFromAbove, .swipeInFromBelow: return 0.175
    case .wiggle: return 0
    }
  }

  ///
  /// Where the photo is [t] seconds in: shifted by dx and dy (shares of
  /// the frame; positive is right and down), turned clockwise by `turn`
  /// radians and enlarged by `scale`.
  ///
  func motion(at t: Double) -> (dx: Double, dy: Double, turn: Double, scale: Double) {
    let fade = restsAfter == 0 ? 1.0 : 1 - min(1.0, t / restsAfter)
    let ease = fade * fade * fade
    switch self {
    case .bounceIn:
      return (0, -0.12 * fade * abs(sin(.pi * 6.4 * t)), 0, 1)
    case .shakeLeftRightIn:
      return (0.05 * fade * sin(2 * .pi * 12 * t), 0, 0, 1)
    case .shakeUpDownIn:
      return (0, 0.05 * fade * sin(2 * .pi * 12 * t), 0, 1)
    case .bounceIntoCameraIn:
      return (0, 0, 0, 1 + 0.25 * fade * abs(sin(.pi * 4.8 * t)))
    case .expandIn:
      return (0, 0, 0, max(Self.smallest, 1 - ease))
    case .spinIn:
      return (0, 0, -2 * .pi * ease, max(Self.smallest, 1 - ease))
    case .swipeInLeft:
      return (ease, 0, 0, 1)
    case .swipeInRight:
      return (-ease, 0, 0, 1)
    case .swipeInFromAbove:
      return (0, -ease, 0, 1)
    case .swipeInFromBelow:
      return (0, ease, 0, 1)
    case .wiggle:
      return (0, 0, 0.05 * sin(2 * .pi * 4 * t), 1)
    }
  }

  ///
  /// [image], a frame of [size] at the origin, moved as it is [t] seconds
  /// in, over the dark grey background.
  ///
  func move(_ image: CIImage, in size: CGSize, at t: Double) -> CIImage {
    let m = motion(at: t)
    let cx = size.width / 2
    let cy = size.height / 2
    // Core Image's y axis points up, so down and clockwise flip sign.
    let moved = image.transformed(
      by: CGAffineTransform(translationX: -cx, y: -cy)
        .concatenating(CGAffineTransform(scaleX: m.scale, y: m.scale))
        .concatenating(CGAffineTransform(rotationAngle: -m.turn))
        .concatenating(
          CGAffineTransform(
            translationX: cx + m.dx * size.width, y: cy - m.dy * size.height)))
    let frame = CGRect(origin: .zero, size: size)
    return moved.composited(over: CIImage(color: PhotoEffect.background).cropped(to: frame))
      .cropped(to: frame)
  }
}
