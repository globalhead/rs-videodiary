import 'package:flutter_test/flutter_test.dart';
import 'package:rs_videodiary/domain/clip_look.dart';
import 'package:rs_videodiary/domain/photo_effect.dart';

void main() {
  test('every effect starts at rest, so the thumbnail is the photo', () {
    for (final effect in PhotoEffect.values) {
      expect(effect.at(0), PhotoEffect.still, reason: effect.name);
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
