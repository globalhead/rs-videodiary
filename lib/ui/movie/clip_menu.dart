import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart' hide Clip;
import 'package:video_player/video_player.dart';

import '../../domain/clip.dart';
import '../common/clip_tile.dart';
import '../theme.dart';

/* *****************************************
 *
 * One choice in the clip menu.
 *
 */
class ClipMenuEntry {
  ///
  /// Creates the entry. A null [value] shows it greyed out.
  ///
  const ClipMenuEntry({
    required this.icon,
    required this.label,
    required this.value,
    this.danger = false,
    this.on,
  });

  final IconData icon;
  final String label;

  /// What [showClipMenu] returns when it's chosen; null when it can't be.
  final String? value;

  /// Red, for deleting.
  final bool danger;

  /// Shows a switch in this state at the end, for on/off choices.
  final bool? on;
}

///
/// Shows the clip's menu the way Photos does: everything behind blurred,
/// the clip playing in a rounded card, and under it a dark menu headed by
/// [heading]. The clip plays with its own sound setting, also when the
/// phone is on silent. Returns the chosen entry's value, or null when the
/// menu is closed by tapping outside it or by [closeClipMenu].
///
/// It's shown above the screen rather than as a screen of its own, so a
/// finger still down from the hold that opened it keeps going to the
/// grid: moving it can still drag the clip.
///
Future<String?> showClipMenu(
  BuildContext context, {
  required Clip clip,
  required String videoPath,
  required String heading,
  required List<List<ClipMenuEntry>> groups,
}) {
  closeClipMenu();
  final done = Completer<String?>();
  late final OverlayEntry entry;
  void close(String? value) {
    if (done.isCompleted) return;
    if (identical(_shown, close)) _shown = null;
    entry.remove();
    done.complete(value);
  }

  entry = OverlayEntry(
    builder: (_) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.scale(scale: 0.96 + 0.04 * t, child: child),
      ),
      // Like a dialog, screen readers only reach the menu.
      child: BlockSemantics(
        child: _ClipMenu(
          clip: clip,
          videoPath: videoPath,
          heading: heading,
          groups: groups,
          onClose: close,
        ),
      ),
    ),
  );
  _shown = close;
  Overlay.of(context, rootOverlay: true).insert(entry);
  return done.future;
}

/// Closes the menu that's showing, if any.
void Function(String?)? _shown;

///
/// Closes the clip menu that's showing, if any, as if nothing was chosen.
///
void closeClipMenu() => _shown?.call(null);

/* *****************************************
 *
 * The blurred backdrop, the playing clip and the menu.
 *
 */
class _ClipMenu extends StatefulWidget {
  ///
  /// Creates the menu for [clip].
  ///
  const _ClipMenu({
    required this.clip,
    required this.videoPath,
    required this.heading,
    required this.groups,
    required this.onClose,
  });

  final Clip clip;
  final String videoPath;
  final String heading;
  final List<List<ClipMenuEntry>> groups;

  /// Closes the menu with the chosen value, or null for none.
  final ValueChanged<String?> onClose;

  ///
  /// Creates the state that holds the player.
  ///
  @override
  State<_ClipMenu> createState() => _ClipMenuState();
}

/* *****************************************
 *
 * Plays the clip on a loop while the menu is open.
 *
 */
class _ClipMenuState extends State<_ClipMenu> {
  /// The menu's own colours, dark like Photos' menus.
  static const _menuColour = Color(0xCC2C2C2E);
  static const _quiet = Color(0xFF98989F);
  static const _red = Color(0xFFFF453A);

  VideoPlayerController? _player;

  ///
  /// Starts loading the clip.
  ///
  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  ///
  /// Loads the clip and plays it on a loop, at the clip's sound setting.
  /// A clip that can't be played just shows its thumbnail.
  ///
  Future<void> _start() async {
    final file = File(widget.videoPath);
    if (!file.existsSync()) return;
    final player = VideoPlayerController.file(file);
    try {
      await player.initialize();
      await player.setLooping(true);
      await player.setVolume(widget.clip.sound ? 1 : 0);
      await player.play();
    } on Object {
      await player.dispose();
      return;
    }
    if (!mounted) {
      await player.dispose();
      return;
    }
    setState(() => _player = player);
  }

  ///
  /// Stops and frees the player.
  ///
  @override
  void dispose() {
    unawaited(_player?.dispose());
    super.dispose();
  }

  ///
  /// Draws the backdrop, the card and the menu, centred on the screen.
  ///
  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final clip = widget.clip;
    final aspect = clip.width > 0 && clip.height > 0
        ? clip.width / clip.height
        : 16 / 9;
    final player = _player;
    return Stack(
      children: [
        // Tapping anywhere outside the menu closes it.
        Positioned.fill(
          child: GestureDetector(
            onTap: () => widget.onClose(null),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: const ColoredBox(color: Color(0x59000000)),
            ),
          ),
        ),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: screen.width - 32,
                      maxHeight: screen.height * 0.42,
                    ),
                    child: AspectRatio(
                      aspectRatio: aspect,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipThumbnail(clip: clip),
                            if (player != null) VideoPlayer(player),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: 270,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                        child: ColoredBox(
                          color: _menuColour,
                          child: _entries(context),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  ///
  /// The heading and the groups of entries, with thin lines between.
  ///
  Widget _entries(BuildContext context) {
    const line = Divider(
      height: 1,
      thickness: 0.5,
      indent: 16,
      endIndent: 16,
      color: Color(0x33FFFFFF),
    );
    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
            child: Text(
              widget.heading,
              style: AppText.small.copyWith(color: _quiet, fontSize: 14),
            ),
          ),
          for (final group in widget.groups) ...[
            line,
            for (final entry in group) _row(context, entry),
          ],
        ],
      ),
    );
  }

  ///
  /// One entry: its icon, its label and, for on/off entries, a switch.
  ///
  Widget _row(BuildContext context, ClipMenuEntry entry) {
    final enabled = entry.value != null;
    final colour = !enabled
        ? _quiet
        : entry.danger
        ? _red
        : AppColors.white;
    final on = entry.on;
    return InkWell(
      onTap: enabled ? () => widget.onClose(entry.value) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        child: Row(
          children: [
            Icon(entry.icon, size: 22, color: colour),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                entry.label,
                style: AppText.body.copyWith(color: colour, fontSize: 17),
              ),
            ),
            if (on != null)
              IgnorePointer(
                child: SizedBox(
                  height: 24,
                  child: FittedBox(
                    child: Switch(
                      value: on,
                      onChanged: (_) {},
                      activeTrackColor: AppColors.violet,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
