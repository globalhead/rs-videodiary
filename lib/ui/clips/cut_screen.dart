import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:rs_video_engine/rs_video_engine.dart';
import 'package:video_player/video_player.dart';

import '../../domain/clip.dart';
import '../../domain/local_date.dart';
import '../../domain/movie_rules.dart';
import '../../l10n/generated/app_localizations.dart';
import '../common/buttons.dart';
import '../common/formats.dart';
import '../common/title_bar.dart';
import '../library_scope.dart';
import '../theme.dart';
import 'clip_fields.dart';

/* *****************************************
 *
 * One picked or recorded original waiting to be cut, and where it came
 * from.
 *
 */
class CutItem {
  ///
  /// Creates the item.
  ///
  const CutItem(this.media, this.source);

  final PickedMedia media;
  final ClipSource source;
}

/* *****************************************
 *
 * The cutting screen: choose how long the clip is and where it starts,
 * give it a date and a caption, and save it. With several originals
 * picked, it goes through them one after another.
 *
 */
class CutScreen extends StatefulWidget {
  ///
  /// Creates the screen for [items]. Saved clips go into the movie
  /// [movieId].
  ///
  const CutScreen({super.key, required this.items, required this.movieId});

  final List<CutItem> items;
  final String movieId;

  ///
  /// Creates the state that holds the current original and the choices.
  ///
  @override
  State<CutScreen> createState() => _CutScreenState();
}

/* *****************************************
 *
 * Loads each original in turn, keeps the chosen start, length, date and
 * caption, and cuts the clip when asked.
 *
 */
class _CutScreenState extends State<CutScreen> {
  /// One frame at 30 frames a second, the step of the arrow buttons.
  static const _frame = Duration(microseconds: 33333);

  int _index = 0;
  VideoPlayerController? _player;
  MediaInfo? _info;
  List<String> _strip = const [];
  bool _loading = true;
  bool _saving = false;

  /// What's playing: nothing, the whole original, or the chosen part.
  _Playing _playing = _Playing.nothing;

  /// Whether the whole original was paused part-way, so the play arrow
  /// carries on from there instead of starting over.
  bool _wholePaused = false;

  /// Kept from one original to the next, the way 1SE carries it. The
  /// length is the chosen step of [Clip.lengths].
  int _lengthStep = 0;
  Duration _start = Duration.zero;
  late LocalDate _date;
  final _caption = TextEditingController();

  CutItem get _item => widget.items[_index];
  bool get _isPhoto => _item.media.kind == MediaKind.photo;

  Duration get _original => _info?.duration ?? Duration.zero;
  Duration get _length => _isPhoto ? _chosen : cutLength(_original, _chosen);

  Duration get _chosen => Clip.lengths[_lengthStep];

  ///
  /// Starts loading the first original.
  ///
  @override
  void initState() {
    super.initState();
    _date = LibraryScope.read(context).today;
    unawaited(_load());
  }

  ///
  /// Frees the player and the caption field.
  ///
  @override
  void dispose() {
    _player?.dispose();
    _caption.dispose();
    super.dispose();
  }

