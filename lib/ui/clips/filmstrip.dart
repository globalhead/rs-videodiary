import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart' show FrictionSimulation;

import '../../domain/clip.dart';
import '../theme.dart';

/* *****************************************
 *
 * A strip of frames from the original that slides under a violet window
 * fixed in the middle; what's under the window becomes the clip. Dragging
 * moves the video by as far as the finger goes, from wherever the finger
 * lands. Let go mid-swipe and it glides on, slowing down until it stops,
 * the way a list scrolls on in iOS; touching it again stops it. A tap
 * moves nothing.
 *
 * While the whole original plays, [playhead] slides the frames along
 * instead, keeping the playing moment at the window's left edge, marked
 * by a white line.
 *
 * Handles on the window's left and right edges change the clip's length
 * in tenths of a second: the left one moves the start and keeps the end,
 * the right one moves the end. While a handle is dragged the frames hold
 * still, so the handle stays under the finger; on letting go the window
 * goes back to its size in the middle and the frames rescale under it.
 *
 * The window is always the same size, a [windowShare] of the strip's
 * width in its middle: the frames are drawn at whatever scale makes the
 * clip's length fill it, so a short clip zooms in and a long one out.
 *
 */
class Filmstrip extends StatefulWidget {
  ///
  /// Creates the strip.
  ///
  const Filmstrip({
    super.key,
    required this.frames,
    required this.original,
    required this.start,
    required this.length,
    required this.onStart,
    required this.onTrim,
    this.playhead,
    this.previewAt,
  });

  /// How much of the original one width of frames is asked for, for
  /// [framesFor].
  static const Duration secondsAcross = Duration(seconds: 30);

  /// How much of the strip's width the window takes up, whatever the
  /// clip's length.
  static const double windowShare = 0.2;

  /// How many frames to ask for so a strip of an [original] this long has
  /// about ten frames per width.
  static int framesFor(Duration original) {
    final widths = original.inMicroseconds / secondsAcross.inMicroseconds;
    return (widths * 10).ceil().clamp(10, 40);
  }

  /// Frame pictures spread evenly over the original.
  final List<String> frames;

  /// How long the original is.
  final Duration original;

  /// Where the window starts.
  final Duration start;

  /// How long the window is.
  final Duration length;

  /// Asked for a new start; the screen keeps it within the original.
  final ValueChanged<Duration> onStart;

  /// Asked for a new start and length by a handle; the screen keeps them
  /// within the original and the lengths a clip can have.
  final void Function(Duration start, Duration length) onTrim;

  /// Where the whole original is playing or paused, or null when it isn't.
  final Duration? playhead;

  /// Where the chosen part is while it's previewed, or null when it isn't:
  /// a thin violet line in the window marks it.
  final Duration? previewAt;

  /// The key of the line that marks [previewAt].
  static const previewLine = ValueKey('filmstrip-preview-line');

  ///
  /// Creates the state that remembers where a drag began.
  ///
  @override
  State<Filmstrip> createState() => _FilmstripState();
}

/* *****************************************
 *
 * Where the finger and the video were when a drag began.
 *
 */
