import 'dart:async';

import 'package:rs_video_engine/rs_video_engine.dart';

import '../../domain/movie.dart';

///
/// Plays one beat of [sound] lasting [every] seconds: the hit at its
/// start now, and the later ones on timers, which are returned so they can
/// be stopped. At the media volume, as loud as the app's videos.
///
List<Timer> playBeatOnce(VideoEngine engine, BeatSound sound, double every) {
  final later = <Timer>[];
  for (final hit in sound.hitsIn(every)) {
    void play() => unawaited(engine.playSound(hit.asset, asMedia: true));
    if (hit.at <= 0) {
      play();
    } else {
      later.add(Timer(Duration(milliseconds: (hit.at * 1000).round()), play));
    }
  }
  return later;
}
