import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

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
 * A short original spans the strip's width, so its start and end can both
 * reach the window. A longer one is drawn at [secondsAcross] seconds per
 * width and slides further.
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
    this.playhead,
  });

  /// The most of the original shown across the strip's width at once.
  static const Duration secondsAcross = Duration(seconds: 30);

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

  /// Where the whole original is playing or paused, or null when it isn't.
  final Duration? playhead;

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
        final scale = width / math.max(across, 1);
        final windowWidth = (widget.length.inMicroseconds * scale).clamp(
          14.0,
          width,
        );
        final windowLeft = (width - windowWidth) / 2;
        final shownFrom = widget.playhead ?? widget.start;
        final stripLeft = windowLeft - shownFrom.inMicroseconds * scale;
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
}
