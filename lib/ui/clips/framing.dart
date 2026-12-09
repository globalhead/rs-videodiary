import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../domain/clip_look.dart';
import '../../domain/photo_effect.dart';
import '../../l10n/generated/app_localizations.dart';
import 'tone_filter.dart';

/* *****************************************
 *
 * A picture laid out in the movie's frame the way the clip will show it:
 * turned, mirrored, its light and colour changed as [look] says, then either whole and
 * centred with black around it, or filling the frame, enlarged and moved
 * as chosen. A photo with an effect keeps moving within its own frame,
 * over dark grey, looping every [length]. [child] is the upright picture
 * and fills whatever box it's given.
 *
 */
class FramedPicture extends StatelessWidget {
  ///
  /// Creates the layout for an upright picture [aspect] times as wide as
  /// it's high.
  ///
  const FramedPicture({
    super.key,
    required this.look,
    required this.aspect,
    required this.child,
    this.length = const Duration(seconds: 2),
  });

  final ClipLook look;
  final double aspect;
  final Widget child;

  /// How long the clip is, so an effect loops as the clip would.
  final Duration length;

  ///
  /// Places the turned picture whole, or the part [ClipLook.cropFor]
  /// chooses across the whole frame, and sets it moving.
  ///
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final height = box.maxHeight;
        final turned = look.sideways ? 1 / aspect : aspect;
        Widget shown = Transform.flip(
          flipX: look.flipped,
          child: RotatedBox(quarterTurns: look.quarterTurns, child: child),
        );
        shown = ToneFiltered(look: look, child: shown);
        // The vignette darkens the kept frame's corners and moves with it.
        Widget moving(Widget frame) {
          frame = Vignette(amount: look.vignette, child: frame);
          return look.effect == PhotoEffect.none
              ? frame
              : MovingPhoto(effect: look.effect, length: length, child: frame);
        }

