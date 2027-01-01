import 'package:flutter/material.dart';

import '../theme.dart';

/* *****************************************
 *
 * The big rounded button at the bottom of a screen, with a fine outline
 * and soft depth.
 *
 */
class PrimaryButton extends StatelessWidget {
  ///
  /// Creates the button. A null [onPressed] shows it disabled.
  ///
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.dark = false,
    this.light = false,
    this.outlined = false,
    this.small = false,
    this.tinted = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Near-black instead of violet, for the second button on a screen.
  final bool dark;

  /// White with dark text instead of violet, for a second button on a
  /// dark screen.
  final bool light;

  /// A violet line about two points thick around the button.
  final bool outlined;

  /// A lower button, for rows of two.
  final bool small;

  /// Translucent violet with a white label, for the dark clip grid.
  final bool tinted;

  ///
  /// Draws the button, with the icon in front of the label when there is
  /// one.
  ///
  @override
  Widget build(BuildContext context) {
    final background = tinted
        ? AppColors.violetTint
        : light
        ? AppColors.white
        : dark
        ? AppColors.ink
        : AppColors.violet;
    final foreground = tinted
        ? AppColors.white
        : light
        ? AppColors.ink
        : AppColors.white;
    final enabled = onPressed != null;
    return SizedBox(
      height: small ? 52 : 64,
      width: double.infinity,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: const StadiumBorder(),
          shadows: enabled && !tinted ? Depth.shadows : const [],
        ),
        child: FilledButton(
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: background,
            foregroundColor: foreground,
            // A third as strong, so a translucent one fades too.
            disabledBackgroundColor: background.withValues(
              alpha: background.a * 0.35,
            ),
            disabledForegroundColor: foreground.withValues(alpha: 0.7),
            shape: StadiumBorder(
              side: outlined
                  ? BorderSide(
                      color: onPressed == null
                          ? AppColors.violet.withValues(alpha: 0.35)
                          : AppColors.violet,
                      width: 1.25,
                    )
                  : Depth.rim(light: light),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            textStyle: AppText.button.copyWith(
              fontFamily: 'Sora',
              fontSize: small ? 17 : AppText.button.fontSize,
            ),
          ).copyWith(backgroundBuilder: Depth.sheen(const StadiumBorder())),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: small ? 20 : 24),
                const SizedBox(width: 10),
              ],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          ),
        ),
      ),
    );
  }
}

/* *****************************************
 *
 * The fine outline and soft depth the app's buttons share, after the
 * controls in the iPhone's Photos app: a hairline rim, a faint sheen from
 * the top, and a wide, soft shadow with a close, darker one under it.
 *
 */
abstract final class Depth {
  /// The shadow under a raised button: wide and soft, with a close one
  /// that sets its edge off the screen.
  static const shadows = [
    BoxShadow(color: Color(0x1F15111F), blurRadius: 18, offset: Offset(0, 6)),
    BoxShadow(color: Color(0x1415111F), blurRadius: 3, offset: Offset(0, 1)),
  ];

  ///
  /// The hairline around a button: light grey around a white one, a
  /// faint light edge around a coloured one.
  ///
  static BorderSide rim({bool light = false}) => BorderSide(
    color: light ? const Color(0xFFD6D3DD) : const Color(0x33FFFFFF),
    width: 0.75,
  );

  ///
  /// Paints a faint light sheen from the top of [shape] that fades out
  /// before the bottom, which is a touch darker. Translucent, so the
  /// button's colour and its touch ripple show through.
  ///
  static ButtonLayerBuilder sheen(ShapeBorder shape) =>
      (context, states, child) => DecoratedBox(
        decoration: ShapeDecoration(
          shape: shape,
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x1FFFFFFF), Color(0x00FFFFFF), Color(0x0D000000)],
            stops: [0, 0.55, 1],
          ),
        ),
        child: child,
      );
}

/* *****************************************
 *
 * A round button with a fine outline and soft depth, used for close,
 * back, settings and the like.
 *
 */
class CircleIconButton extends StatelessWidget {
  ///
  /// Creates the button. [tooltip] is also what screen readers say.
  ///
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.tinted = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  /// Translucent violet with a white icon and no outline, for the dark
  /// clip grid.
  final bool tinted;

  ///
  /// Draws the outlined round button.
  ///
  @override
  Widget build(BuildContext context) {
    // The shadow sits right around the 44-point button; the padding keeps
    // the 48-point space a finger needs.
    return Padding(
      padding: const EdgeInsets.all(2),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: const CircleBorder(),
          shadows: tinted || onPressed == null ? const [] : Depth.shadows,
        ),
        child: IconButton(
          onPressed: onPressed,
          tooltip: tooltip,
          icon: Icon(icon, size: 20),
          style: IconButton.styleFrom(
            fixedSize: const Size(44, 44),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            foregroundColor: tinted ? AppColors.white : AppColors.ink,
            backgroundColor: tinted ? AppColors.violetTint : AppColors.white,
            side: Depth.rim(light: !tinted),
            shape: const CircleBorder(),
          ).copyWith(backgroundBuilder: Depth.sheen(const CircleBorder())),
        ),
      ),
    );
  }
}

/* *****************************************
 *
 * The small uppercase name at the top of a screen, on up to two lines.
 *
 */
class AppNameLabel extends StatelessWidget {
  ///
  /// Creates the label for [text].
  ///
  const AppNameLabel(this.text, {super.key});

  final String text;

  ///
  /// Draws the name in capitals, cut off after two lines.
  ///
  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: AppText.label,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}
