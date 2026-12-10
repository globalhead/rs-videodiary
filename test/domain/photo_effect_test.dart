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
      PhotoEffect.swipeInLeft,
      PhotoEffect.swipeInRight,
    ];
    for (final effect in intros) {
      expect(effect.restsAfter, inInclusiveRange(0.3, 1.5));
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
    // The swipes start a whole frame away and arrive within half a second.
    expect(PhotoEffect.swipeInLeft.at(0).dx, 1);
    expect(PhotoEffect.swipeInRight.at(0).dx, -1);
    expect(PhotoEffect.swipeInLeft.restsAfter, lessThan(0.5));
    // Expand in starts as a dot in the middle and grows to the frame.
    expect(PhotoEffect.expandIn.at(0).scale, PhotoEffect.smallest);
    expect(PhotoEffect.expandIn.at(0.3).scale, inExclusiveRange(0.5, 1));
    // The bounces only go up from rest, and towards the camera.
    for (var t = 0.0; t < 2; t += 0.05) {
      expect(PhotoEffect.bounceIn.at(t).dy, lessThanOrEqualTo(0));
      expect(
        PhotoEffect.bounceIntoCameraIn.at(t).scale,
        greaterThanOrEqualTo(1),
      );
    }
  });

  test('each effect moves the way its name says', () {
    final wiggle = PhotoEffect.wiggle.at(1 / 16);
    expect(wiggle.turn, isNot(0));
    expect(wiggle.dx, 0);
    // Rocks four times a second: furthest after a 16th of a second.
    expect(wiggle.turn, closeTo(0.05, 1e-9));
    final sideways = PhotoEffect.shakeLeftRight.at(1 / 24);
    expect(sideways.dx, isNot(0));
    expect(sideways.dy, 0);
    final upDown = PhotoEffect.shakeUpDown.at(1 / 24);
    expect(upDown.dy, isNot(0));
    expect(upDown.dx, 0);
    // Both shakes go to and fro six times a second: at the far side after
    // a 24th of a second, back in the middle after a 12th.
    expect(sideways.dx, closeTo(0.03, 1e-9));
    expect(PhotoEffect.shakeUpDown.at(1 / 12).dy, closeTo(0, 1e-9));
    // Bounce hops 3.2 times a second and bounce into camera springs 2.4
    // times: highest and nearest after half a hop.
    expect(PhotoEffect.bounce.at(1 / 6.4).dy, closeTo(-0.06, 1e-9));
    expect(PhotoEffect.bounceIntoCamera.at(1 / 4.8).scale, closeTo(1.15, 1e-9));
    // A bounce only ever goes up from where the photo rests.
    for (var t = 0.0; t < 2; t += 0.05) {
      expect(PhotoEffect.bounce.at(t).dy, lessThanOrEqualTo(0));
      expect(PhotoEffect.bounceIntoCamera.at(t).scale, greaterThanOrEqualTo(1));
    }
  });

  test('an effect makes the look not plain and survives saving', () {
    const look = ClipLook(effect: PhotoEffect.bounce);
    expect(look.isPlain, isFalse);
    expect(ClipLook.fromJson(look.toJson()), look);
    expect(ClipLook.fromJson(const {}).effect, PhotoEffect.none);
  });
}
