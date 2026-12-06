import 'dart:io';

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';

import '../theme.dart';

/* *****************************************
 *
 * A strip of frames from the original with a violet window over the part
 * that becomes the clip. A finger put down anywhere moves the window from
 * where it is, by as far as the finger goes, so it never jumps under the
 * finger. A tap beside the window moves it there.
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
  });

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

  ///
  /// Creates the state that remembers where a drag began.
  ///
  @override
  State<Filmstrip> createState() => _FilmstripState();
}

/* *****************************************
 *
 * Where the finger and the window were when a drag began.
 *
 */
class _FilmstripState extends State<Filmstrip> {
  static const double _height = 56;

  /// Room either side of a narrow window that still counts as on it.
  static const double _grabMargin = 16;

  /// The finger's position when the drag began.
  double _grabX = 0;

  /// The window's start when the drag began.
  Duration _grabStart = Duration.zero;

  ///
  /// Draws the frames and the window, and turns drags and taps into
  /// start times.
  ///
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final total = widget.original.inMicroseconds.clamp(1, 1 << 62);
        final windowWidth = (width * widget.length.inMicroseconds / total)
            .clamp(14.0, width);
        final left = (width * widget.start.inMicroseconds / total).clamp(
          0.0,
          width - windowWidth,
        );

        /// The time [dx] points along the strip covers.
        Duration across(double dx) =>
            Duration(microseconds: (dx / width * total).round());

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onHorizontalDragStart: (d) {
            _grabX = d.localPosition.dx;
            _grabStart = widget.start;
          },
          onHorizontalDragUpdate: (d) =>
              widget.onStart(_grabStart + across(d.localPosition.dx - _grabX)),
          onTapUp: (d) {
            final x = d.localPosition.dx;
            final onWindow =
                x >= left - _grabMargin &&
                x <= left + windowWidth + _grabMargin;
            if (onWindow) return;
            widget.onStart(across(x) - widget.length ~/ 2);
          },
          child: SizedBox(
            height: _height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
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
                        const Expanded(child: ColoredBox(color: AppColors.ink)),
                    ],
                  ),
                ),
                Positioned(
                  left: left,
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
