import 'package:flutter/material.dart';

import '../theme.dart';

/* *****************************************
 *
 * The big rounded button at the bottom of a screen.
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

  /// Translucent violet with a violet label, for the dark clip grid.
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
        ? AppColors.violet
        : light
        ? AppColors.ink
        : AppColors.white;
    return SizedBox(
      height: small ? 52 : 64,
      width: double.infinity,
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
                    width: 2,
                  )
                : BorderSide.none,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          textStyle: AppText.button.copyWith(
            fontFamily: 'Sora',
            fontSize: small ? 17 : AppText.button.fontSize,
          ),
        ),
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
    );
  }
}

/* *****************************************
 *
 * A round button with an outline, used for close, back, settings and the
 * like.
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

  /// Translucent violet with a violet icon and no outline, for the dark
  /// clip grid.
  final bool tinted;

  ///
  /// Draws the outlined round button.
  ///
  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, size: 20),
      style: IconButton.styleFrom(
        fixedSize: const Size(44, 44),
        foregroundColor: tinted ? AppColors.violet : AppColors.ink,
        backgroundColor: tinted ? AppColors.violetTint : AppColors.white,
        side: tinted
            ? BorderSide.none
            : const BorderSide(color: AppColors.border),
        shape: const CircleBorder(),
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
