import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../domain/clip_look.dart';
import '../../domain/tone.dart';

/* *****************************************
 *
 * [child] with [look]'s light and colour changes, as the saved clip will
 * have them. On the phone the sums run in shaders/look.frag; where that
 * can't run (in tests), a colour matrix does brightness, contrast and
 * saturation, which is close enough to see.
 *
 */
class ToneFiltered extends StatefulWidget {
  ///
  /// Creates the filter over [child].
  ///
  const ToneFiltered({super.key, required this.look, required this.child});

  final ClipLook look;
  final Widget child;

  ///
  /// Creates the state that waits for the shader.
  ///
  @override
  State<ToneFiltered> createState() => _ToneFilteredState();
}

/* *****************************************
 *
 * Loads the shader once for the whole app and uses it when it's ready.
 *
 */
class _ToneFilteredState extends State<ToneFiltered> {
  /// The shader, loaded the first time any picture needs it.
  static Future<ui.FragmentProgram?>? _loading;
  static ui.FragmentProgram? _program;

  ///
  /// Starts loading the shader when the phone can run it.
  ///
  @override
  void initState() {
    super.initState();
    if (_program == null && ui.ImageFilter.isShaderFilterSupported) {
      _loading ??= ui.FragmentProgram.fromAsset('shaders/look.frag')
          .then<ui.FragmentProgram?>((p) => p, onError: (_) => null);
      _loading!.then((program) {
        _program = program;
        if (mounted && program != null) setState(() {});
      });
    }
  }

  ///
  /// The child filtered by the shader, or by the matrix until it's there.
  ///
  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    if (!look.hasTone) return widget.child;
    final program = _program;
    if (program != null) {
      // The engine fills the size (floats 0 and 1) and the picture.
      final shader = program.fragmentShader()
        ..setFloat(2, look.colourShift)
        ..setFloat(3, look.brilliance)
        ..setFloat(4, look.contrast)
        ..setFloat(5, look.saturation)
        ..setFloat(6, look.vibrance);
      return ImageFiltered(
        imageFilter: ui.ImageFilter.shader(shader),
        child: widget.child,
      );
    }
    return ColorFiltered(
      colorFilter: ColorFilter.matrix(toneMatrix(look)),
      child: widget.child,
    );
  }
}

///
/// A colour matrix for [look]'s brightness, contrast and saturation, the
/// same sums as [Tone.apply] without brilliance and vibrance.
///
List<double> toneMatrix(ClipLook look) {
  final shift = look.colourShift * 255;
  final spread = math.max(0.0, 1 + look.contrast * 0.8);
  final strength = math.max(0.0, 1 + look.saturation);
  const luma = [Tone.lumaRed, Tone.lumaGreen, Tone.lumaBlue];
  // Each output colour: a mix of the inputs, then the same offset.
  final offset = (shift - 127.5) * spread + 127.5;
  final out = <double>[];
  for (var row = 0; row < 3; row++) {
    for (var col = 0; col < 3; col++) {
      final mix = (1 - strength) * luma[col] + (row == col ? strength : 0);
      out.add(mix * spread);
    }
    // Saturation keeps grey, so the offset passes through unchanged.
    out
      ..add(0)
      ..add(offset);
  }
  out.addAll([0, 0, 0, 1, 0]);
  return out;
}

/* *****************************************
 *
 * The vignette over a frame: clear in the middle, darkening towards the
 * corners as [Tone.vignetteAt] says, as the saved clip will have it.
 *
 */
class Vignette extends StatelessWidget {
  ///
  /// Creates the darkening at [amount] (0 to 1) over [child].
  ///
  const Vignette({super.key, required this.amount, required this.child});

  final double amount;
  final Widget child;

  ///
  /// Lays a round shading over the child, reaching its corners.
  ///
  @override
  Widget build(BuildContext context) {
    if (amount == 0) return child;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final height = box.maxHeight;
        final shortest = math.max(1.0, math.min(width, height));
        final halfDiagonal = math.sqrt(width * width + height * height) / 2;
        return Stack(
          fit: StackFit.expand,
          children: [
            child,
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    // A share of the shortest side, so this reaches the
                    // corners.
                    radius: halfDiagonal / shortest,
                    colors: [
                      Colors.black.withValues(alpha: 0),
                      Colors.black.withValues(
                        alpha: Tone.vignetteAt(amount, Tone.vignetteOuter),
                      ),
                    ],
                    stops: const [Tone.vignetteInner, Tone.vignetteOuter],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
