import 'package:flutter_test/flutter_test.dart';
import 'package:rs_videodiary/domain/clip_look.dart';
import 'package:rs_videodiary/domain/photo_effect.dart';

/// Matches a motion at rest, give or take rounding.
final _near = predicate<PhotoMotion>(
  (m) =>
      m.dx.abs() < 1e-9 &&
      m.dy.abs() < 1e-9 &&
      m.turn.abs() < 1e-9 &&
      (m.scale - 1).abs() < 1e-9,
  'at rest',
);

void main() {
  test('every effect is at rest where the thumbnail is taken', () {
    for (final effect in PhotoEffect.values) {
      expect(effect.at(effect.restsAfter), _near, reason: effect.name);
    }
  });

  test('an intro moves at the start, then stays at rest', () {
    const intros = [
      PhotoEffect.bounceIn,
      PhotoEffect.shakeLeftRightIn,
      PhotoEffect.shakeUpDownIn,
      PhotoEffect.bounceIntoCameraIn,
      PhotoEffect.expandIn,
      PhotoEffect.spinIn,
      PhotoEffect.swipeInLeft,
      PhotoEffect.swipeInRight,
      PhotoEffect.swipeInFromAbove,
      PhotoEffect.swipeInFromBelow,
    ];
    for (final effect in intros) {
      // Quick: settled within three quarters of a second.
      expect(effect.restsAfter, inInclusiveRange(0.15, 0.75));
      final early = effect.at(0.1);
      expect(
        early.dx != 0 || early.dy != 0 || early.scale != 1,
        isTrue,
        reason: effect.name,
      );
      for (var t = effect.restsAfter; t < 4; t += 0.1) {
        expect(effect.at(t), _near, reason: '${effect.name} at $t');
      }
    }
    // The swipes start a whole frame away and arrive within a fifth of a
    // second.
    expect(PhotoEffect.swipeInLeft.at(0).dx, 1);
    expect(PhotoEffect.swipeInRight.at(0).dx, -1);
    expect(PhotoEffect.swipeInFromAbove.at(0).dy, -1);
    expect(PhotoEffect.swipeInFromBelow.at(0).dy, 1);
    expect(PhotoEffect.swipeInLeft.restsAfter, lessThan(0.2));
    // Expand in starts as a dot in the middle and grows to the frame.
    expect(PhotoEffect.expandIn.at(0).scale, PhotoEffect.smallest);
    expect(PhotoEffect.expandIn.at(0.15).scale, inExclusiveRange(0.5, 1));
    // Spin in grows the same way while turning once around.
    expect(
      PhotoEffect.spinIn.at(0).turn,
      closeTo(-2 * 3.141592653589793, 1e-9),
    );
    expect(PhotoEffect.spinIn.at(0.15).scale, inExclusiveRange(0.5, 1));
    // The bounces only go up from rest, and towards the camera.
    for (var t = 0.0; t < 2; t += 0.05) {
      expect(PhotoEffect.bounceIn.at(t).dy, lessThanOrEqualTo(0));
      expect(
        PhotoEffect.bounceIntoCameraIn.at(t).scale,
        greaterThanOrEqualTo(1),
      );
    }
  });

  test('wiggle rocks to and fro and keeps going', () {
    final wiggle = PhotoEffect.wiggle.at(1 / 16);
    expect(wiggle.turn, isNot(0));
    expect(wiggle.dx, 0);
    // Rocks four times a second: furthest after a 16th of a second.
    expect(wiggle.turn, closeTo(0.05, 1e-9));
  });

  test('an effect makes the look not plain and survives saving', () {
    const look = ClipLook(effect: PhotoEffect.bounceIn);
    expect(look.isPlain, isFalse);
    expect(ClipLook.fromJson(look.toJson()), look);
    expect(ClipLook.fromJson(const {}).effect, PhotoEffect.none);
  });
}
