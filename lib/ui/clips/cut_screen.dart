import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:rs_video_engine/rs_video_engine.dart';
import 'package:video_player/video_player.dart';

import '../../domain/app_settings.dart';
import '../../domain/caption_font.dart';
import '../../domain/clip.dart';
import '../../domain/clip_look.dart';
import '../../domain/local_date.dart';
import '../../domain/movie.dart';
import '../../domain/movie_rules.dart';
import '../../domain/photo_effect.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/library_controller.dart';
import '../common/buttons.dart';
import '../common/choice_segments.dart';
import '../common/formats.dart';
import '../common/title_bar.dart';
import '../library_scope.dart';
import '../overlay/caption_layout.dart';
import '../theme.dart';
import 'clip_fields.dart';
import 'filmstrip.dart';
import 'framing.dart';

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
 * turn, mirror, lighten or darken it and set its loudness, give it a date
 * and a caption with its own font, size and place, and save it. The
 * frame at the top shows the clip as the movie will. With several
 * originals picked, it goes through them one after another.
 *
 * The same screen edits a clip that's already in a movie: it's cut again
 * from its original or its base.
 *
 */
class CutScreen extends StatefulWidget {
  ///
  /// Creates the screen for [items]. Saved clips go into the movie
  /// [movieId].
  ///
  const CutScreen({super.key, required this.items, required this.movieId})
    : editing = null,
      source = null;

  ///
  /// Creates the screen for editing [clip] of the movie [movieId], cut
  /// again from [source].
  ///
  CutScreen.edit({
    super.key,
    required Clip clip,
    required EditSource this.source,
    required this.movieId,
  }) : editing = clip,
       items = [CutItem(source.media, clip.source)];

  final List<CutItem> items;
  final String movieId;

  /// The clip being edited, or null when cutting new clips.
  final Clip? editing;

  /// What [editing] is cut again from.
  final EditSource? source;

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

  /// Checks, every frame, how far a preview of the chosen part has
  /// played, so it stops exactly at the part's end.
  Timer? _previewWatch;

  /// Where the whole original is while it plays or is paused, asked for
  /// about every frame, so the frame strip slides along with it.
  final _playhead = ValueNotifier<Duration>(Duration.zero);
  Timer? _playheadWatch;

  /// Whether a check of the player's position is still waiting for an
  /// answer, so checks don't pile up.
  bool _checking = false;

  /// Kept from one original to the next, the way 1SE carries it. The
  /// length is any tenth of a second from [Clip.shortest] to
  /// [Clip.longest]: picked in steps of [Clip.lengths] or set with the
  /// frame strip's handles.
  Duration _chosen = Clip.shortest;
  Duration _start = Duration.zero;
  late LocalDate _date;
  final _caption = TextEditingController();

  /// The picture and sound changes; each original starts plain.
  ClipLook _look = const ClipLook();

  /// The upright picture's width over its height, once known.
  double? _aspect;

  /// The text's own font, size and place; kept from one original to the
  /// next.
  ClipText _text = const ClipText();

  /// The tool whose controls are open, if any.
  _Tool? _tool;

  /// Everything as it was when the open tool was opened, for Cancel.
  ({
    Duration chosen,
    Duration start,
    LocalDate date,
    String caption,
    ClipLook look,
    ClipText text,
  })?
  _before;

  CutItem get _item => widget.items[_index];

  /// Whether a Live Photo is used as its still picture, not its video.
  bool _asPhoto = false;

  /// What's being cut: the original as picked, or a Live Photo's still
  /// picture when [_asPhoto].
  PickedMedia get _media {
    final media = _item.media;
    final still = media.stillPath;
    if (!_asPhoto || still == null) return media;
    return PickedMedia(
      path: still,
      kind: MediaKind.photo,
      takenAt: media.takenAt,
      originalId: media.originalId,
    );
  }

  /// Where the clip comes from: a photo when a Live Photo is used as one.
  ClipSource get _source => _asPhoto ? ClipSource.photo : _item.source;

  bool get _isPhoto => _media.kind == MediaKind.photo;

  Duration get _original => _info?.duration ?? Duration.zero;
  Duration get _length => _isPhoto ? _chosen : cutLength(_original, _chosen);

  ///
  /// Starts loading the first original.
  ///
  @override
  void initState() {
    super.initState();
    final controller = LibraryScope.read(context);
    _date = controller.today;
    // A new clip's date and caption start as the last cut clip's were.
    _text = controller.settings.lastText;
    unawaited(_load());
  }

  ///
  /// Frees the player and the caption field.
  ///
  @override
  void dispose() {
    _previewWatch?.cancel();
    _playheadWatch?.cancel();
    _playhead.dispose();
    _player?.dispose();
    _caption.dispose();
    super.dispose();
  }

  ///
  /// Switches a Live Photo between its video and its still picture, keeping
  /// what's been filled in.
  ///
  void _useAsPhoto(bool asPhoto) {
    if (asPhoto == _asPhoto || _saving) return;
    unawaited(_stop());
    setState(() => _asPhoto = asPhoto);
    unawaited(_load(keepFields: true));
  }

