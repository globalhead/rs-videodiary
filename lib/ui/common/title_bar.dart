import 'package:flutter/material.dart';

import '../theme.dart';
import 'buttons.dart';
import 'rs_logo.dart';

/* *****************************************
 *
 * The green bar at the top of the home screen: the logo, the app name on
 * up to two lines, and an optional button on the right.
 *
 * It runs to the screen's edges and under the status bar.
 *
 */
class AppTitleBar extends StatelessWidget {
  ///
  /// Creates the bar with [title] and an optional [action] button.
  ///
  const AppTitleBar({super.key, required this.title, this.action});

  final String title;
  final Widget? action;

  ///
  /// Draws the bar, reaching up under the status bar.
  ///
  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.logoGreen,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 12, 28, 12),
          child: Row(
            children: [
              // A white band keeps the green logo apart from the green bar.
              const RsLogo(size: 48, whiteBand: 3),
              const SizedBox(width: 12),
              Expanded(child: AppNameLabel(title)),
              if (action != null) ...[const SizedBox(width: 12), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/* *****************************************
 *
 * The plain bar at the top of every other screen: a back button, a title,
 * and up to two buttons on the right.
 *
 */
class ScreenBar extends StatelessWidget {
  ///
  /// Creates the bar with [title] and optional [actions].
  ///
  const ScreenBar({
    super.key,
    required this.title,
    this.actions = const [],
    this.closeIcon = Icons.arrow_back,
    this.onTitleTap,
    this.onDark = false,
  });

  final String title;
  final List<Widget> actions;
  final IconData closeIcon;

  /// Makes the title tappable, for renaming.
  final VoidCallback? onTitleTap;

  /// Whether the bar sits on a dark background, so the title is white.
  final bool onDark;

  ///
  /// Draws the back button, the title in the middle and the actions.
  ///
  @override
  Widget build(BuildContext context) {
    final back = MaterialLocalizations.of(context).backButtonTooltip;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          children: [
            CircleIconButton(
              icon: closeIcon,
              tooltip: back,
              onPressed: () => Navigator.of(context).maybePop(),
              tinted: onDark,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: onTitleTap,
                behavior: HitTestBehavior.opaque,
                child: Text(
                  title,
                  style: AppText.title.copyWith(
                    fontSize: 18,
                    color: onDark ? AppColors.white : null,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            for (final a in actions) ...[const SizedBox(width: 8), a],
          ],
        ),
      ),
    );
  }
}
