import 'dart:async';

import 'package:flutter/material.dart' hide Clip;
import 'package:flutter/services.dart';
import 'package:rs_video_engine/rs_video_engine.dart';

import '../../domain/clip.dart';
import '../../domain/movie.dart';
import '../../domain/movie_rules.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../render/movie_renderer.dart';
import '../common/clip_tile.dart';
import '../common/formats.dart';
import '../common/tool_panel.dart';
import '../library_scope.dart';
import '../overlay/caption_layout.dart';
import '../theme.dart';
import 'style_sheet.dart';

/* *****************************************
 *
 * Plays the movie before it is rendered: the iPhone side lays the clips
 * out exactly as the render does, with the same cuts, speed and beat, and
 * plays them as one video, so the preview matches the finished movie.
 * Their dates and captions are drawn on top by the same layout the
 * rendered movie uses.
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
 * Loads the movie into the engine's preview player, follows which clip
 * is playing, and loads it again when a setting that changes its timing
 * or shape changes.
 *
 */
class _PreviewScreenState extends State<PreviewScreen> {
  late final List<Clip> _clips;

  /// The settings as the preview opened, for when the movie is gone.
  late final MovieStyle _opened;

  /// The setting whose card is open, and the settings and cover from
  /// before it opened, which Cancel puts back.
  MovieOption? _option;
  MovieStyle? _before;
  String? _beforeCover;

  /// Where each clip starts in the loaded movie; null until it's loaded.
  PreviewTimes? _times;

  /// The settings the loaded movie was laid out with.
  _Layout? _loaded;

  /// Whether a new layout is waiting for the end of the frame.
  bool _reloading = false;

  /// The phone's video side, which plays the movie.
  late final VideoEngine _engine;

  /// What the player says as it plays.
  StreamSubscription<PreviewEvent>? _events;

  int _index = 0;
  bool _playing = false;
  bool _finished = false;

  /// Whether Play has been tapped yet. The preview opens paused on the
  /// first clip's first frame.
  bool _started = false;

  ///
  /// Takes the movie's clips and settings as they are now and loads the
  /// movie, paused at its start until Play is tapped.
  ///
  @override
  void initState() {
    super.initState();
    final controller = LibraryScope.read(context);
    final movie = controller.movieById(widget.movieId)!;
    _clips = controller.clipsOf(movie, only: widget.only);
    _opened = movie.style;
    _engine = controller.engine;
    _events = _engine.previewEvents.listen(_onEvent);
    // The rest of the app stays upright; the preview can turn, and goes
    // full screen when it does.
    unawaited(SystemChrome.setPreferredOrientations(_turns));
    if (_clips.isNotEmpty) unawaited(_load(0));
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
  /// Stops the player.
  ///
  @override
  void dispose() {
    // Back to the upright app, with its status bar.
    unawaited(
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    );
    if (_fullScreen) _showSystemBars(true);
    unawaited(_events?.cancel());
    unawaited(_engine.closePreview());
    super.dispose();
  }

  ///
  /// Lays the movie out as the render does, with the settings as they are
  /// now, and loads it into the player at [at] seconds, playing on if it
  /// was playing.
  ///
  Future<void> _load(double at) async {
    final controller = LibraryScope.read(context);
    final style = _style;
    _loaded = _layoutOf(style);
    final movie = controller.movieById(widget.movieId);
    final renderer = MovieRenderer(
      engine: controller.engine,
      folders: controller.folders,
      localeName: controller.localeName,
    );
    final PreviewTimes times;
    try {
      final job = renderer.previewJob(
        movie: (movie ?? Movie(id: '', name: '', createdAt: DateTime(0)))
            .copyWith(style: style),
        clips: _clips,
        videoPath: controller.videoPath,
      );
      times = await _engine.openPreview(job, at: at);
    } on RenderCancelled {
      // A newer load took its place.
      return;
    } on PlatformException {
      // A clip that can't be read leaves the frame black, as the render
      // would fail on it too.
      return;
    }
    if (!mounted) return;
    setState(() {
      _times = times;
      _index = times.clipAt(at);
    });
    if (_playing) await _engine.playPreview();
  }

  ///
  /// Loads the movie again after a setting that changes its timing or
  /// shape changed, at the same moment of the clips; from the start once
  /// it had ended.
  ///
  Future<void> _reload() async {
    final before = _loaded!;
    final now = _layoutOf(_style);
    if (now == before) return;
    _loaded = now;
    final at = _finished
        ? 0.0
        : await _engine.previewPosition() * before.speed / now.speed;
    if (!mounted) return;
    await _load(at);
  }

  ///
  /// Follows the player: a new clip playing, or the movie's end.
  ///
  void _onEvent(PreviewEvent event) {
    if (!mounted) return;
    setState(() {
      if (event.clip case final clip?) {
        _index = clip.clamp(0, _clips.length - 1);
      } else {
        _playing = false;
        _finished = true;
      }
    });
  }

  ///
  /// Pauses, resumes, or starts again from the first clip after the end.
  ///
  Future<void> _toggle() async {
    if (_times == null) return;
    if (_finished || !_started) return _playFrom(0);
    setState(() => _playing = !_playing);
    await (_playing ? _engine.playPreview() : _engine.pausePreview());
  }

  ///
  /// Plays from the start of the clip at [i].
  ///
  Future<void> _playFrom(int i) async {
    final times = _times;
    if (times == null || i >= times.starts.length) return;
    setState(() {
      _index = i;
      _started = true;
      _playing = true;
      _finished = false;
    });
    await _engine.seekPreview(times.starts[i]);
    await _engine.playPreview();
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
  Widget _frame(MovieStyle style, String localeName, double radius) =>
      AspectRatio(
        aspectRatio: style.orientation.aspect,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Colors.black),
              if (_times != null) _engine.previewView(),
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
    final style = _style;
    // A speed, beat or shape chosen in its card is laid out again, as the
    // render will lay it out, and plays on from the same moment.
    if (_loaded != null && _layoutOf(style) != _loaded && !_reloading) {
      _reloading = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _reloading = false;
        if (mounted) unawaited(_reload());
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
          child: Center(child: _frame(style, controller.localeName, 0)),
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
                          child: _frame(style, controller.localeName, 16),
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
        _ClipTimeline(clips: _clips, index: _index, onTap: _playFrom),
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
 * The settings that change how the movie is laid out for the player: its
 * speed, its beat and the beat's sound, and its shape. The others only
 * change the captions, which are drawn on top.
 *
 */
typedef _Layout = ({
  double speed,
  MovieBeat beat,
  BeatSound sound,
  MovieOrientation orientation,
});

///
/// [style]'s settings that change the layout.
///
_Layout _layoutOf(MovieStyle style) => (
  speed: style.speed,
  beat: style.beat,
  sound: style.beatSound,
  orientation: style.orientation,
);

/* *****************************************
 *
 * The movie's clips as a row of thumbnails, in playing order: the one
 * playing framed in violet, those still to come dimmed. The row scrolls
 * by itself to keep the playing clip in the middle, and can be scrolled
 * by hand; a tapped clip plays from its start.
 *
 */
class _ClipTimeline extends StatefulWidget {
  ///
  /// Creates the row for [clips], with the one at [index] playing.
  ///
  const _ClipTimeline({
    required this.clips,
    required this.index,
    required this.onTap,
  });

  final List<Clip> clips;
  final int index;

  /// Plays from the tapped clip.
  final ValueChanged<int> onTap;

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
          return GestureDetector(
            onTap: () => widget.onTap(i),
            child: Opacity(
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
            ),
          );
        },
      ),
    );
  }
}