  ///
  /// Prepares the current original: the player and frame strip for a
  /// video, and the date it was taken, falling back to today. With
  /// [keepFields], when a Live Photo switches between video and photo, the
  /// date, caption, text and look stay as they were, except that only a
  /// photo keeps an effect.
  ///
  Future<void> _load({bool keepFields = false}) async {
    final controller = LibraryScope.read(context);
    _playheadWatch?.cancel();
    setState(() {
      _loading = true;
      _start = Duration.zero;
      _playing = _Playing.nothing;
      _wholePaused = false;
      _strip = const [];
      _info = null;
      _aspect = null;
      if (keepFields) {
        if (!_asPhoto) _look = _look.copyWith(effect: PhotoEffect.none);
        return;
      }
      _asPhoto = false;
      _caption.clear();
      _look = const ClipLook();
      _date = switch (_media.takenAt) {
        final DateTime t => LocalDate.fromDateTime(t),
        null => controller.today,
      };
    });
    await _player?.dispose();
    _player = null;
    if (!_isPhoto) {
      try {
        final info = await controller.engine.inspect(_media.path);
        final player = VideoPlayerController.file(File(_media.path));
        await player.initialize();
        player.addListener(_onTick);
        final dir = await controller.folders.freshTemp('strip');
        final strip = await controller.engine.filmstrip(
          _media.path,
          count: Filmstrip.framesFor(info.duration),
          dir: dir.path,
        );
        if (!mounted) {
          await player.dispose();
          return;
        }
        setState(() {
          _info = info;
          _aspect = info.height == 0 ? null : info.width / info.height;
          _player = player;
          _strip = strip;
        });
        _startEditing();
        await player.setVolume(_look.volume);
        await player.seekTo(_start);
      } on Object {
        if (!mounted) return;
        _showSnack(AppLocalizations.of(context).cutFailed);
        await _next();
        return;
      }
    }
    if (_isPhoto) {
      _startEditing();
      _readPhotoAspect(_media.path);
    }
    if (mounted) setState(() => _loading = false);
  }

  ///
  /// Finds the shape of the photo at [path], upright, from the same
  /// decoded picture the screen shows. Left unknown if it can't be read.
  ///
  void _readPhotoAspect(String path) {
    final stream = FileImage(File(path)).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener((image, _) {
      final aspect = image.image.width / image.image.height;
      image.dispose();
      stream.removeListener(listener);
      if (mounted && _media.path == path) {
        setState(() => _aspect = aspect);
      }
    }, onError: (_, _) => stream.removeListener(listener));
    stream.addListener(listener);
  }

  ///
  /// When editing, starts from the clip as it is: its part of the
  /// original, look, date, caption and text.
  ///
  void _startEditing() {
    final clip = widget.editing;
    final source = widget.source;
    if (clip == null || source == null) return;
    _chosen = clampLength(_tenths(clip.duration));
    _date = clip.date;
    _caption.text = clip.caption;
    _look = clip.look;
    _text = clip.text;
    _start = _isPhoto
        ? Duration.zero
        : clampStart(source.start, _original, _length);
  }

  ///
  /// Changes the look, and the preview's loudness with it.
  ///
  void _setLook(ClipLook look) {
    setState(() => _look = look);
    unawaited(_player?.setVolume(look.volume));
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
    // A preview's end is watched by [_watchPreview]; the position here is
    // only updated every tenth of a second, too late to stop on time.
    final done = switch (_playing) {
      _Playing.part => !value.isPlaying && !value.isBuffering,
      _ => value.isCompleted || !value.isPlaying,
    };
    if (done) unawaited(_stop());
  }

  ///
  /// Asks the player where it is about once a frame while a preview plays,
  /// and pauses it on the chosen part's last frame, so the preview is
  /// exactly as long as the clip will be.
  ///
  void _watchPreview(VideoPlayerController player) {
    _previewWatch?.cancel();
    // Pausing takes a moment, so stop a little before the end.
    const early = Duration(milliseconds: 12);
    final end = _start + _length - early;
    _previewWatch = Timer.periodic(const Duration(milliseconds: 8), (_) async {
      if (_checking || _playing != _Playing.part) return;
      _checking = true;
      final at = await player.position;
      _checking = false;
      if (_playing == _Playing.part && at != null && at >= end) {
        await _stop();
      }
    });
  }

  ///
  /// Stops playing and shows the first frame of the chosen part.
  ///
  Future<void> _stop() async {
    _previewWatch?.cancel();
    _previewWatch = null;
    _playheadWatch?.cancel();
    _playheadWatch = null;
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
    _playheadWatch?.cancel();
    await player.pause();
    await player.seekTo(_start);
    setState(() {
      _playing = _Playing.part;
      _wholePaused = false;
    });
    await player.play();
    _watchPreview(player);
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
    _playhead.value = player.value.position;
    setState(() {
      _playing = _Playing.whole;
      _wholePaused = false;
    });
    await player.play();
    _watchPlayhead(player);
  }