  ///
  /// Prepares the current original: the player and frame strip for a
  /// video, and the date it was taken, falling back to today.
  ///
  Future<void> _load() async {
    final controller = LibraryScope.read(context);
    setState(() {
      _loading = true;
      _start = Duration.zero;
      _playing = _Playing.nothing;
      _wholePaused = false;
      _strip = const [];
      _info = null;
      _caption.clear();
      _date = switch (_item.media.takenAt) {
        final DateTime t => LocalDate.fromDateTime(t),
        null => controller.today,
      };
    });
    await _player?.dispose();
    _player = null;
    if (!_isPhoto) {
      try {
        final info = await controller.engine.inspect(_item.media.path);
        final player = VideoPlayerController.file(File(_item.media.path));
        await player.initialize();
        player.addListener(_onTick);
        final dir = await controller.folders.freshTemp('strip');
        final strip = await controller.engine.filmstrip(
          _item.media.path,
          count: 10,
          dir: dir.path,
        );
        if (!mounted) {
          await player.dispose();
          return;
        }
        setState(() {
          _info = info;
          _player = player;
          _strip = strip;
        });
      } on Object {
        if (!mounted) return;
        _showSnack(AppLocalizations.of(context).cutFailed);
        await _next();
        return;
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  ///
  /// Stops a preview at the end of the chosen part, and the whole
  /// original at its end; either way the picture goes back to the start of
  /// the chosen part.
  ///
  void _onTick() {
    final player = _player;
    if (player == null || _playing == _Playing.nothing) return;
    final value = player.value;
    final done = switch (_playing) {
      _Playing.part => value.position >= _start + _length || !value.isPlaying,
      _ => value.isCompleted || !value.isPlaying,
    };
    if (done) unawaited(_stop());
  }

  ///
  /// Stops playing and shows the first frame of the chosen part.
  ///
  Future<void> _stop() async {
    _playing = _Playing.nothing;
    _wholePaused = false;
    if (mounted) setState(() {});
    await _player?.pause();
    await _player?.seekTo(_start);
  }

  ///
  /// Plays the chosen part once, or stops it when it's playing.
  ///
  Future<void> _togglePreview() async {
    final player = _player;
    if (player == null) return;
    if (_playing == _Playing.part) return _stop();
    await player.pause();
    await player.seekTo(_start);
    setState(() {
      _playing = _Playing.part;
      _wholePaused = false;
    });
    await player.play();
  }

  ///
  /// Plays the whole original like any video, from the beginning or from
  /// where it was paused.
  ///
  Future<void> _playWhole() async {
    final player = _player;
    if (player == null) return;
    if (!_wholePaused) {
      await player.pause();
      await player.seekTo(Duration.zero);
    }
    setState(() {
      _playing = _Playing.whole;
      _wholePaused = false;
    });
    await player.play();
  }

  ///
  /// Pauses the whole original where it is.
  ///
  Future<void> _pauseWhole() async {
    setState(() {
      _playing = _Playing.nothing;
      _wholePaused = true;
    });
    await _player?.pause();
  }

  ///
  /// Moves the start to [start], kept inside the original, and shows that
  /// frame.
  ///
  void _setStart(Duration start) {
    final clamped = clampStart(start, _original, _length);
    if (clamped == _start) return;
    setState(() {
      _start = clamped;
      _playing = _Playing.nothing;
      _wholePaused = false;
    });
    unawaited(_player?.pause());
    unawaited(_player?.seekTo(clamped));
  }

  ///
  /// Moves the length [delta] steps along [Clip.lengths] (half seconds up
  /// to 5, then whole seconds up to 20), and keeps the start where the
  /// longer clip still fits.
  ///
  void _changeLength(int delta) {
    final next = (_lengthStep + delta).clamp(0, Clip.lengths.length - 1);
    setState(() {
      _lengthStep = next;
      _start = clampStart(_start, _original, _length);
    });
  }

  ///
  /// Cuts and saves the clip into the movie, then moves on.
  ///
  Future<void> _save() async {
    final controller = LibraryScope.read(context);
    final t = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _playing = _Playing.nothing;
    });
    await _player?.pause();
    try {
      await controller.cutClip(
        media: _item.media,
        source: _item.source,
        start: _start,
        length: _chosen,
        date: _date,
        caption: _caption.text,
        movieId: widget.movieId,
      );
    } on Object {
      _showSnack(t.cutFailed);
      if (mounted) setState(() => _saving = false);
      return;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    await _next();
  }

  ///
  /// Goes to the next original, or closes the screen after the last one.
  ///
  Future<void> _next() async {
    if (_index + 1 < widget.items.length) {
      setState(() => _index++);
      await _load();
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  ///
  /// Shows [text] at the bottom of the screen, on whatever screen is
  /// showing by then.
  ///
  void _showSnack(String text) {
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(text)));
  }

  ///
  /// Draws the original, the controls for start and length, the date and
  /// caption fields, and the save button.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final many = widget.items.length > 1;
    final last = _index == widget.items.length - 1;
    return Scaffold(
      body: Column(
        children: [
          ScreenBar(
            title: many
                ? t.clipOfCount(_index + 1, widget.items.length)
                : t.newClip,
            closeIcon: Icons.close,
            actions: [
              if (many && !last)
                TextButton(
                  onPressed: _saving ? null : _next,
                  child: Text(t.skip),
                ),
            ],
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    children: [
                      _picture(t),
                      const SizedBox(height: 16),
                      if (!_isPhoto) ..._videoControls(t),
                      _lengthRow(t),
                      if (!_isPhoto && _original < _chosen)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            t.shorterOriginal(formatPosition(_original)),
                            style: AppText.small,
                          ),
                        ),
                      const SizedBox(height: 20),
                      ClipFields(
                        date: _date,
                        onDate: (d) => setState(() => _date = d),
                        caption: _caption,
                      ),
                    ],
                  ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: _saving
                ? SizedBox(
                    height: 64,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 3),
                        ),
                        const SizedBox(width: 14),
                        Text(t.cutting, style: AppText.body),
                      ],
                    ),
                  )
                : PrimaryButton(
                    label: many && !last ? t.saveAndNext : t.saveClip,
                    icon: Icons.content_cut,
                    onPressed: _loading ? null : _save,
                  ),
          ),
        ],
      ),
    );
  }

  ///
  /// The original: the photo, or the video with a play arrow in the
  /// middle for watching all of it. Tapping a playing video pauses it.
  ///
  Widget _picture(AppLocalizations t) {
    final player = _player;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ColoredBox(
        color: AppColors.screen,
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: _isPhoto
              ? Image.file(File(_item.media.path), fit: BoxFit.contain)
              : player == null
              ? const SizedBox.expand()
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(
                      child: AspectRatio(
                        aspectRatio: player.value.aspectRatio,
                        child: VideoPlayer(player),
                      ),
                    ),
                    if (_playing == _Playing.whole)
                      Semantics(
                        button: true,
                        label: t.pauseClip,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _pauseWhole,
                        ),
                      )
                    else if (_playing == _Playing.nothing)
                      Center(
                        child: _PlayArrow(
                          tooltip: t.playVideo,
                          onTap: _playWhole,
                        ),
                      ),
                    if (_playing == _Playing.whole || _wholePaused)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: VideoProgressIndicator(
                          player,
                          allowScrubbing: false,
                          padding: const EdgeInsets.only(top: 8),
                          colors: const VideoProgressColors(
                            playedColor: AppColors.violet,
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  ///
  /// The frame strip with the draggable window, the start and end times,
  /// and the play and frame-step buttons.
  ///
  List<Widget> _videoControls(AppLocalizations t) => [
    _Filmstrip(
      frames: _strip,
      original: _original,
      start: _start,
      length: _length,
      onStart: _setStart,
    ),
    const SizedBox(height: 8),
    Row(
      children: [
        CircleIconButton(
          icon: Icons.chevron_left,
          tooltip: t.frameBack,
          onPressed: () => _setStart(_start - _frame),
        ),
        Expanded(
          child: Text(
            '${formatPosition(_start)} – ${formatPosition(_start + _length)}',
            textAlign: TextAlign.center,
            style: AppText.smallStrong.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        _PreviewButton(
          label: _playing == _Playing.part ? t.stopPreview : t.preview,
          icon: _playing == _Playing.part ? Icons.stop : Icons.play_arrow,
          onPressed: _togglePreview,
        ),
        const SizedBox(width: 8),
        CircleIconButton(
          icon: Icons.chevron_right,
          tooltip: t.frameForward,
          onPressed: () => _setStart(_start + _frame),
        ),
      ],
    ),
    const SizedBox(height: 4),
    Text(t.dragToChoose, style: AppText.small),
    const SizedBox(height: 16),
  ];

  ///
  /// The length stepper: minus, the seconds, plus.
  ///
  Widget _lengthRow(AppLocalizations t) {
    return Row(
      children: [
        Expanded(child: Text(t.length, style: AppText.title)),
        CircleIconButton(
          icon: Icons.remove,
          tooltip: t.shorter,
          onPressed: _lengthStep > 0 ? () => _changeLength(-1) : null,
        ),
        SizedBox(
          width: 72,
          child: Text(
            t.clipLength(
              formatSeconds(_chosen, LibraryScope.of(context).localeName),
            ),
            textAlign: TextAlign.center,
            style: AppText.bigNumber(26, AppColors.ink),
          ),
        ),
        CircleIconButton(
          icon: Icons.add,
          tooltip: t.longer,
          onPressed: _lengthStep < Clip.lengths.length - 1
              ? () => _changeLength(1)
              : null,
        ),
      ],
    );
  }
}

/* *****************************************
 *
 * What the cutting screen is playing.
 *
 */
enum _Playing {
  nothing,

  /// The whole original, like any video.
  whole,

  /// Only the chosen part, once.
  part,
}

/* *****************************************
 *
 * The big round play arrow over the middle of the video.
 *
 */
class _PlayArrow extends StatelessWidget {
  ///
  /// Creates the arrow.
  ///
  const _PlayArrow({required this.tooltip, required this.onTap});

  final String tooltip;
  final VoidCallback onTap;

  ///
  /// Draws a white arrow on a dark see-through circle.
  ///
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: ClipOval(
        child: Material(
          color: const Color(0x80000000),
          child: InkWell(
            onTap: onTap,
            child: const SizedBox.square(
              dimension: 64,
              child: Icon(Icons.play_arrow, size: 40, color: AppColors.white),
            ),
          ),
        ),
      ),
    );
  }
}

/* *****************************************
 *
 * The small labelled button that plays only the chosen part.
 *
 */
class _PreviewButton extends StatelessWidget {
  ///
  /// Creates the button.
  ///
  const _PreviewButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  ///
  /// Draws an outlined violet pill with the icon and label.
  ///
  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.violet,
        side: const BorderSide(color: AppColors.violet, width: 1.5),
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        textStyle: AppText.smallStrong,
      ),
    );
  }
}

