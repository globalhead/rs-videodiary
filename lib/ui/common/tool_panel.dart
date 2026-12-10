import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme.dart';
import 'buttons.dart';

/* *****************************************
 *
 * One tool in a row of tools under a picture: a rounded square with an
 * icon, or with [value] such as a length, and its name under it. Violet
 * when it has changed something; greyed out when [onTap] is null. On a
 * dark screen ([onDark]) the name is white and the square translucent.
 *
 */
class ToolTab extends StatelessWidget {
  ///
  /// Creates the tool button.
  ///
  const ToolTab({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.value,
    this.changed = false,
    this.onDark = false,
  });

  final String label;
  final IconData? icon;
  final String? value;
  final bool changed;
  final VoidCallback? onTap;
  final bool onDark;

  ///
  /// Draws the square and the name.
  ///
  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final colour = !enabled
        ? (onDark ? AppColors.mutedOnDark : AppColors.muted).withValues(
            alpha: 0.45,
          )
        : changed || onDark
        ? AppColors.white
        : AppColors.violet;
    final square = changed && enabled
        ? AppColors.violet
        : onDark
        ? AppColors.violetTint
        : AppColors.lavender;
    final name = onDark
        ? (enabled ? AppColors.white : AppColors.mutedOnDark)
        : (enabled ? AppColors.ink : AppColors.muted);
    return Semantics(
      button: true,
      enabled: enabled,
      label: value == null ? label : '$label, $value',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 78,
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: square,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: value != null
                    ? Text(
                        value!,
                        maxLines: 1,
                        style: AppText.smallStrong.copyWith(
                          color: colour,
                          fontSize: 15,
                        ),
                      )
                    : Icon(icon, color: colour, size: 24),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.small.copyWith(color: name, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/* *****************************************
 *
 * An open tool's controls in a light grey card at the bottom, at most
 * [maxHeight] tall, with Cancel on the left, the [title] in the middle
 * and Done on the right.
 *
 */
class ToolCard extends StatelessWidget {
  ///
  /// Creates the card around [child].
  ///
  const ToolCard({
    super.key,
    required this.title,
    required this.maxHeight,
    required this.onCancel,
    required this.onDone,
    required this.child,
  });

  final String title;
  final double maxHeight;
  final VoidCallback onCancel;
  final VoidCallback onDone;
  final Widget child;

  ///
  /// Draws the card with its buttons above the scrolling controls.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 16)],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  CircleIconButton(
                    icon: Icons.close,
                    tooltip: t.cancel,
                    onPressed: onCancel,
                  ),
                  Expanded(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppText.title,
                    ),
                  ),
                  IconButton.filled(
                    onPressed: onDone,
                    tooltip: t.done,
                    icon: const Icon(Icons.check, size: 22),
                    style: IconButton.styleFrom(
                      fixedSize: const Size(44, 44),
                      backgroundColor: AppColors.violet,
                      foregroundColor: AppColors.white,
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/* *****************************************
 *
 * Slides an open tool's card up over the row of tools, and back down
 * when it's closed. [child] needs a key that changes with the tool.
 *
 */
class ToolSwitcher extends StatelessWidget {
  ///
  /// Creates the switcher showing [child].
  ///
  const ToolSwitcher({super.key, required this.child});

  final Widget child;

  ///
  /// Runs the slide and fade.
  ///
  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => ClipRect(
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(animation),
          child: FadeTransition(opacity: animation, child: child),
        ),
      ),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.bottomCenter,
        children: [...previous, ?current],
      ),
      child: child,
    );
  }
}