  ///
  /// Follows the whole original's position about once a frame while it
  /// plays. The player's own updates come only every tenth of a second,
  /// which would make the strip jump.
  ///
  void _watchPlayhead(VideoPlayerController player) {
    _playheadWatch?.cancel();
    var asking = false;
    _playheadWatch = Timer.periodic(const Duration(milliseconds: 16), (
      _,
    ) async {
      if (asking || _playing != _Playing.whole) return;
      asking = true;
      final at = await player.position;
      asking = false;
      if (at != null && _playing == _Playing.whole) _playhead.value = at;
    });
  }

  ///
  /// Pauses the whole original where it is.
  ///
  Future<void> _pauseWhole() async {
    _playheadWatch?.cancel();
    _playheadWatch = null;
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
    _playheadWatch?.cancel();
    setState(() {
      _start = clamped;
      _playing = _Playing.nothing;
      _wholePaused = false;
    });
    unawaited(_player?.pause());
    unawaited(_player?.seekTo(clamped));
  }

  ///
  /// [length] to the nearest tenth of a second.
  ///
  static Duration _tenths(Duration length) =>
      Duration(milliseconds: (length.inMilliseconds / 100).round() * 100);

  ///
  /// Moves the length to the next of [Clip.lengths] (half seconds up to 5,
  /// then whole seconds up to 20) when [delta] is 1, or the one before
  /// when it's -1, from a length the handles may have set in between.
  /// Keeps the start where the new length still fits.
  ///
  void _changeLength(int delta) {
    final next = delta > 0
        ? Clip.lengths.firstWhere((l) => l > _chosen, orElse: () => _chosen)
        : Clip.lengths.lastWhere((l) => l < _chosen, orElse: () => _chosen);
    setState(() {
      _chosen = next;
      _start = clampStart(_start, _original, _length);
    });
  }

  ///
  /// Sets the part of the video from a handle of the frame strip: the
  /// clip starts at [start] and is [length] long, and the picture shows
  /// its first frame.
  ///
  void _setTrim(Duration start, Duration length) {
    _playheadWatch?.cancel();
    final chosen = clampLength(_tenths(length));
    final clamped = clampStart(start, _original, cutLength(_original, chosen));
    if (chosen == _chosen && clamped == _start) return;
    setState(() {
      _chosen = chosen;
      _start = clamped;
      _playing = _Playing.nothing;
      _wholePaused = false;
    });
    unawaited(_player?.pause());
    unawaited(_player?.seekTo(clamped));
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
    final editing = widget.editing;
    try {
      if (editing != null) {
        await controller.recutClip(
          clipId: editing.id,
          source: widget.source!,
          start: _start,
          length: _chosen,
          look: _look,
          text: _text,
          date: _date,
          caption: _caption.text,
        );
      } else {
        await controller.cutClip(
          media: _media,
          source: _source,
          live: _item.media.stillPath != null,
          start: _start,
          length: _chosen,
          date: _date,
          caption: _caption.text,
          movieId: widget.movieId,
          look: _look,
          text: _text,
        );
      }
    } on Object {
      _showSnack(t.cutFailed);
      if (mounted) setState(() => _saving = false);
      return;
    }
    if (!mounted) return;
    // A tap of the success haptic for every saved cut or edit.
    unawaited(HapticFeedback.successNotification());
    if (editing == null) {
      if (controller.settings.soundEffects) {
        unawaited(controller.engine.playSound(AppSettings.cutSound));
      }
      if (controller.settings.lastText != _text) {
        unawaited(
          controller.setSettings(controller.settings.copyWith(lastText: _text)),
        );
      }
    }
    setState(() => _saving = false);
    await _next();
  }

