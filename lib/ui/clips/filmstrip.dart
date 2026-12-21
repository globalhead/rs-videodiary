import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

import '../../domain/clip.dart';
import '../theme.dart';

/* *****************************************
 *
 * A strip of frames from the original that slides under a violet window
 * fixed in the middle; what's under the window becomes the clip. Dragging
 * moves the video by as far as the finger goes, from wherever the finger
 * lands. A tap moves nothing.
 *
 * While the whole original plays, [playhead] slides the frames along
 * instead, keeping the playing moment at the window's left edge, marked
 * by a white line.
 *
 * Handles on the window's left and right edges change the clip's length
 * in tenths of a second: the left one moves the start and keeps the end,
 * the right one moves the end. While a handle is dragged the frames hold
 * still, so the handle stays under the finger; on letting go the window
 * centres again.
 *
 * A short original spans the strip's width, so its start and end can both
 * reach the window. A longer one is drawn at [secondsAcross] seconds per
 * width and slides further. When that would squeeze the window narrower
 * than [minWindow], so its handles all but touch, the strip zooms in
 * until the window is that wide again.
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

  /// The most of the original shown across the strip's width at once.
  static const Duration secondsAcross = Duration(seconds: 30);

  /// The narrowest the window is drawn, in pixels: room for both handles
  /// with a clear gap of the picture between them.
  static const double minWindow = 72;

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
class _FilmstripState extends State<Filmstrip> {
  static const double _height = 56;

  /// The finger's position when the drag began.
  double _grabX = 0;

  /// The window's start when the drag began.
  Duration _grabStart = Duration.zero;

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
  /// Ends a handle drag; the window centres again.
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
        final across = math.min(
          widget.original.inMicroseconds,
          Filmstrip.secondsAcross.inMicroseconds,
        );
        // Pixels per microsecond of video.
        final held = _held;
        // Zoomed in when the window would be too narrow to see between
        // its handles.
        final scale =
            held?.scale ??
            math.max(
              width / math.max(across, 1),
              math.min(Filmstrip.minWindow, width) /
                  math.max(widget.length.inMicroseconds, 1),
            );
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

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onHorizontalDragStart: (d) {
            _grabX = d.localPosition.dx;
            _grabStart = widget.start;
          },
          // The video follows the finger, so dragging left brings later
          // frames under the window.
          onHorizontalDragUpdate: (d) => widget.onStart(
            _grabStart -
                Duration(
                  microseconds: ((d.localPosition.dx - _grabX) / scale).round(),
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
                          border: Border.all(color: AppColors.violet, width: 3),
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
                            ((at - widget.start).inMicroseconds * scale).clamp(
                              0.0,
                              windowWidth,
                            ) -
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
