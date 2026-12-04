import 'dart:io';

import 'package:flutter/material.dart';

import '../../domain/clip.dart';
import '../library_scope.dart';
import '../theme.dart';
import 'formats.dart';

/* *****************************************
 *
 * A clip's thumbnail, filling its box like a tile in the camera roll.
 * Shows a dark box while the file loads or when it is missing.
 *
 */
class ClipThumbnail extends StatelessWidget {
  ///
  /// Creates the thumbnail for [clip].
  ///
  const ClipThumbnail({super.key, required this.clip, this.fit = BoxFit.cover});

  final Clip clip;
  final BoxFit fit;

  ///
  /// Draws the clip's thumbnail file, scaled for the tile.
  ///
  @override
  Widget build(BuildContext context) {
    final path = LibraryScope.read(context).thumbnailPath(clip);
    return ColoredBox(
      color: AppColors.ink,
      child: Image.file(
        File(path),
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        cacheWidth: 400,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const SizedBox.expand(),
      ),
    );
  }
}

/* *****************************************
 *
 * One square tile in a grid of clips: the thumbnail, the clip's length in
 * the top corner, and its day along the bottom. Optional extras: a number
 * badge for its place in a movie, a check mark when selected, and a dimmed
 * look with a label.
 *
 */
class ClipTile extends StatelessWidget {
  ///
  /// Creates the tile for [clip].
  ///
  const ClipTile({
    super.key,
    required this.clip,
    this.onTap,
    this.onLongPress,
    this.number,
    this.selected,
    this.dimLabel,
  });

  final Clip clip;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// The clip's place in a movie, starting at 1.
  final int? number;

  /// Null when the grid isn't selecting; otherwise whether this one is.
  final bool? selected;

  /// When set, the tile is dimmed and shows this label, such as "In this
  /// movie".
  final String? dimLabel;

  ///
  /// Draws the tile with its badges, and names it for screen readers.
  ///
  @override
  Widget build(BuildContext context) {
    final controller = LibraryScope.of(context);
    final day = formatDayShort(clip.date, controller.localeName);
    final seconds = (clip.duration.inMilliseconds / 1000).ceil();
    return Semantics(
      button: onTap != null,
      selected: selected ?? false,
      label: [
        if (number != null) '$number',
        formatDay(clip.date, controller.localeName),
        if (clip.caption.isNotEmpty) clip.caption,
      ].join(', '),
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipThumbnail(clip: clip),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x99000000)],
                  ),
                ),
              ),
              Positioned(
                left: 6,
                right: selected == null ? 6 : 34,
                bottom: 5,
                child: Text(
                  day,
                  style: AppText.label.copyWith(
                    color: AppColors.white,
                    fontSize: 11,
                    letterSpacing: 0.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Positioned(top: 5, right: 5, child: _Badge('${seconds}s')),
              if (number != null)
                Positioned(
                  top: 5,
                  left: 5,
                  child: _Badge('$number', dark: true),
                ),
              if (dimLabel != null)
                ColoredBox(
                  color: AppColors.white.withValues(alpha: 0.7),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Text(
                        dimLabel!,
                        textAlign: TextAlign.center,
                        style: AppText.label.copyWith(fontSize: 11),
                      ),
                    ),
                  ),
                ),
              if (selected != null)
                Positioned(
                  bottom: 5,
                  right: 5,
                  child: _Check(selected: selected!),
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
 * A small rounded label on a tile.
 *
 */
class _Badge extends StatelessWidget {
  ///
  /// Creates the badge with [text]; [dark] uses violet instead of a
  /// see-through black.
  ///
  const _Badge(this.text, {this.dark = false});

  final String text;
  final bool dark;

  ///
  /// Draws the label on its rounded background.
  ///
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? AppColors.violet : const Color(0x8C000000),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.white,
          ),
        ),
      ),
    );
  }
}

/* *****************************************
 *
 * The round check mark on a tile while choosing clips.
 *
 */
class _Check extends StatelessWidget {
  ///
  /// Creates the mark, filled when [selected].
  ///
  const _Check({required this.selected});

  final bool selected;

  ///
  /// Draws an empty ring, or a violet disc with a tick.
  ///
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? AppColors.violet : const Color(0x33000000),
        border: Border.all(color: AppColors.white, width: 2),
      ),
      child: selected
          ? const Icon(Icons.check, size: 15, color: AppColors.white)
          : null,
    );
  }
}