  ///
  /// Goes to the next original, or closes the screen after the last one.
  ///
  Future<void> _next() async {
    if (_index + 1 < widget.items.length) {
      setState(() {
        _index++;
        _tool = null;
      });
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
    final editing = widget.editing != null;
    final hasSound = !_isPhoto && (_info?.hasAudio ?? false);
    return Scaffold(
      body: Column(
        children: [
          ScreenBar(
            title: editing
                ? t.editClip
                : many
                ? t.clipOfCount(_index + 1, widget.items.length)
                : t.newClip,
            closeIcon: Icons.close,
          ),
          // A Live Photo can be cut as its short video or as its still
          // picture, which can then have an effect.
          // Only a Live Photo, when it's first cut, can be used as either;
          // for anything else the switch is greyed out at what it is.
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: ChoiceSegments<bool>(
              value: _isPhoto,
              options: {false: t.liveAsVideo, true: t.liveAsPhoto},
              enabled: !editing && _item.media.stillPath != null
                  ? const {false, true}
                  : {_isPhoto},
              onChanged: _useAsPhoto,
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                // While typing, the keyboard takes room: the frame strip
                // steps aside so the picture stays in view.
                final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
                return Column(
                  children: [
                    Expanded(
                      child: _loading
                          ? const Center(child: CircularProgressIndicator())
                          : Padding(
                              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                              child: _picture(t),
                            ),
                    ),
                    if (!_loading && !_isPhoto && !typing)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _videoControls(t),
                        ),
                      ),
                    // A tool's card slides up over the tools and buttons,
                    // and back down when it's closed.
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => ClipRect(
                        child: SlideTransition(
                          position: Tween(
                            begin: const Offset(0, 1),
                            end: Offset.zero,
                          ).animate(animation),
                          child: FadeTransition(
                            opacity: animation,
                            child: child,
                          ),
                        ),
                      ),
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.bottomCenter,
                        children: [...previous, ?current],
                      ),
                      child: switch (_tool) {
                        final tool? => KeyedSubtree(
                          key: ValueKey(tool),
                          child: _panel(t, tool, hasSound, box.maxHeight * 0.6),
                        ),
                        null => Column(
                          key: const ValueKey('tools'),
                          children: [
                            _toolRow(t, hasSound),
                            _saveButtons(
                              t,
                              many: many,
                              last: last,
                              editing: editing,
                            ),
                          ],
                        ),
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  ///
  /// Skip and the save button, or what's being cut while it's saving.
  ///
  Widget _saveButtons(
    AppLocalizations t, {
    required bool many,
    required bool last,
    required bool editing,
  }) {
    return SafeArea(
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
          : Row(
              children: [
                // With several originals, any of them can be left out: on
                // to the next, or done after the last. Skip only applies
                // with several originals; otherwise it's greyed out.
                Expanded(
                  flex: 2,
                  child: PrimaryButton(
                    label: t.skip,
                    icon: Icons.skip_next,
                    light: true,
                    outlined: true,
                    small: true,
                    onPressed: many && !editing ? _next : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: PrimaryButton(
                    label: editing
                        ? t.saveChanges
                        : many && !last
                        ? t.saveAndNext
                        : t.saveClip,
                    icon: editing ? Icons.check : Icons.content_cut,
                    small: true,
                    onPressed: _loading ? null : _save,
                  ),
                ),
              ],
            ),
    );
  }

  ///
  /// The row of tools under the picture. Each opens its own controls; a
  /// tool that has changed something is drawn in violet. Volume without
  /// sound and effects for a video are greyed out.
  ///
  Widget _toolRow(AppLocalizations t, bool hasSound) {
    final locale = LibraryScope.of(context).localeName;
    _ToolTab tab(
      _Tool tool,
      String label, {
      IconData? icon,
      String? value,
      bool changed = false,
      bool enabled = true,
    }) => _ToolTab(
      label: label,
      icon: icon,
      value: value,
      changed: changed,
      onTap: enabled && !_loading && !_saving ? () => _openTool(tool) : null,
    );
    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        children: [
          tab(
            _Tool.length,
            t.length,
            value: t.clipLength(formatSeconds(_chosen, locale)),
          ),
          tab(
            _Tool.text,
            t.toolText,
            icon: Icons.short_text,
            changed: _caption.text.trim().isNotEmpty,
          ),
          tab(
            _Tool.style,
            t.textStyle,
            icon: Icons.text_fields,
            changed: !_text.followsMovie,
          ),
          tab(
            _Tool.picture,
            t.picture,
            icon: Icons.crop_rotate,
            changed: _look.quarterTurns != 0 || _look.flipped || _look.fill,
          ),
          for (final tool in _toneTools)
            tab(
              tool,
              _toneLabel(t, tool),
              icon: _toneIcon(tool),
              changed: _toneOf(_look, tool) != 0,
            ),
          tab(
            _Tool.volume,
            t.volume,
            icon: hasSound && _look.volume > 0
                ? Icons.volume_up
                : Icons.volume_off,
            changed: hasSound && _look.volume != 1,
            enabled: hasSound,
          ),
          tab(
            _Tool.effect,
            t.photoEffect,
            icon: Icons.auto_awesome_outlined,
            changed: _look.effect != PhotoEffect.none,
            enabled: _isPhoto,
          ),
        ],
      ),
    );
  }

  ///
  /// Opens [tool]'s controls, remembering everything as it is so Cancel
  /// can put it back.
  ///
  void _openTool(_Tool tool) {
    setState(() {
      _tool = tool;
      _before = (
        chosen: _chosen,
        start: _start,
        date: _date,
        caption: _caption.text,
        look: _look,
        text: _text,
      );
    });
  }

  ///
  /// Closes the open tool, keeping its changes.
  ///
  void _closeTool() {
    FocusScope.of(context).unfocus();
    setState(() => _tool = null);
  }

  ///
  /// Closes the open tool and puts back what it changed.
  ///
  void _cancelTool() {
    final before = _before;
    _closeTool();
    if (before == null) return;
    setState(() {
      _chosen = before.chosen;
      _date = before.date;
      _caption.text = before.caption;
      _text = before.text;
    });
    _setLook(before.look);
    _setStart(before.start);
  }

  ///
  /// The open tool's controls in a card at the bottom, at most
  /// [maxHeight] tall, with Cancel on the left and Done on the right.
  ///
  Widget _panel(
    AppLocalizations t,
    _Tool tool,
    bool hasSound,
    double maxHeight,
  ) {
    final (title, controls) = switch (tool) {
      _Tool.length => (t.length, _lengthControls(t)),
      _Tool.text => (
        t.toolText,
        ClipFields(
          date: _date,
          onDate: (d) => setState(() => _date = d),
          caption: _caption,
          onCaptionChanged: (_) => setState(() {}),
        ),
      ),
      _Tool.style => (
        t.textStyle,
        _TextControls(
          text: _text,
          movieStyle: _movieStyle,
          onChanged: (text) => setState(() => _text = text),
        ),
      ),
      _ => (
        switch (tool) {
          _Tool.picture => t.picture,
          _Tool.volume => t.volume,
          _Tool.effect => t.photoEffect,
          _ => _toneLabel(t, tool),
        },
        _LookControls(
          part: tool,
          look: _look,
          hasSound: hasSound,
          isPhoto: _isPhoto,
          onChanged: _setLook,
        ),
      ),
    };
    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 16)],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  CircleIconButton(
                    icon: Icons.close,
                    tooltip: t.cancel,
                    onPressed: _cancelTool,
                  ),
                  Expanded(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppText.title,
                    ),
                  ),
                  IconButton.filled(
                    onPressed: _closeTool,
                    tooltip: t.done,
                    icon: const Icon(Icons.check, size: 22),
                    style: IconButton.styleFrom(
                      fixedSize: const Size(44, 44),
                      backgroundColor: AppColors.violet,
                      foregroundColor: AppColors.white,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: controls,
              ),
            ),
          ],
        ),
      ),
    );
  }

  ///
  /// The length stepper with the notes about where the cut comes from.
  ///
  Widget _lengthControls(AppLocalizations t) {
    final source = widget.source;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (source != null && !_isPhoto && !source.fromOriginal)
          _Note(t.editFromBase),
        if (source != null && !source.startKnown) _Note(t.editStartUnknown),
        _lengthRow(t),
        if (!_isPhoto && _original < _chosen)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              t.shorterOriginal(formatPosition(_original)),
              style: AppText.small,
            ),
          ),
      ],
    );
  }

  ///
  /// The movie's settings, for showing the text as the movie will.
  ///
  MovieStyle get _movieStyle =>
      LibraryScope.read(context).movieById(widget.movieId)?.style ??
      const MovieStyle();

  ///
  /// The clip as it will look, for its text in the frame.
  ///
  Clip _draft() => Clip(
    id: 'draft',
    fileName: '',
    thumbnailName: '',
    date: _date,
    duration: _length,
    width: 0,
    height: 0,
    hasAudio: false,
    source: _source,
    addedAt: DateTime(2000),
    caption: _caption.text.trim(),
    text: _text,
  );

  ///
  /// The clip as the movie will show it: the photo or video in the
  /// movie's landscape or portrait frame, turned, mirrored, lightened and filled as chosen, with its
  /// date and caption. A filled picture moves with a finger and enlarges
  /// with two. A video gets a play arrow in the middle for watching all of
  /// it; tapping a playing video pauses it.
  ///
  Widget _picture(AppLocalizations t) {
    final player = _player;
    final aspect = aspectOr(_aspect ?? player?.value.aspectRatio);
    final picture = FramedPicture(
      look: _look,
      aspect: aspect,
      length: _length,
      child: _isPhoto
          ? Image.file(
              File(_media.path),
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox.expand(),
            )
          : player == null
          ? const SizedBox.expand()
          : VideoPlayer(player),
    );
    // As large as the room above the tools allows.
    return Center(
      child: AspectRatio(
        aspectRatio: _movieStyle.orientation.aspect,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ColoredBox(
            color: AppColors.screen,
            child: FramingGestures(
              look: _look,
              aspect: aspect,
              onChanged: _setLook,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  picture,
                  IgnorePointer(
                    child: CaptionOverlay(
                      clip: _draft(),
                      style: _movieStyle,
                      localeName: LibraryScope.of(context).localeName,
                    ),
                  ),
                  if (player != null && _playing == _Playing.whole)
                    Semantics(
                      button: true,
                      label: t.pauseClip,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _pauseWhole,
                      ),
                    )
                  else if (player != null && _playing == _Playing.nothing)
                    Center(
                      child: _PlayArrow(
                        tooltip: t.playVideo,
                        onTap: _playWhole,
                      ),
                    ),
                  if (player != null &&
                      (_playing == _Playing.whole || _wholePaused))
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
        ),
      ),
    );
  }

  ///
  /// The frame strip with the draggable window, the start and end times,
  /// and the play and frame-step buttons.
  ///
  List<Widget> _videoControls(AppLocalizations t) => [
    // The frame-step arrows sit above the strip at either end, with the
    // chosen part's times between them.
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
        CircleIconButton(
          icon: Icons.chevron_right,
          tooltip: t.frameForward,
          onPressed: () => _setStart(_start + _frame),
        ),
      ],
    ),
    const SizedBox(height: 6),
    // While the whole original plays or is paused, the strip follows it.
    ValueListenableBuilder<Duration>(
      valueListenable: _playhead,
      builder: (context, at, _) => Filmstrip(
        frames: _strip,
        original: _original,
        start: _start,
        length: _length,
        onStart: _setStart,
        onTrim: _setTrim,
        playhead: _playing == _Playing.whole || _wholePaused ? at : null,
      ),
    ),
    const SizedBox(height: 8),
    Center(
      child: _PreviewButton(
        label: _playing == _Playing.part ? t.stopPreview : t.preview,
        icon: _playing == _Playing.part ? Icons.stop : Icons.play_arrow,
        onPressed: _togglePreview,
      ),
    ),
    const SizedBox(height: 4),
  ];

  ///
  /// The length stepper: minus, the seconds, plus.
  ///
  Widget _lengthRow(AppLocalizations t) {
    return Row(
      children: [
        const Spacer(),
        CircleIconButton(
          icon: Icons.remove,
          tooltip: t.shorter,
          onPressed: _chosen > Clip.shortest ? () => _changeLength(-1) : null,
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
          onPressed: _chosen < Clip.longest ? () => _changeLength(1) : null,
        ),
        const Spacer(),
      ],
    );
  }
}

