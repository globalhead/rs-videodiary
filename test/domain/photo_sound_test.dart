import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rs_videodiary/domain/clip_look.dart';
import 'package:rs_videodiary/domain/photo_effect.dart';
import 'package:rs_videodiary/domain/photo_sound.dart';

void main() {
  test('Match effect picks a sound for every effect', () {
    expect(
      PhotoSound.matchEffect.playedWith(PhotoEffect.swipeInLeft),
      PhotoSound.whoosh,
    );
    expect(
      PhotoSound.matchEffect.playedWith(PhotoEffect.expandIn),
      PhotoSound.pop,
    );
    expect(
      PhotoSound.matchEffect.playedWith(PhotoEffect.none),
      PhotoSound.ding,
    );
    for (final effect in PhotoEffect.values) {
      expect(PhotoSound.matchEffect.playedWith(effect), isNotNull);
    }
    expect(PhotoSound.none.playedWith(PhotoEffect.spinIn), isNull);
    expect(PhotoSound.chime.playedWith(PhotoEffect.spinIn), PhotoSound.chime);
  });

  test('a movement sound starts at once, an arrival sound at rest', () {
    expect(PhotoSound.whoosh.startsAt(PhotoEffect.swipeInLeft), 0);
    expect(
      PhotoSound.ding.startsAt(PhotoEffect.bounceIn),
      PhotoEffect.bounceIn.restsAfter,
    );
    expect(PhotoSound.ding.startsAt(PhotoEffect.none), 0);
  });

  test('every sound has its asset', () {
    for (final sound in PhotoSound.values) {
      if (sound == PhotoSound.none || sound == PhotoSound.matchEffect) {
        continue;
      }
      expect(File(sound.asset).existsSync(), isTrue, reason: sound.asset);
    }
  });

  test('a sound is saved with the look and makes it not plain', () {
    const look = ClipLook(sound: PhotoSound.pop);
    expect(look.isPlain, isFalse);
    expect(ClipLook.fromJson(look.toJson()), look);
    expect(ClipLook.fromJson({'sound': 'gone'}).sound, PhotoSound.none);
  });
}