class _FilmstripState extends State<Filmstrip>
    with SingleTickerProviderStateMixin {
  static const double _height = 56;

  /// How quickly a glide slows down: the share of its speed it keeps
  /// after a second, as in iOS scrolling.
  static const double _friction = 0.135;

  /// Runs the glide after a swipe; its value is the window's start in
  /// microseconds.
  late final AnimationController _glide = AnimationController.unbounded(
    vsync: this,
  )..addListener(_glideOn);

  ///
  /// Forgets the old frames' pictures when new frames come. The screen
  /// writes every original's frames to the same files, and Flutter keeps
  /// pictures by file name, so without this the next original showed the
  /// last one's frames.
  ///
  @override
  void didUpdateWidget(Filmstrip old) {
    super.didUpdateWidget(old);
    if (!identical(old.frames, widget.frames)) _forget(old.frames);
  }

  ///
  /// Stops the glide and forgets the frames' pictures.
  ///
  @override
  void dispose() {
    _glide.dispose();
    _forget(widget.frames);
    super.dispose();
  }

  ///
  /// Drops the pictures of [frames] from Flutter's image cache.
  ///
  static void _forget(List<String> frames) {
    for (final f in frames) {
      unawaited(FileImage(File(f)).evict());
    }
  }

  ///
  /// Asks for the start the glide has reached. Past either end the screen
  /// holds the start there, and the glide stops.
  ///
  void _glideOn() {
    final asked = Duration(microseconds: _glide.value.round());
    if (asked.isNegative || asked > widget.original - widget.length) {
      _glide.stop();
    }
    widget.onStart(asked);
  }

  ///
  /// Sets the frames gliding on at the speed the finger left with,
  /// [velocity] pixels a second at [scale] pixels per microsecond.
  ///
  void _fling(double velocity, double scale) {
    // Slow swipes just stop, so a careful placement stays put.
    if (velocity.abs() < 50) return;
    _glide.animateWith(
      FrictionSimulation(
        _friction,
        // Where the finger last asked for, which the screen may not have
        // drawn yet.
        _dragTo.inMicroseconds.toDouble(),
        -velocity / scale,
      ),
    );
  }

  /// The finger's position when the drag began.
  double _grabX = 0;

  /// The window's start when the drag began.
  Duration _grabStart = Duration.zero;

  /// The start the finger last asked for while dragging the frames.
  Duration _dragTo = Duration.zero;

  /// The window's length when a handle drag began.
  Duration _grabLength = Duration.zero;

  /// Where the frames were drawn and at what scale while a handle is
  /// dragged, so they hold still; null otherwise.
  ({double stripLeft, double scale})? _held;

  /// How wide each handle is drawn, and how wide the area that grabs it.
  static const double _handle = 18;
  static const double _grab = 36;

  ///
  /// Starts a handle drag: remembers the window and holds the frames.
  ///
  void _grabHandle(DragStartDetails d, double stripLeft, double scale) {
    _grabX = d.globalPosition.dx;
    _grabStart = widget.start;
    _grabLength = widget.length;
    _glide.stop();
    setState(() => _held = (stripLeft: stripLeft, scale: scale));
  }

  ///
  /// Moves the left handle: the start follows the finger, the end stays.
  ///
  void _moveLeft(DragUpdateDetails d) {
    final held = _held;
    if (held == null) return;
    final moved = _micros((d.globalPosition.dx - _grabX) / held.scale);
    final end = _grabStart + _grabLength;
    var start = _grabStart + moved;
    if (start.isNegative) start = Duration.zero;
    final length = _clamp(_tenths(end - start));
    widget.onTrim(end - length, length);
  }

  ///
  /// Moves the right handle: the end follows the finger, the start stays.
  ///
  void _moveRight(DragUpdateDetails d) {
    final held = _held;
    if (held == null) return;
    final moved = _micros((d.globalPosition.dx - _grabX) / held.scale);
    var length = _grabLength + moved;
    final room = widget.original - _grabStart;
    if (length > room) length = room;
    widget.onTrim(_grabStart, _clamp(_tenths(length)));
  }

  ///
  /// Ends a handle drag; the window goes back to its size in the middle.
  ///
  void _letGo() => setState(() => _held = null);

  /// [d] kept between the shortest and longest clip.
  static Duration _clamp(Duration d) => d < Clip.shortest
      ? Clip.shortest
      : d > Clip.longest
      ? Clip.longest
      : d;

  static Duration _micros(double us) => Duration(microseconds: us.round());

  /// [d] to the nearest tenth of a second, rounded down when it would
  /// otherwise run past what's there.
  static Duration _tenths(Duration d) =>
      Duration(milliseconds: (d.inMilliseconds ~/ 100) * 100);

  ///
  /// Draws the sliding frames, a shade either side of the window, and the
  /// window; turns drags into start times.
  ///
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        // Pixels per microsecond of video: whatever makes the clip fill
        // the window.
        final held = _held;
        final scale =
            held?.scale ??
            width *
                Filmstrip.windowShare /
                math.max(widget.length.inMicroseconds, 1);
        final windowWidth = (widget.length.inMicroseconds * scale).clamp(
          14.0,
          width,
        );
        final shownFrom = widget.playhead ?? widget.start;
        // While a handle is dragged the frames stay where they were and
        // the window moves over them; otherwise the window is centred.
        final double windowLeft;
        final double stripLeft;
        if (held != null) {
          stripLeft = held.stripLeft;
          windowLeft = stripLeft + widget.start.inMicroseconds * scale;
        } else {
          windowLeft = (width - windowWidth) / 2;
          stripLeft = windowLeft - shownFrom.inMicroseconds * scale;
        }
        final stripWidth = widget.original.inMicroseconds * scale;

        // A touch anywhere on the strip stops a glide, as in a list.
        return Listener(
          onPointerDown: (_) => _glide.stop(),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragStart: (d) {
              _glide.stop();
              _grabX = d.localPosition.dx;
              _grabStart = widget.start;
              _dragTo = widget.start;
            },
            onHorizontalDragEnd: (d) =>
                _fling(d.velocity.pixelsPerSecond.dx, scale),
            // The video follows the finger, so dragging left brings later
            // frames under the window.
            onHorizontalDragUpdate: (d) => widget.onStart(
              _dragTo =
                  _grabStart -
                  Duration(
                    microseconds: ((d.localPosition.dx - _grabX) / scale)
                        .round(),
                  ),
            ),
            child: SizedBox(
              height: _height,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ColoredBox(
                  color: AppColors.lavender,
                  child: Stack(
                    children: [
                      Positioned(
                        left: stripLeft,
                        width: stripWidth,
                        top: 0,
                        bottom: 0,
                        child: Row(
                          children: [
                            for (final f in widget.frames)
                              Expanded(
                                child: Image.file(
                                  File(f),
                                  height: _height,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) =>
                                      const ColoredBox(color: AppColors.ink),
                                ),
                              ),
                            if (widget.frames.isEmpty)
                              const Expanded(
                                child: ColoredBox(color: AppColors.ink),
                              ),
                          ],
                        ),
                      ),
                      // Shade over what stays out of the clip.
                      Positioned(
                        left: 0,
                        width: windowLeft,
                        top: 0,
                        bottom: 0,
                        child: const ColoredBox(color: Color(0x66FFFFFF)),
                      ),
                      Positioned(
                        left: windowLeft + windowWidth,
                        right: 0,
                        top: 0,
                        bottom: 0,
                        child: const ColoredBox(color: Color(0x66FFFFFF)),
                      ),
                      Positioned(
                        left: windowLeft,
                        width: windowWidth,
                        top: 0,
                        bottom: 0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: AppColors.violet,
                              width: 3,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                      if (widget.playhead == null) ...[
                        _handleAt(
                          left: windowLeft - _grab / 2,
                          icon: Icons.chevron_left,
                          onStart: (d) => _grabHandle(d, stripLeft, scale),
                          onUpdate: _moveLeft,
                        ),
                        _handleAt(
                          left: windowLeft + windowWidth - _grab / 2,
                          icon: Icons.chevron_right,
                          onStart: (d) => _grabHandle(d, stripLeft, scale),
                          onUpdate: _moveRight,
                        ),
                      ],
                      if (widget.previewAt case final at?
                          when widget.playhead == null)
                        Positioned(
                          left:
                              windowLeft +
                              ((at - widget.start).inMicroseconds * scale)
                                  .clamp(0.0, windowWidth) -
                              1,
                          width: 2,
                          top: 0,
                          bottom: 0,
                          child: const DecoratedBox(
                            key: Filmstrip.previewLine,
                            decoration: BoxDecoration(
                              color: AppColors.violet,
                              // A faint light edge keeps it seen on dark
                              // frames too.
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x99FFFFFF),
                                  blurRadius: 2,
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (widget.playhead != null)
                        Positioned(
                          left: windowLeft - 1.5,
                          width: 3,
                          top: 0,
                          bottom: 0,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x66000000),
                                  blurRadius: 3,
                                ),
                              ],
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
      },
    );
  }

  ///
  /// One handle: a violet tab with a chevron on the window's edge, in a
  /// wider invisible area that's easy to grab.
  ///
  Widget _handleAt({
    required double left,
    required IconData icon,
    required GestureDragStartCallback onStart,
    required GestureDragUpdateCallback onUpdate,
  }) => Positioned(
    left: left,
    width: _grab,
    top: 0,
    bottom: 0,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: onStart,
      onHorizontalDragUpdate: onUpdate,
      onHorizontalDragEnd: (_) => _letGo(),
      onHorizontalDragCancel: _letGo,
      child: Center(
        child: Container(
          width: _handle,
          height: double.infinity,
          decoration: BoxDecoration(
            color: AppColors.violet,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(icon, color: AppColors.white, size: 18),
        ),
      ),
    ),
  );
}
