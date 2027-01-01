import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart' hide Clip;
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../domain/clip.dart';
import '../../domain/movie.dart';
import '../../domain/movie_rules.dart';
import '../../l10n/generated/app_localizations.dart';
import '../common/clip_tile.dart';
import '../common/formats.dart';
import '../common/tool_panel.dart';
import '../library_scope.dart';
import '../overlay/caption_layout.dart';
import '../theme.dart';
import 'beat_playback.dart';
import 'style_sheet.dart';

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
 * Under the controls, a row of tools opens each of the movie's settings
 * in a card, as on the cutting screen; the preview follows the changes
 * as they're made.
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

  /// The settings as the preview opened, for when the movie is gone.
  late final MovieStyle _opened;

  /// The speed the playing clip was set to, so a change can be applied.
  double _appliedSpeed = 1;

  /// Hits the movie's drum beat while playing, and the beat it hits.
  Timer? _beatTimer;

  /// The later hits of the beat playing now, waiting for their time.
  List<Timer> _beatHits = const [];
  MovieBeat _beating = MovieBeat.none;

  /// The setting whose card is open, and the settings and cover from
  /// before it opened, which Cancel puts back.
  MovieOption? _option;
  MovieStyle? _before;
  String? _beforeCover;
  final _players = <int, VideoPlayerController>{};

  /// How long a newly loaded clip plays silently before it's shown, so its
  /// player is running when its turn comes.
  static const _warmUp = Duration(milliseconds: 300);
  int _index = 0;
  bool _playing = false;
  bool _finished = false;

  /// Whether Play has been tapped yet. The preview opens paused on the
  /// first clip's first frame.
  bool _started = false;

  ///
  /// Takes the movie's clips and settings as they are now and shows the
  /// first clip, paused until Play is tapped.
  ///
  @override
  void initState() {
    super.initState();
    final controller = LibraryScope.read(context);
    final movie = controller.movieById(widget.movieId)!;
    _clips = controller.clipsOf(movie, only: widget.only);
    _opened = movie.style;
    // The rest of the app stays upright; the preview can turn, and goes
    // full screen when it does.
    unawaited(SystemChrome.setPreferredOrientations(_turns));
    unawaited(_showFirst());
  }

  ///
  /// Loads the first clip, and the one after it, and shows its first
  /// frame without playing.
  ///
  Future<void> _showFirst() async {
    if (_clips.isEmpty) return;
    await _prepare(0);
    if (!mounted) return;
    setState(() {});
    if (_clips.length > 1) unawaited(_prepare(1));
  }

  /// The ways the preview can be held: upright, or on either side.
  static const _turns = [
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ];

  /// Whether the movie fills the screen, as it does while the phone is
  /// held sideways; the phone's status bar is hidden then.
  bool _fullScreen = false;

  ///
  /// Hides the phone's status bar for full screen, or shows it again.
  ///
  void _showSystemBars(bool show) => unawaited(
    SystemChrome.setEnabledSystemUIMode(
      show ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky,
    ),
  );

  ///
  /// The movie's settings as they are now.
  ///
  MovieStyle get _style =>
      LibraryScope.read(context).movieById(widget.movieId)?.style ?? _opened;

  ///
  /// Frees every player.
  ///
  @override
  void dispose() {
    // Back to the upright app, with its status bar.
    unawaited(
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    );
    if (_fullScreen) _showSystemBars(true);
    _handover?.cancel();
    _beatTimer?.cancel();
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
    // A freshly loaded player on the iPhone skips the first moments it
    // plays, which is where a photo's intro is. Playing it briefly,
    // silently, first means it later starts from its very first frame.
    await player.setVolume(0);
    await player.play();
    await Future<void>.delayed(_warmUp);
    if (_players[i] != player) return player;
    await player.pause();
    await player.seekTo(Duration.zero);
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
      _started = true;
    });
    // The beat counts from the movie's start.
    if (i == 0) _startBeat();
    // A clip loaded ahead is already at its start; seeking again would
    // only hold up the switch.
    if (player.value.position != Duration.zero) {
      await player.seekTo(Duration.zero);
    }
    player.addListener(_onTick);
    // Played at the movie's speed, as the render will be, set before it
    // starts so it doesn't stutter as the speed changes.
    _appliedSpeed = _style.speed;
    await player.setPlaybackSpeed(_appliedSpeed);
    await player.play();
    _scheduleHandover();
    if (i + 1 < _clips.length) unawaited(_prepare(i + 1));
  }

  /// Moves on to the next clip just before the one playing ends.
  Timer? _handover;

  /// How early the next clip is started: about the time it takes to get
  /// going, so it follows on without a gap.
  static const _handoverLead = Duration(milliseconds: 60);

  ///
  /// Sets [_handover] for the clip playing now, from where it is and how
  /// fast it plays. The player only says a clip has ended a moment after
  /// it has, which left a short gap between clips.
  ///
  void _scheduleHandover() {
    _handover?.cancel();
    final player = _players[_index];
    if (player == null || !_playing) return;
    final v = player.value;
    final left =
        (v.duration - v.position) * (1 / _appliedSpeed) - _handoverLead;
    final index = _index;
    _handover = Timer(left.isNegative ? Duration.zero : left, () {
      if (mounted && _playing && _index == index) _next();
    });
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
    _next();
  }

  ///
  /// Moves to the next clip, or ends the preview after the last.
  ///
  void _next() {
    _handover?.cancel();
    _players[_index]?.removeListener(_onTick);
    if (_index + 1 < _clips.length) {
      unawaited(_playFrom(_index + 1));
    } else {
      _stopBeat();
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
    if (_finished || !_started) return _playFrom(0);
    final player = _players[_index];
    if (player == null) return;
    if (_playing) {
      _stopBeat();
      _handover?.cancel();
      await player.pause();
    } else {
      await player.play();
    }
    setState(() => _playing = !_playing);
    if (_playing) {
      _startBeat();
      _scheduleHandover();
    }
  }

  ///
  /// Starts playing the movie's beat from now, one beat after another, or
  /// stops it when the movie has none.
  ///
  void _startBeat() {
    _stopBeat();
    final beat = _style.beat;
    _beating = beat;
    if (beat == MovieBeat.none || !_playing) return;
    final engine = LibraryScope.read(context).engine;
    // The sound is looked up on every beat, so one chosen while the beat
    // plays is heard from the next beat.
    void play() =>
        _beatHits = playBeatOnce(engine, _style.beatSound, beat.seconds);
    play();
    _beatTimer = Timer.periodic(
      Duration(milliseconds: (beat.seconds * 1000).round()),
      (_) => play(),
    );
  }

  ///
  /// Stops hitting the beat.
  ///
  void _stopBeat() {
    _beatTimer?.cancel();
    _beatTimer = null;
    for (final hit in _beatHits) {
      hit.cancel();
    }
    _beatHits = const [];
  }

  ///
  /// Opens [option]'s card, remembering the settings so Cancel can put
  /// them back.
  ///
  void _openOption(MovieOption option) {
    final movie = LibraryScope.read(context).movieById(widget.movieId);
    if (movie == null) return;
    setState(() {
      _option = option;
      _before = movie.style;
      _beforeCover = movie.coverClipId;
    });
  }

  ///
  /// Closes the open card and puts back what it changed.
  ///
  Future<void> _cancelOption() async {
    final controller = LibraryScope.read(context);
    final movie = controller.movieById(widget.movieId);
    final before = _before;
    final cover = _beforeCover;
    setState(() => _option = null);
    if (movie == null || before == null) return;
    if (movie.style != before) {
      await controller.setStyle(widget.movieId, before);
    }
    if (cover != null && movie.coverClipId != cover) {
      await controller.setCover(widget.movieId, cover);
    }
  }

  ///
  /// The movie's frame in its shape, black where a clip doesn't fill it
  /// as in the rendered movie, with the clip playing in it and its date
  /// and caption on top; its corners rounded by [radius].
  ///
  Widget _frame(
    VideoPlayerController? player,
    bool ready,
    MovieStyle style,
    String localeName,
    double radius,
  ) => AspectRatio(
    aspectRatio: style.orientation.aspect,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Colors.black),
          if (ready && player != null)
            Center(
              child: AspectRatio(
                aspectRatio: player.value.aspectRatio,
                child: VideoPlayer(player),
              ),
            ),
          CaptionOverlay(
            clip: _clips[_index],
            style: style,
            localeName: localeName,
          ),
        ],
      ),
    ),
  );

  ///
  /// Draws the frame with the current clip and its text, the controls and
  /// the row of settings below, on dark grey, or a setting's card in place
  /// of the controls; held sideways, only the movie, filling the screen.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.of(context);
    final player = _players[_index];
    final ready = player != null && player.value.isInitialized;
    final style = _style;
    // A speed changed in its card applies to the clip playing now; the
    // next clips start at it.
    if (ready && style.speed != _appliedSpeed) {
      _appliedSpeed = style.speed;
      unawaited(player.setPlaybackSpeed(style.speed));
      _scheduleHandover();
    }
    // A beat chosen in its card starts hitting at once.
    if (style.beat != _beating) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startBeat();
      });
    }
    // Held sideways, the movie fills the screen with nothing else on it;
    // held upright again, the preview's controls come back.
    final full =
        MediaQuery.orientationOf(context) == Orientation.landscape &&
        _clips.isNotEmpty;
    if (full != _fullScreen) {
      _fullScreen = full;
      _showSystemBars(!full);
    }
    if (full) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          // A tap pauses or plays, as the play button does upright.
          behavior: HitTestBehavior.opaque,
          onTap: _toggle,
          child: Center(
            child: _frame(player, ready, style, controller.localeName, 0),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.gridBackground,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: IconButton(
                    icon: const Icon(Icons.close, color: AppColors.white),
                    tooltip: MaterialLocalizations.of(context)
                        .closeButtonTooltip,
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
                      // The movie's frame with rounded corners, black where
                      // a clip doesn't fill it, as in the rendered movie;
                      // kept off the screen's edges so the corners show.
                      : Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: _frame(
                            player,
                            ready,
                            style,
                            controller.localeName,
                            16,
                          ),
                        ),
                ),
              ),
              if (_clips.isNotEmpty)
                ToolSwitcher(
                  child: switch (_option) {
                    final option? => ToolCard(
                      key: ValueKey(option),
                      title: option.title(t),
                      maxHeight: box.maxHeight * 0.55,
                      onCancel: _cancelOption,
                      onDone: () => setState(() => _option = null),
                      child: MovieOptionControls(
                        movieId: widget.movieId,
                        option: option,
                      ),
                    ),
                    null => Column(
                      key: const ValueKey('controls'),
                      children: [_controls(t), _optionRow(t, style)],
                    ),
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  ///
  /// The clips as a row of thumbnails with the playing one marked, which
  /// clip is playing, and play.
  ///
  Widget _controls(AppLocalizations t) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
    child: Column(
      children: [
        _ClipTimeline(clips: _clips, index: _index),
        const SizedBox(height: 16),
        Row(
          children: [
            Text(
              t.previewPosition(_index + 1, _clips.length),
              style: AppText.smallStrong.copyWith(color: AppColors.white),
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
  );

  ///
  /// The row of the movie's settings; each opens its card. One that's
  /// changed from a new movie's is violet.
  ///
  Widget _optionRow(AppLocalizations t, MovieStyle style) {
    final controller = LibraryScope.read(context);
    final movie = controller.movieById(widget.movieId);
    final clips = movie == null ? <Clip>[] : controller.clipsOf(movie);
    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        children: [
          for (final option in MovieOption.values)
            ToolTab(
              label: option.label(t),
              icon: option.icon,
              value: switch (option) {
                MovieOption.speed => formatSpeed(
                  style.speed,
                  controller.localeName,
                ),
                MovieOption.beat =>
                  style.beat == MovieBeat.none ? null : style.beat.short,
                MovieOption.quality => switch (effectiveQuality(style, clips)) {
                  MovieQuality.hd720 => '720p',
                  MovieQuality.hd1080 => '1080p',
                  MovieQuality.uhd4K => '4K',
                },
                _ => null,
              },
              changed: option.changedIn(style),
              onDark: true,
              onTap: () => _openOption(option),
            ),
        ],
      ),
    );
  }
}

/* *****************************************
 *
 * The movie's clips as a row of thumbnails, in playing order: the one
 * playing framed in violet, those still to come dimmed. The row scrolls
 * by itself to keep the playing clip in the middle, and can be scrolled
 * by hand.
 *
 */
class _ClipTimeline extends StatefulWidget {
  ///
  /// Creates the row for [clips], with the one at [index] playing.
  ///
  const _ClipTimeline({required this.clips, required this.index});

  final List<Clip> clips;
  final int index;

  ///
  /// Creates the state that scrolls the row.
  ///
  @override
  State<_ClipTimeline> createState() => _ClipTimelineState();
}

/* *****************************************
 *
 * Keeps the playing clip in view.
 *
 */
class _ClipTimelineState extends State<_ClipTimeline> {
  static const double _size = 52;
  static const double _gap = 4;

  final _scroll = ScrollController();

  ///
  /// Frees the scroll position.
  ///
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  ///
  /// Brings the newly playing clip to the middle.
  ///
  @override
  void didUpdateWidget(_ClipTimeline old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _centre();
  }

  ///
  /// Scrolls so the playing clip sits in the middle, as far as the row
  /// lets it.
  ///
  void _centre() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final p = _scroll.position;
      final target =
          widget.index * (_size + _gap) - (p.viewportDimension - _size) / 2;
      unawaited(
        _scroll.animateTo(
          target.clamp(p.minScrollExtent, p.maxScrollExtent).toDouble(),
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  ///
  /// Draws the thumbnails.
  ///
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _size,
      child: ListView.separated(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        itemCount: widget.clips.length,
        separatorBuilder: (_, _) => const SizedBox(width: _gap),
        itemBuilder: (context, i) {
          final playing = i == widget.index;
          return Opacity(
            key: ValueKey('timeline-$i'),
            opacity: i > widget.index ? 0.45 : 1,
            child: Container(
              width: _size,
              height: _size,
              foregroundDecoration: playing
                  ? BoxDecoration(
                      border: Border.all(color: AppColors.violet, width: 3),
                      borderRadius: BorderRadius.circular(8),
                    )
                  : null,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ClipThumbnail(clip: widget.clips[i]),
              ),
            ),
          );
        },
      ),
    );
  }
}
