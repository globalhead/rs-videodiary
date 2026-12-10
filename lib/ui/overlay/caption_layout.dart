import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../domain/caption_font.dart';
import '../../domain/clip.dart';
import '../../domain/movie.dart';

///
/// The date as a movie shows it, in the phone's language, such as
/// "Dec 4, 2026" or "4. Dez. 2026".
///
String movieDate(Clip clip, String localeName) =>
    DateFormat.yMMMd(localeName).format(clip.date.toDateTime());

/* *****************************************
 *
 * The date and caption of one clip, laid out for a frame of a given size.
 *
 * The preview and the rendered movie both draw from this one layout, so
 * what the preview shows is what the movie gets. Every size is a share of
 * the frame, so the text looks the same at 720p and 4K.
 *
 */
class CaptionLayout {
  ///
  /// Lays out [clip]'s date and caption for a [frame] with the movie's
  /// [style], changed by the clip's own font, size and place. Hidden or
  /// empty parts are left out.
  ///
  factory CaptionLayout({
    required Size frame,
    required MovieStyle style,
    required Clip clip,
    required String localeName,
  }) {
    style = clip.text.applyTo(style);
    // Sized by the frame's shorter side, so text is the same size in a
    // portrait movie as in a landscape one.
    final captionSize = frame.shortestSide * style.size.heightShare;
    final dateSize = captionSize * 0.72;
    final marginX = frame.width * 0.05;
    final marginY = frame.height * 0.07;
    final maxWidth = frame.width * 0.8;
    final shadow = captionSize * 0.18;

    TextPainter? paint(String text, double size) {
      if (text.isEmpty) return null;
      return TextPainter(
        text: TextSpan(text: text, style: _style(style.font, size, shadow)),
        textAlign: switch (style.align) {
          CaptionAlign.left => TextAlign.left,
          CaptionAlign.center => TextAlign.center,
          CaptionAlign.right => TextAlign.right,
        },
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxWidth);
    }

    final date = style.showDates
        ? paint(movieDate(clip, localeName), dateSize)
        : null;
    final caption = style.showCaptions
        ? paint(clip.caption, captionSize)
        : null;
    // The pill's room around the date, which the date's line makes room
    // for so the pill doesn't run into the caption or the frame's edge.
    final pillX = style.datePill == DatePill.none ? 0.0 : dateSize * 0.45;
    final pillY = style.datePill == DatePill.none ? 0.0 : dateSize * 0.12;
    final dateWidth = (date?.width ?? 0) + (date == null ? 0 : 2 * pillX);
    final dateHeight = (date?.height ?? 0) + (date == null ? 0 : 2 * pillY);
    final gap = date != null && caption != null ? captionSize * 0.2 : 0.0;
    final height = dateHeight + gap + (caption?.height ?? 0);
    final top = switch (style.position) {
      CaptionPosition.top => marginY,
      CaptionPosition.middle => (frame.height - height) / 2,
      CaptionPosition.bottom => frame.height - marginY - height,
    };
    final width = [
      dateWidth,
      caption?.width ?? 0,
    ].reduce((a, b) => a > b ? a : b);
    // Where a line of text [w] wide starts across the frame.
    double leftOf(double w) => switch (style.align) {
      CaptionAlign.left => marginX,
      CaptionAlign.center => (frame.width - w) / 2,
      CaptionAlign.right => frame.width - marginX - w,
    };
    return CaptionLayout._(
      date: date,
      caption: caption,
      dateOffset: Offset(leftOf(dateWidth) + pillX, top + pillY),
      captionOffset: Offset(
        leftOf(caption?.width ?? 0),
        top + dateHeight + gap,
      ),
      datePill: date == null || style.datePill == DatePill.none
          ? null
          : (
              rect: Rect.fromLTWH(
                leftOf(dateWidth),
                top,
                dateWidth,
                dateHeight,
              ),
              alpha: style.datePill.alpha,
            ),
      textBounds: Rect.fromLTWH(leftOf(width), top, width, height),
      shadowReach: shadow * 2,
    );
  }

