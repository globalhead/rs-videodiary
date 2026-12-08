import 'dart:io';

import 'package:flutter/material.dart';

import '../../domain/clip.dart';
import '../../l10n/generated/app_localizations.dart';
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
 * the top corner, an icon in the other for a photo, a video or a Live
 * Photo, its day along the bottom, a crossed-out speaker when
 * its sound is off. Its place in the movie, when given, is only read out
 * by VoiceOver. In select mode it shows a tick circle, filled when [selected].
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
  });

  final Clip clip;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// The clip's place in a movie, starting at 1, for VoiceOver.
  final int? number;

  /// Null outside select mode; otherwise whether the clip is chosen.
  final bool? selected;

  ///
  /// Draws the tile with its badges, and names it for screen readers.
  ///
  @override
  Widget build(BuildContext context) {
    final controller = LibraryScope.of(context);
    final day = formatDayShort(clip.date, controller.localeName);
    final seconds = formatSeconds(clip.duration, controller.localeName);
    final muted = clip.hasAudio && !clip.sound;
    final t = AppLocalizations.of(context);
    final selected = this.selected;
    final (kindIcon, kindName) = clip.live
        ? (Icons.motion_photos_on, t.clipIsLive)
        : clip.source == ClipSource.photo
        ? (Icons.photo_camera, t.clipIsPhoto)
        : (Icons.videocam, t.clipIsVideo);
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: [
        if (number != null) '$number',
        kindName,
        formatDay(clip.date, controller.localeName),
        if (clip.caption.isNotEmpty) clip.caption,
        if (muted) t.soundOff,
      ].join(', '),
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: ClipRect(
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
                right: (muted ? 18 : 0) + (selected != null ? 30 : 6),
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
              if (muted)
                Positioned(
                  right: selected != null ? 33 : 5,
                  bottom: 4,
                  child: const Icon(
                    Icons.volume_off,
                    size: 15,
                    color: AppColors.white,
                    shadows: [Shadow(blurRadius: 3)],
                  ),
                ),
              Positioned(
                top: 5,
                left: 6,
                child: Icon(
                  kindIcon,
                  size: 30,
                  // See-through white with a soft shadow, so the icon marks
                  // the tile without covering the picture.
                  color: const Color(0xB3FFFFFF),
                  shadows: const [
                    Shadow(color: Color(0x4D000000), blurRadius: 4),
                  ],
                ),
              ),
              Positioned(top: 5, right: 5, child: _Badge('${seconds}s')),
              if (selected ?? false)
                const IgnorePointer(
                  child: ColoredBox(color: Color(0x40FFFFFF)),
                ),
              if (selected != null)
                Positioned(right: 5, bottom: 5, child: _Tick(on: selected)),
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
  /// Creates the badge with [text].
  ///
  const _Badge(this.text);

  final String text;

  ///
  /// Draws the label on its rounded background.
  ///
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x8C000000),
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
 * The round tick of select mode: violet with a white tick when chosen,
 * an empty white ring otherwise.
 *
 */
class _Tick extends StatelessWidget {
  ///
  /// Creates the tick, filled when [on].
  ///
  const _Tick({required this.on});

  final bool on;

  ///
  /// Draws the circle.
  ///
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? AppColors.violet : const Color(0x33000000),
        border: Border.all(color: AppColors.white, width: 2),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 3)],
      ),
      child: on
          ? const Icon(Icons.check, size: 15, color: AppColors.white)
          : null,
    );
  }
}
