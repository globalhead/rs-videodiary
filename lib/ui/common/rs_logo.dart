import 'package:flutter/material.dart';

import '../theme.dart';

/* *****************************************
 *
 * The Ridiculously Simple logo: a green circle with a white "RS" and a smile.
 *
 * It is the logo of the Ridiculously Simple family of apps, not of the video
 * diary alone. Below the minimum size in the assert the letters and the smile
 * blur away, so it is never shown smaller (website favicons are the one
 * exception).
 *
 */
class RsLogo extends StatelessWidget {
  ///
  /// Creates the logo. The assert stops anyone from drawing it too small.
  ///
  const RsLogo({super.key, this.size = 44, this.whiteBand = 0})
    : assert(size >= 40, 'The logo is never shown below 40 points.');

  /// The circle's diameter, white band included.
  final double size;

  /// A white ring around the circle, to set it apart from a coloured title bar.
  final double whiteBand;

  ///
  /// Draws the logo, named for screen readers.
  ///
  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Ridiculously Simple',
      child: CustomPaint(
        size: Size.square(size),
        painter: _RsLogoPainter(whiteBand),
      ),
    );
  }
}

/* *****************************************
 *
 * Paints the logo from the traced letter outlines, so it needs no image
 * file and stays sharp at every size.
 *
 */
class _RsLogoPainter extends CustomPainter {
  ///
  /// Creates the painter, with an optional white band around the circle.
  ///
  _RsLogoPainter(this.whiteBand);

  final double whiteBand;

  // The R and S of Sora ExtraBold in font units, y pointing down, cap height
  // 736. Traced from assets/fonts/Sora/Sora-ExtraBold.ttf, 40 units apart.
  static const _letters =
      'M0 0L0 -736L186 -736L186 0ZM440 0L235 -310L437 -310L654 0Z'
      'M139 -224L139 -367L314 -367Q347 -367 371 -380Q395 -393 408.5 -417'
      'Q422 -441 422 -473Q422 -506 408.5 -530Q395 -554 371 -567'
      'Q347 -580 314 -580L139 -580L139 -736L303 -736Q398 -736 467 -707.5'
      'Q536 -679 573 -623.5Q610 -568 610 -486L610 -470'
      'Q610 -388 572.5 -333.5Q535 -279 466.5 -251.5Q398 -224 303 -224Z'
      'M1006 20Q904 20 834.5 -12Q765 -44 729.5 -99.5Q694 -155 694 -227'
      'L874 -227Q874 -201 888.5 -179.5Q903 -158 932 -146'
      'Q961 -134 1006 -134Q1045 -134 1072.5 -144Q1100 -154 1114.5 -172'
      'Q1129 -190 1129 -215Q1129 -247 1102 -264.5Q1075 -282 1011 -287'
      'L964 -291Q851 -301 784 -362Q717 -423 717 -524Q717 -596 750.5 -647'
      'Q784 -698 845 -725Q906 -752 989 -752Q1079 -752 1141.5 -722'
      'Q1204 -692 1237 -637.5Q1270 -583 1270 -511L1090 -511'
      'Q1090 -535 1078 -555Q1066 -575 1043.5 -586.5Q1021 -598 989 -598'
      'Q959 -598 938.5 -588.5Q918 -579 907.5 -562Q897 -545 897 -524'
      'Q897 -496 916 -476Q935 -456 982 -452L1029 -448'
      'Q1111 -441 1174 -412.5Q1237 -384 1273 -335Q1309 -286 1309 -215'
      'Q1309 -144 1272.5 -91Q1236 -38 1168.5 -9Q1101 20 1006 20Z';

  // In the same units: the letters are 1309 wide, the smile hangs below them.
  static const _width = 1309.0;
  static const _top = -752.0;
  static const _smileY = 240.0;
  static const _smileDip = 150.0;
  static const _smileHalfWidth = 360.0;
  static const _smileStroke = 128.0;
  static const _bottom = _smileY + _smileDip + _smileStroke / 2;

  static final Path _letterPath = _parse(_letters);

  ///
  /// Paints the white band, the green circle, then the letters and the smile,
  /// scaled and centred inside the circle.
  ///
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    if (whiteBand > 0) {
      canvas.drawCircle(center, radius, Paint()..color = AppColors.white);
    }
    final circle = radius - whiteBand;
    canvas.drawCircle(center, circle, Paint()..color = AppColors.logoGreen);

    // The letters span 56% of the green circle; letters and smile together
    // sit in its middle.
    final scale = circle * 2 * 0.56 / _width;
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(scale)
      ..translate(-_width / 2, -(_top + _bottom) / 2);
    final white = Paint()..color = AppColors.white;
    canvas.drawPath(_letterPath, white);
    const mid = _width / 2;
    final smile = Path()
      ..moveTo(mid - _smileHalfWidth, _smileY)
      ..quadraticBezierTo(
        mid,
        _smileY + 2 * _smileDip,
        mid + _smileHalfWidth,
        _smileY,
      );
    canvas
      ..drawPath(
        smile,
        white
          ..style = PaintingStyle.stroke
          ..strokeWidth = _smileStroke
          ..strokeCap = StrokeCap.round,
      )
      ..restore();
  }

  ///
  /// Reads the M, L, Q and Z commands of [_letters].
  ///
  static Path _parse(String data) {
    final path = Path();
    final tokens = RegExp(r'[MLQZ]|-?[\d.]+')
        .allMatches(data)
        .map((m) => m[0]!)
        .toList();
    var i = 0;
    double next() => double.parse(tokens[i++]);
    while (i < tokens.length) {
      switch (tokens[i++]) {
        case 'M':
          path.moveTo(next(), next());
        case 'L':
          path.lineTo(next(), next());
        case 'Q':
          path.quadraticBezierTo(next(), next(), next(), next());
        case 'Z':
          path.close();
      }
    }
    return path;
  }

  ///
  /// Repaints only when the white band changed.
  ///
  @override
  bool shouldRepaint(_RsLogoPainter old) => old.whiteBand != whiteBand;
}