/* *****************************************
 *
 * The tools under the picture, each with its own controls.
 *
 */
enum _Tool {
  length,
  text,
  style,
  picture,
  brightness,
  contrast,
  saturation,
  brilliance,
  vibrance,
  vignette,
  volume,
  effect,
}

/// The tools that each change one light or colour setting with a slider,
/// in the order they're shown.
const _toneTools = [
  _Tool.brightness,
  _Tool.contrast,
  _Tool.saturation,
  _Tool.brilliance,
  _Tool.vibrance,
  _Tool.vignette,
];

///
/// The name of a light or colour [tool].
///
String _toneLabel(AppLocalizations t, _Tool tool) => switch (tool) {
  _Tool.contrast => t.contrast,
  _Tool.saturation => t.saturation,
  _Tool.brilliance => t.brilliance,
  _Tool.vibrance => t.vibrance,
  _Tool.vignette => t.vignette,
  _ => t.brightness,
};

///
/// The icon of a light or colour [tool].
///
IconData _toneIcon(_Tool tool) => switch (tool) {
  _Tool.contrast => Icons.contrast,
  _Tool.saturation => Icons.water_drop_outlined,
  _Tool.brilliance => Icons.flare,
  _Tool.vibrance => Icons.color_lens_outlined,
  _Tool.vignette => Icons.vignette_outlined,
  _ => Icons.brightness_6_outlined,
};