        // The box is the frame, so its shape is the movie's.
        final crop = look.cropFor(turned, frame: width / height);
        if (crop == null) {
          final wide = turned > width / height;
          return Center(
            child: SizedBox(
              width: wide ? width : height * turned,
              height: wide ? width / turned : height,
              child: moving(shown),
            ),
          );
        }
        final pictureWidth = width / crop.width;
        final pictureHeight = height / crop.height;
        return moving(
          ClipRect(
            child: Stack(
              children: [
                Positioned(
                  left: -crop.left * pictureWidth,
                  top: -crop.top * pictureHeight,
                  width: pictureWidth,
                  height: pictureHeight,
                  child: shown,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/* *****************************************
 *
 * A photo's frame moving with [effect] over dark grey, from the start
 * again every [length], as the clip will play. An intro holds still a
 * second longer before it starts again.
 *
 */
class MovingPhoto extends StatefulWidget {
  ///
  /// Creates the moving frame around [child].
  ///
  const MovingPhoto({
    super.key,
    required this.effect,
    required this.length,
    required this.child,
  });

  final PhotoEffect effect;
  final Duration length;
  final Widget child;

  ///
  /// Creates the state that holds the clock.
  ///
  @override
  State<MovingPhoto> createState() => _MovingPhotoState();
}

/* *****************************************
 *
 * Runs the clock that drives the movement.
 *
 */
class _MovingPhotoState extends State<MovingPhoto>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: _loop,
  )..repeat();

  /// How much longer an intro holds still before it plays again, so it
  /// can be seen settle. Only here: the saved clip is as long as chosen.
  static const _introPause = Duration(seconds: 1);

  /// The loop's length; never zero, so the clock can run.
  Duration get _loop {
    final length = widget.length > Duration.zero
        ? widget.length
        : const Duration(seconds: 1);
    return widget.effect.restsAfter > 0 ? length + _introPause : length;
  }

  ///
  /// Restarts the clock when the clip's length or the effect changes.
  ///
  @override
  void didUpdateWidget(MovingPhoto old) {
    super.didUpdateWidget(old);
    if (old.length != widget.length || old.effect != widget.effect) {
      _clock
        ..duration = _loop
        ..repeat();
    }
  }

  ///
  /// Stops the clock.
  ///
  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  ///
  /// Draws the frame where the effect has it at this moment.
  ///
  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: ColoredBox(
        color: const Color(PhotoEffect.background),
        child: LayoutBuilder(
          builder: (context, box) => AnimatedBuilder(
            animation: _clock,
            child: widget.child,
            builder: (context, child) {
              final seconds =
                  _clock.value *
                  _loop.inMicroseconds /
                  Duration.microsecondsPerSecond;
              final m = widget.effect.at(seconds);
              return Transform(
                alignment: Alignment.center,
                transform:
                    Matrix4.translationValues(
                        m.dx * box.maxWidth,
                        m.dy * box.maxHeight,
                        0,
                      )
                      ..rotateZ(m.turn)
                      ..scaleByDouble(m.scale, m.scale, 1, 1),
                child: child,
              );
            },
          ),
        ),
      ),
    );
  }
}

/* *****************************************
 *
 * Lets a filled picture be moved with one finger and enlarged with two.
 * It takes over a touch as soon as the finger moves a little, before the
 * page can scroll, but a plain tap still reaches what's underneath, such
 * as the play arrow. VoiceOver gets actions to move the picture. When the
 * picture shows whole, [child] is left as it is.
 *
 */
class FramingGestures extends StatefulWidget {
  ///
  /// Creates the gestures for a picture [aspect] times as wide as it's
  /// high, upright, shown in the frame with [look].
  ///
  const FramingGestures({
    super.key,
    required this.look,
    required this.aspect,
    required this.onChanged,
    required this.child,
  });

  final ClipLook look;
  final double aspect;
  final ValueChanged<ClipLook> onChanged;
  final Widget child;

  ///
  /// Creates the state that remembers the zoom when a pinch began.
  ///
  @override
  State<FramingGestures> createState() => _FramingGesturesState();
}

/* *****************************************
 *
 * The zoom when the current pinch began.
 *
 */
class _FramingGesturesState extends State<FramingGestures> {
  /// How far one VoiceOver action moves the picture.
  static const double _step = 0.25;

  double _startZoom = 1;

  ///
  /// Wraps [FramingGestures.child] in the gestures while the picture
  /// fills the frame.
  ///
  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    if (!look.fill) return widget.child;
    final t = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final frame = box.biggest;
        return Semantics(
          customSemanticsActions: {
            CustomSemanticsAction(label: t.moveLeft): () =>
                widget.onChanged(look.copyWith(panX: look.panX - _step)),
            CustomSemanticsAction(label: t.moveRight): () =>
                widget.onChanged(look.copyWith(panX: look.panX + _step)),
            CustomSemanticsAction(label: t.moveUp): () =>
                widget.onChanged(look.copyWith(panY: look.panY - _step)),
            CustomSemanticsAction(label: t.moveDown): () =>
                widget.onChanged(look.copyWith(panY: look.panY + _step)),
          },
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: {
              _FramingRecognizer:
                  GestureRecognizerFactoryWithHandlers<_FramingRecognizer>(
                    _FramingRecognizer.new,
                    (r) => r
                      ..onStart = _start
                      ..onUpdate = (d) => _update(d, frame),
                  ),
            },
            child: widget.child,
          ),
        );
      },
    );
  }

  ///
  /// Remembers the zoom a pinch starts from.
  ///
  void _start(ScaleStartDetails details) => _startZoom = widget.look.zoom;

  ///
  /// Enlarges by the pinch so far and moves by the fingers' movement
  /// since the last update. The picture follows the fingers: moving them
  /// right shows more of the picture's left.
  ///
  void _update(ScaleUpdateDetails details, Size frame) {
    var look = widget.look.copyWith(zoom: _startZoom * details.scale);
    final turned = look.sideways ? 1 / widget.aspect : widget.aspect;
    final crop = look.cropFor(turned, frame: frame.width / frame.height);
    if (crop == null) return;
    // How far the enlarged picture reaches past the frame each way.
    final spareX = frame.width / crop.width - frame.width;
    final spareY = frame.height / crop.height - frame.height;
    final delta = details.focalPointDelta;
    look = look.copyWith(
      panX: spareX <= 0 ? look.panX : look.panX - 2 * delta.dx / spareX,
      panY: spareY <= 0 ? look.panY : look.panY - 2 * delta.dy / spareY,
    );
    if (look != widget.look) widget.onChanged(look);
  }
}

/* *****************************************
 *
 * A pinch-and-drag recogniser that wins as soon as the first finger moves
 * a few pixels, ahead of the page's scrolling, which waits for more. A
 * tap that hardly moves is left to whatever else wants it.
 *
 */
class _FramingRecognizer extends ScaleGestureRecognizer {
  /// How far the first finger may move before the touch counts as ours.
  static const double _claim = 6;

  /// Where the first finger went down.
  Offset? _down;

  ///
  /// Remembers where the first finger went down.
  ///
  @override
  void addAllowedPointer(PointerDownEvent event) {
    _down ??= event.position;
    super.addAllowedPointer(event);
  }

  ///
  /// Claims the touch once a finger has moved far enough.
  ///
  @override
  void handleEvent(PointerEvent event) {
    final down = _down;
    if (event is PointerMoveEvent &&
        down != null &&
        (event.position - down).distance > _claim) {
      _down = null;
      resolve(GestureDisposition.accepted);
    }
    super.handleEvent(event);
  }

  ///
  /// Forgets the touch once every finger is lifted.
  ///
  @override
  void didStopTrackingLastPointer(int pointer) {
    _down = null;
    super.didStopTrackingLastPointer(pointer);
  }

  @override
  String get debugDescription => 'framing';
}

///
/// A picture's width over its height, or the frame's own shape when it
/// isn't known yet.
///
double aspectOr(double? aspect) =>
    aspect == null || aspect.isNaN || aspect <= 0 || aspect.isInfinite
    ? ClipLook.frameAspect
    : math.max(aspect, 0.01);