/* *****************************************
 *
 * A strip of frames from the original with a violet window over the part
 * that becomes the clip. Dragging along the strip moves the window.
 *
 */
class _Filmstrip extends StatelessWidget {
  ///
  /// Creates the strip.
  ///
  const _Filmstrip({
    required this.frames,
    required this.original,
    required this.start,
    required this.length,
    required this.onStart,
  });

  final List<String> frames;
  final Duration original;
  final Duration start;
  final Duration length;
  final ValueChanged<Duration> onStart;

  static const double _height = 56;

  ///
  /// Draws the frames and the window, and turns drags into start times
  /// with the finger in the middle of the window.
  ///
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final total = original.inMicroseconds.clamp(1, 1 << 62);
        final left = width * start.inMicroseconds / total;
        final windowWidth = (width * length.inMicroseconds / total).clamp(
          14.0,
          width,
        );

        void drag(double x) {
          final centre = x / width * total;
          onStart(
            Duration(
              microseconds: (centre - length.inMicroseconds / 2).round(),
            ),
          );
        }

        return GestureDetector(
          onHorizontalDragStart: (d) => drag(d.localPosition.dx),
          onHorizontalDragUpdate: (d) => drag(d.localPosition.dx),
          onTapDown: (d) => drag(d.localPosition.dx),
          child: SizedBox(
            height: _height,
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Row(
                    children: [
                      for (final f in frames)
                        Expanded(
                          child: Image.file(
                            File(f),
                            height: _height,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                const ColoredBox(color: AppColors.ink),
                          ),
                        ),
                      if (frames.isEmpty)
                        const Expanded(child: ColoredBox(color: AppColors.ink)),
                    ],
                  ),
                ),
                Positioned(
                  left: left.clamp(0, width - windowWidth),
                  width: windowWidth,
                  top: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.violet.withValues(alpha: 0.18),
                      border: Border.all(color: AppColors.violet, width: 3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