///
/// [look]'s setting for a light or colour [tool].
///
double _toneOf(ClipLook look, _Tool tool) => switch (tool) {
  _Tool.contrast => look.contrast,
  _Tool.saturation => look.saturation,
  _Tool.brilliance => look.brilliance,
  _Tool.vibrance => look.vibrance,
  _Tool.vignette => look.vignette,
  _ => look.brightness,
};

///
/// [look] with the setting for a light or colour [tool] at [value].
///
ClipLook _withTone(ClipLook look, _Tool tool, double value) => switch (tool) {
  _Tool.contrast => look.copyWith(contrast: value),
  _Tool.saturation => look.copyWith(saturation: value),
  _Tool.brilliance => look.copyWith(brilliance: value),
  _Tool.vibrance => look.copyWith(vibrance: value),
  _Tool.vignette => look.copyWith(vignette: value),
  _ => look.copyWith(brightness: value),
};

/* *****************************************
 *
 * One tool under the picture: a rounded square with an icon, or with
 * [value] such as the length, and its name under it. Violet when it has
 * changed something; greyed out when [onTap] is null.
 *
 */
class _ToolTab extends StatelessWidget {
  ///
  /// Creates the tool button.
  ///
  const _ToolTab({
    required this.label,
    required this.onTap,
    this.icon,
    this.value,
    this.changed = false,
  });

  final String label;
  final IconData? icon;
  final String? value;
  final bool changed;
  final VoidCallback? onTap;

  ///
  /// Draws the square and the name.
  ///
  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final colour = !enabled
        ? AppColors.muted.withValues(alpha: 0.45)
        : changed
        ? AppColors.white
        : AppColors.violet;
    return Semantics(
      button: true,
      enabled: enabled,
      label: value == null ? label : '$label, $value',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 78,
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: changed && enabled
                      ? AppColors.violet
                      : AppColors.lavender,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: value != null
                    ? Text(
                        value!,
                        style: AppText.smallStrong.copyWith(
                          color: colour,
                          fontSize: 17,
                        ),
                      )
                    : Icon(icon, color: colour, size: 24),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.small.copyWith(
                  color: enabled ? AppColors.ink : AppColors.muted,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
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
 * A short note in a soft box, such as why the cut can't be moved far.
 *
 */
class _Note extends StatelessWidget {
  ///
  /// Creates the note with [text].
  ///
  const _Note(this.text);

  final String text;

  ///
  /// Draws the text on lavender.
  ///
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.lavender,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(text, style: AppText.small),
        ),
      ),
    );
  }
}

