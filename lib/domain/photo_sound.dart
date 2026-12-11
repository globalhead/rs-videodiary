import 'photo_effect.dart';

/* *****************************************
 *
 * A short sound given to a photo clip, so a photo isn't a stretch of
 * silence in the movie. The sounds are made by tool/make_photo_sounds.py
 * and kept in assets/sounds. [matchEffect] picks the sound that suits the
 * photo's effect. Every sound plays from the very start of the clip.
 *
 */
enum PhotoSound {
  none,
  matchEffect,
  whoosh,
  pop,
  boing,
  ding,
  click,
  chime,
  thump,
  sparkle;

  ///
  /// The sound that plays with [effect]: this one, or for [matchEffect]
  /// the one that suits the effect. Null for [none].
  ///
  PhotoSound? playedWith(PhotoEffect effect) => switch (this) {
    none => null,
    matchEffect => switch (effect) {
      PhotoEffect.none => ding,
      PhotoEffect.bounceIn || PhotoEffect.bounceIntoCameraIn => boing,
      PhotoEffect.shakeLeftRightIn || PhotoEffect.shakeUpDownIn => thump,
      PhotoEffect.expandIn => pop,
      PhotoEffect.spinIn => sparkle,
      PhotoEffect.swipeInLeft ||
      PhotoEffect.swipeInRight ||
      PhotoEffect.swipeInFromAbove ||
      PhotoEffect.swipeInFromBelow => whoosh,
      PhotoEffect.wiggle => click,
    },
    _ => this,
  };

  ///
  /// The app asset holding the sound. Only for the sounds themselves,
  /// not [none] or [matchEffect].
  ///
  String get asset => 'assets/sounds/photo_$name.wav';
}
