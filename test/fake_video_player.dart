import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/* *****************************************
 *
 * A video player that plays nothing: every video is 30 seconds long,
 * 1920 by 1080, and stays where it was put, so screens with a player can
 * be tested.
 *
 */
class FakeVideoPlayer extends VideoPlayerPlatform {
  final _events = <int, StreamController<VideoEvent>>{};
  final _positions = <int, Duration>{};
  int _next = 0;

  ///
  /// Makes this the player every [VideoPlayerController] uses.
  ///
  static FakeVideoPlayer install() {
    final player = FakeVideoPlayer();
    VideoPlayerPlatform.instance = player;
    return player;
  }

  /// Every seek asked for, in order.
  final seeks = <Duration>[];

  /// While set, seeks wait for it, like a real player finding a frame.
  Completer<void>? holdSeeks;

  @override
  Future<void> init() async {}

  @override
  Future<int?> create(DataSource dataSource) => _create();

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) => _create();

  ///
  /// Gives the new player an id and reports it ready.
  ///
  Future<int> _create() async {
    final id = _next++;
    final events = StreamController<VideoEvent>();
    _events[id] = events;
    _positions[id] = Duration.zero;
    events.add(
      VideoEvent(
        eventType: VideoEventType.initialized,
        duration: const Duration(seconds: 30),
        size: const Size(1920, 1080),
      ),
    );
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _events[playerId]!.stream;

  @override
  Future<void> dispose(int playerId) async {
    await _events.remove(playerId)?.close();
    _positions.remove(playerId);
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> play(int playerId) async {}

  @override
  Future<void> pause(int playerId) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> seekTo(int playerId, Duration position) async {
    seeks.add(position);
    await holdSeeks?.future;
    _positions[playerId] = position;
  }

  @override
  Future<Duration> getPosition(int playerId) async =>
      _positions[playerId] ?? Duration.zero;

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(
    int playerId,
    bool preventsDisplaySleepDuringVideoPlayback,
  ) async {}

  @override
  Widget buildView(int playerId) => const SizedBox.expand();

  @override
  Widget buildViewWithOptions(VideoViewOptions options) =>
      const SizedBox.expand();
}