/* *****************************************
 *
 * Turning, mirroring, filling the frame, light and colour of the picture,
 * the loudness of the sound when there is any, and a photo's effect.
 *
 */
class _LookControls extends StatelessWidget {
  ///
  /// Creates the controls for [look].
  ///
  const _LookControls({
    required this.part,
    required this.look,
    required this.hasSound,
    required this.isPhoto,
    required this.onChanged,
  });

  /// Which tool's controls to show: picture, a light or colour setting,
  /// volume or effect.
  final _Tool part;
  final ClipLook look;
  final bool hasSound;

  /// Whether the clip is a photo, which can be given an effect.
  final bool isPhoto;
  final ValueChanged<ClipLook> onChanged;

  ///
  /// Draws [part]'s controls: the rotate and flip buttons with the choice
  /// between the whole picture and filling the frame (and its enlarge
  /// slider), or a light, colour or volume slider, or the effects.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (part) {
        _Tool.volume => [_volume(t)],
        _Tool.effect => _effects(t),
        _Tool.picture => _frame(t),
        _ => [_tone(t)],
      },
    );
  }

  ///
  /// Rotate and flip, whole picture or fill frame, and enlarge.
  ///
  List<Widget> _frame(AppLocalizations t) => [
    Row(
      children: [
        Expanded(
          child: _ToolButton(
            icon: Icons.rotate_right,
            label: t.rotate,
            onPressed: () =>
                onChanged(look.copyWith(quarterTurns: look.quarterTurns + 1)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _ToolButton(
            icon: Icons.flip,
            label: t.flip,
            active: look.flipped,
            onPressed: () => onChanged(look.copyWith(flipped: !look.flipped)),
          ),
        ),
      ],
    ),
    const SizedBox(height: 12),
    ChoiceSegments<bool>(
      value: look.fill,
      options: {false: t.frameWhole, true: t.frameFill},
      onChanged: (fill) => onChanged(
        fill
            ? look.copyWith(fill: true)
            : look.copyWith(fill: false, zoom: 1, panX: 0, panY: 0),
      ),
    ),
    const SizedBox(height: 8),
    // Enlarging only applies when the picture fills the frame; with the
    // whole picture it's greyed out.
    if (look.fill) Text(t.fillHint, style: AppText.small),
    _SliderRow(
      icon: Icons.zoom_in,
      label: t.enlarge,
      value: look.zoom,
      min: 1,
      max: ClipLook.maxZoom,
      shown: '${look.zoom.toStringAsFixed(1)}×',
      onChanged: look.fill ? (v) => onChanged(look.copyWith(zoom: v)) : null,
      onReset: look.zoom == 1 && look.panX == 0 && look.panY == 0
          ? null
          : () => onChanged(look.copyWith(zoom: 1, panX: 0, panY: 0)),
    ),
  ];

  ///
  /// The slider for [part]'s light or colour setting, from -100 to +100,
  /// or 0 to 100 for the vignette.
  ///
  Widget _tone(AppLocalizations t) {
    final value = _toneOf(look, part);
    return _SliderRow(
      icon: _toneIcon(part),
      label: _toneLabel(t, part),
      value: value,
      min: part == _Tool.vignette ? 0 : -1,
      max: 1,
      shown:
          '${value > 0 && part != _Tool.vignette ? '+' : ''}'
          '${(value * 100).round()}',
      onChanged: (v) => onChanged(_withTone(look, part, v)),
      onReset: value == 0 ? null : () => onChanged(_withTone(look, part, 0)),
    );
  }

  ///
  /// The volume slider, greyed out for a clip without sound.
  ///
  Widget _volume(AppLocalizations t) => _SliderRow(
    icon: look.volume == 0 || !hasSound ? Icons.volume_off : Icons.volume_up,
    label: t.volume,
    value: look.volume,
    min: 0,
    max: 1,
    shown: '${(look.volume * 100).round()}%',
    onChanged: hasSound ? (v) => onChanged(look.copyWith(volume: v)) : null,
    onReset: look.volume == 1
        ? null
        : () => onChanged(look.copyWith(volume: 1)),
  );

  ///
  /// The effect chips; a video shows them greyed out.
  ///
  List<Widget> _effects(AppLocalizations t) => [
    if (!isPhoto) Text(t.effectsForPhotos, style: AppText.small),
    const SizedBox(height: 8),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final effect in PhotoEffect.values)
          ChoiceChip(
            label: Text(_effectName(t, effect)),
            selected: look.effect == effect,
            onSelected: isPhoto
                ? (_) => onChanged(look.copyWith(effect: effect))
                : null,
          ),
      ],
    ),
  ];

  ///
  /// The name shown for [effect].
  ///
  static String _effectName(AppLocalizations t, PhotoEffect effect) =>
      switch (effect) {
        PhotoEffect.none => t.effectNone,
        PhotoEffect.bounceIn => t.effectBounceIn,
        PhotoEffect.shakeLeftRightIn => t.effectShakeLeftRightIn,
        PhotoEffect.shakeUpDownIn => t.effectShakeUpDownIn,
        PhotoEffect.bounceIntoCameraIn => t.effectBounceIntoCameraIn,
        PhotoEffect.expandIn => t.effectExpandIn,
        PhotoEffect.swipeInLeft => t.effectSwipeInLeft,
        PhotoEffect.swipeInRight => t.effectSwipeInRight,
        PhotoEffect.wiggle => t.effectWiggle,
        PhotoEffect.shakeLeftRight => t.effectShakeLeftRight,
        PhotoEffect.shakeUpDown => t.effectShakeUpDown,
        PhotoEffect.bounce => t.effectBounce,
        PhotoEffect.bounceIntoCamera => t.effectBounceIntoCamera,
      };
}