  ///
  /// Creates the finished layout.
  ///
  CaptionLayout._({
    required this.date,
    required this.caption,
    required this.dateOffset,
    required this.captionOffset,
    required this.textBounds,
    required this.shadowReach,
    this.datePill,
  });

  /// The grey pill behind the date, where it goes and how strong it is;
  /// null for none.
  final ({Rect rect, double alpha})? datePill;

  final TextPainter? date;
  final TextPainter? caption;
  final Offset dateOffset;
  final Offset captionOffset;
  final Rect textBounds;
  final double shadowReach;

  /// Whether there is anything to draw.
  bool get isEmpty => date == null && caption == null;

  /// The area the text and its shadow cover, in whole pixels. The rendered
  /// movie stores only this part of the frame as a picture.
  Rect get paintBounds {
    final r = textBounds.inflate(shadowReach);
    return Rect.fromLTRB(
      r.left.floorToDouble(),
      r.top.floorToDouble(),
      r.right.ceilToDouble(),
      r.bottom.ceilToDouble(),
    );
  }

  ///
  /// Draws the date and caption onto [canvas], in frame coordinates.
  ///
  void paint(Canvas canvas) {
    if (datePill case (:final rect, :final alpha)) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
        Paint()..color = const Color(DatePill.grey).withValues(alpha: alpha),
      );
    }
    date?.paint(canvas, dateOffset);
    caption?.paint(canvas, captionOffset);
  }

  ///
  /// Frees the laid-out text.
  ///
  void dispose() {
    date?.dispose();
    caption?.dispose();
  }

  ///
  /// White text in [font] at [size], with a soft dark shadow so it reads
  /// on light and dark pictures alike.
  ///
  static TextStyle _style(CaptionFont font, double size, double shadow) =>
      TextStyle(
        fontFamily: font.family,
        fontWeight: switch (font.weight) {
          final int w => FontWeight.values[w ~/ 100 - 1],
          null => null,
        },
        fontSize: size,
        height: 1.2,
        color: Colors.white,
        shadows: [
          Shadow(
            color: Colors.black.withValues(alpha: 0.65),
            blurRadius: shadow,
            offset: Offset(0, shadow * 0.25),
          ),
        ],
      );
}

/* *****************************************
 *
 * Draws a clip's date and caption over a frame, for the preview and the
 * movie's tiles.
 *
 */
class CaptionOverlay extends StatelessWidget {
  ///
  /// Creates the overlay for [clip] with the movie's [style].
  ///
  const CaptionOverlay({
    super.key,
    required this.clip,
    required this.style,
    required this.localeName,
  });

  final Clip clip;
  final MovieStyle style;
  final String localeName;

  ///
  /// Fills the frame it's given and paints the text into it.
  ///
  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _CaptionPainter(clip, style, localeName),
      size: Size.infinite,
    );
  }
}

/* *****************************************
 *
 * Paints a [CaptionLayout] at the size of the widget.
 *
 */
class _CaptionPainter extends CustomPainter {
  ///
  /// Creates the painter.
  ///
  _CaptionPainter(this.clip, this.style, this.localeName);

  final Clip clip;
  final MovieStyle style;
  final String localeName;

  ///
  /// Lays out the text for this size and paints it.
  ///
  @override
  void paint(Canvas canvas, Size size) {
    final layout = CaptionLayout(
      frame: size,
      style: style,
      clip: clip,
      localeName: localeName,
    );
    layout.paint(canvas);
    layout.dispose();
  }

  ///
  /// Repaints when the clip, its text or the settings changed.
  ///
  @override
  bool shouldRepaint(_CaptionPainter old) =>
      old.clip.id != clip.id ||
      old.clip.caption != clip.caption ||
      old.clip.date != clip.date ||
      old.clip.text != clip.text ||
      old.style != style ||
      old.localeName != localeName;
}
