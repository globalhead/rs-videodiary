import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart' hide Clip;
import 'package:video_player/video_player.dart';

import '../../domain/clip.dart';
import '../../domain/movie.dart';
import '../../l10n/generated/app_localizations.dart';
import '../library_scope.dart';
import '../overlay/caption_layout.dart';
import '../theme.dart';

/* *****************************************
 *
 * Plays the movie before it is rendered: the clips one after another in
 * the 16:9 frame with black bars, with their dates and captions drawn by
 * the same layout the rendered movie uses.
 *
 * The next clip is loaded while the current one plays, so the switch
 * between clips is quick. Small gaps can still show; the rendered movie
 * has none.
 *
 */
class PreviewScreen extends StatefulWidget {
  ///
  /// Creates the preview for the movie with [movieId], or only of the
  /// clips in [only].
  ///
  const PreviewScreen({super.key, required this.movieId, this.only});

  final String movieId;

  /// Only these clips, in the movie's order; null for all of them.
  final Set<String>? only;

  ///
  /// Creates the state that runs the players.
  ///
  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

/* *****************************************
 *
 * Keeps a player for the current clip and the next, and moves on when
 * the current one ends.
 *
 */
class _PreviewScreenState extends State<PreviewScreen> {
  late final List<Clip> _clips;
  late final MovieStyle _style;
  final _players = <int, VideoPlayerController>{};
  int _index = 0;
  bool _playing = false;
  bool _finished = false;

  ///
  /// Takes the movie's clips and settings as they are now and starts
  /// playing.
  ///
  @override
  void initState() {
    super.initState();
    final controller = LibraryScope.read(context);
    final movie = controller.movieById(widget.movieId)!;
    _clips = controller.clipsOf(movie, only: widget.only);
    _style = movie.style;
    unawaited(_playFrom(0));
  }

  ///
  /// Frees every player.
  ///
  @override
  void dispose() {
    for (final p in _players.values) {
      unawaited(p.dispose());
    }
    super.dispose();
  }

  ///
  /// The player for the clip at [i], made and loaded the first time.
  ///
  Future<VideoPlayerController> _prepare(int i) async {
    final existing = _players[i];
    if (existing != null) return existing;
    final controller = LibraryScope.read(context);
    final player = VideoPlayerController.file(
      File(controller.videoPath(_clips[i])),
    );
    _players[i] = player;
    await player.initialize();
    await player.setVolume(_clips[i].sound ? 1 : 0);
    return player;
  }

  ///
  /// Plays from the clip at [i] on, loading the one after it meanwhile.
  ///
  Future<void> _playFrom(int i) async {
    if (_clips.isEmpty) return;
    final player = await _prepare(i);
    if (!mounted) return;
    _drop(except: {i, i + 1});
    setState(() {
      _index = i;
      _playing = true;
      _finished = false;
    });
    await player.seekTo(Duration.zero);
    player.addListener(_onTick);
    await player.play();
    // Played at the movie's speed, as the render will be.
    if (_style.speed != 1) await player.setPlaybackSpeed(_style.speed);
    if (i + 1 < _clips.length) unawaited(_prepare(i + 1));
  }

  ///
  /// Moves to the next clip when the current one reaches its end.
  ///
  void _onTick() {
    final player = _players[_index];
    if (player == null || !_playing) return;
    final v = player.value;
    // The player says the moment a clip ends; going by its position,
    // which is only updated every tenth of a second, could cut the end
    // off or hold the last frame.
    if (!v.isCompleted) return;
    player.removeListener(_onTick);
    if (_index + 1 < _clips.length) {
      unawaited(_playFrom(_index + 1));
    } else {
      setState(() {
        _playing = false;
        _finished = true;
      });
    }
  }

  ///
  /// Frees the players for clips other than [except].
  ///
  void _drop({required Set<int> except}) {
    for (final i in _players.keys.toList()) {
      if (except.contains(i)) continue;
      final p = _players.remove(i)!;
      p.removeListener(_onTick);
      unawaited(p.dispose());
    }
  }

  ///
  /// Pauses, resumes, or starts again from the first clip after the end.
  ///
  Future<void> _toggle() async {
    if (_finished) return _playFrom(0);
    final player = _players[_index];
    if (player == null) return;
    if (_playing) {
      await player.pause();
    } else {
      await player.play();
    }
    setState(() => _playing = !_playing);
  }

  ///
  /// Draws the frame with the current clip and its text, and the controls
  /// below, all on black.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.of(context);
    final player = _players[_index];
    final ready = player != null && player.value.isInitialized;
    return Scaffold(
      backgroundColor: AppColors.screen,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: IconButton(
                  icon: const Icon(Icons.close, color: AppColors.white),
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: _clips.isEmpty
                    ? Text(
                        t.previewEmpty,
                        style: AppText.body.copyWith(color: AppColors.white),
                      )
                    : AspectRatio(
                        aspectRatio: _style.orientation.aspect,
                        child: ClipRect(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (ready)
                                Center(
                                  child: AspectRatio(
                                    aspectRatio: player.value.aspectRatio,
                                    child: VideoPlayer(player),
                                  ),
                                ),
                              CaptionOverlay(
                                clip: _clips[_index],
                                style: _style,
                                localeName: controller.localeName,
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
            if (_clips.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Column(
                  children: [
                    LinearProgressIndicator(
                      value: (_index + 1) / _clips.length,
                      color: AppColors.violet,
                      backgroundColor: AppColors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Text(
                          t.previewPosition(_index + 1, _clips.length),
                          style: AppText.smallStrong.copyWith(
                            color: AppColors.white,
                          ),
                        ),
                        const Spacer(),
                        IconButton.filled(
                          iconSize: 32,
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.violet,
                            foregroundColor: AppColors.white,
                            fixedSize: const Size(64, 64),
                          ),
                          tooltip: _playing ? t.pause : t.play,
                          icon: Icon(
                            _finished
                                ? Icons.replay
                                : _playing
                                ? Icons.pause
                                : Icons.play_arrow,
                          ),
                          onPressed: _toggle,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