/* *****************************************
 *
 * An outlined button with an icon and a word, lavender when [active].
 *
 */
class _ToolButton extends StatelessWidget {
  ///
  /// Creates the button.
  ///
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool active;

  ///
  /// Draws the button.
  ///
  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.violet,
        backgroundColor: active ? AppColors.lavender : null,
        side: BorderSide(
          color: active ? AppColors.violet : AppColors.lavenderBorder,
          width: active ? 2 : 1,
        ),
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 48),
        textStyle: AppText.smallStrong,
      ),
    );
  }
}

/* *****************************************
 *
 * A labelled slider with its value, and a reset button once it's moved.
 *
 */
class _SliderRow extends StatelessWidget {
  ///
  /// Creates the row.
  ///
  const _SliderRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.shown,
    required this.onChanged,
    required this.onReset,
  });

  final IconData icon;
  final String label;
  final double value;
  final double min;
  final double max;

  /// The value as written next to the label.
  final String shown;

  /// Null greys the row out, when the setting doesn't apply.
  final ValueChanged<double>? onChanged;

  /// Null when the value is already where it starts.
  final VoidCallback? onReset;

  ///
  /// Draws the label line and the slider, greyed out without [onChanged].
  /// Reset is always there, greyed out while there's nothing to reset.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final on = onChanged != null;
    final grey = on ? null : AppColors.muted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 20, color: grey ?? AppColors.violet),
            const SizedBox(width: 8),
            Expanded(
              child: Text(label, style: AppText.body.copyWith(color: grey)),
            ),
            Text(shown, style: AppText.smallStrong.copyWith(color: grey)),
            TextButton(onPressed: on ? onReset : null, child: Text(t.reset)),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: 40,
          activeColor: AppColors.violet,
          semanticFormatterCallback: (_) => shown,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/* *****************************************
 *
 * The clip's own place, size and font for its date and caption, starting
 * from the movie's. A button goes back to the movie's.
 *
 */
class _TextControls extends StatelessWidget {
  ///
  /// Creates the controls for [text] over the movie's [movieStyle].
  ///
  const _TextControls({
    required this.text,
    required this.movieStyle,
    required this.onChanged,
  });

  final ClipText text;
  final MovieStyle movieStyle;
  final ValueChanged<ClipText> onChanged;

  ///
  /// Draws the place and size choices and the font chips.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final style = text.applyTo(movieStyle);
    ClipText change({
      CaptionFont? font,
      CaptionSize? size,
      CaptionPosition? position,
      CaptionAlign? align,
    }) => ClipText(
      font: font ?? text.font,
      size: size ?? text.size,
      position: position ?? text.position,
      align: align ?? text.align,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Spacer(),
            // Greyed out while the text already follows the movie.
            TextButton(
              onPressed: text.followsMovie
                  ? null
                  : () => onChanged(const ClipText()),
              child: Text(t.sameAsMovie),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ChoiceSegments<CaptionPosition>(
          value: style.position,
          options: {
            CaptionPosition.top: t.positionTop,
            CaptionPosition.middle: t.positionMiddle,
            CaptionPosition.bottom: t.positionBottom,
          },
          onChanged: (v) => onChanged(change(position: v)),
        ),
        const SizedBox(height: 10),
        ChoiceSegments<CaptionAlign>(
          value: style.align,
          options: {
            CaptionAlign.left: t.alignLeft,
            CaptionAlign.center: t.alignCenter,
            CaptionAlign.right: t.alignRight,
          },
          onChanged: (v) => onChanged(change(align: v)),
        ),
        const SizedBox(height: 10),
        ChoiceSegments<CaptionSize>(
          value: style.size,
          options: {
            CaptionSize.small: t.sizeSmall,
            CaptionSize.medium: t.sizeMedium,
            CaptionSize.large: t.sizeLarge,
          },
          onChanged: (v) => onChanged(change(size: v)),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final font in CaptionFont.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      font.displayName,
                      style: TextStyle(
                        fontFamily: font.family,
                        fontWeight: font.weight == null
                            ? null
                            : FontWeight.values[font.weight! ~/ 100 - 1],
                        fontSize: 16,
                      ),
                    ),
                    selected: font == style.font,
                    selectedColor: AppColors.lavender,
                    side: BorderSide(
                      color: font == style.font
                          ? AppColors.violet
                          : AppColors.lavenderBorder,
                    ),
                    showCheckmark: false,
                    onSelected: (_) => onChanged(change(font: font)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
