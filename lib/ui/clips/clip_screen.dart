import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../domain/clip.dart';
import '../../domain/local_date.dart';
import '../../l10n/generated/app_localizations.dart';
import '../common/buttons.dart';
import '../common/title_bar.dart';
import '../library_scope.dart';
import '../theme.dart';
import 'clip_fields.dart';

/* *****************************************
 *
 * One clip: plays it on a loop, edits its date and caption, shows which
 * movies use it, and deletes it.
 *
 */
class ClipScreen extends StatefulWidget {
  ///
  /// Creates the screen for the clip with [clipId].
  ///
  const ClipScreen({super.key, required this.clipId});

  final String clipId;

  ///
  /// Creates the state that holds the player and the edits.
  ///
  @override
  State<ClipScreen> createState() => _ClipScreenState();
}

/* *****************************************
 *
 * Plays the clip and keeps the unsaved date and caption.
 *
 */
class _ClipScreenState extends State<ClipScreen> {
  VideoPlayerController? _player;
  final _caption = TextEditingController();
  LocalDate? _date;
  bool _dirty = false;

  ///
  /// Fills the fields from the clip and starts the player.
  ///
  @override
  void initState() {
    super.initState();
    final controller = LibraryScope.read(context);
    final clip = controller.clipById(widget.clipId);
    if (clip == null) return;
    _caption.text = clip.caption;
    _date = clip.date;
    final player = VideoPlayerController.file(File(controller.videoPath(clip)));
    _player = player;
    unawaited(
      player.initialize().then((_) async {
        await player.setLooping(true);
        await player.play();
        if (mounted) setState(() {});
      }),
    );
  }

  ///
  /// Frees the player and the caption field.
  ///
  @override
  void dispose() {
    _player?.dispose();
    _caption.dispose();
    super.dispose();
  }

  ///
  /// Saves the date and caption, then closes the screen.
  ///
  Future<void> _save() async {
    final navigator = Navigator.of(context);
    await LibraryScope.read(context)
        .editClip(widget.clipId, date: _date, caption: _caption.text);
    navigator.pop();
  }

  ///
  /// Asks first, saying how many movies lose the clip, then deletes it.
  ///
  Future<void> _delete(Clip clip) async {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.read(context);
    final used = controller.moviesUsing(clip.id).length;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.deleteClipTitle),
        content: Text(
          used == 0 ? t.deleteClipBody : t.deleteClipBodyUsed(used),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(t.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(t.delete),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final navigator = Navigator.of(context);
    await _player?.pause();
    await controller.deleteClip(clip.id);
    navigator.pop();
  }

  ///
  /// Draws the player, the fields, where the clip is used, and the buttons.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.of(context);
    final clip = controller.clipById(widget.clipId);
    if (clip == null) return const Scaffold();
    final movies = controller.moviesUsing(clip.id);
    final player = _player;
    return Scaffold(
      body: Column(
        children: [
          ScreenBar(
            title: t.clipTitle,
            actions: [
              CircleIconButton(
                icon: Icons.delete_outline,
                tooltip: t.deleteClip,
                onPressed: () => _delete(clip),
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ColoredBox(
                    color: AppColors.screen,
                    child: AspectRatio(
                      aspectRatio: 4 / 3,
                      child: player != null && player.value.isInitialized
                          ? Center(
                              child: AspectRatio(
                                aspectRatio: player.value.aspectRatio,
                                child: VideoPlayer(player),
                              ),
                            )
                          : const SizedBox.expand(),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                ClipFields(
                  date: _date ?? clip.date,
                  onDate: (d) => setState(() {
                    _date = d;
                    _dirty = true;
                  }),
                  caption: _caption,
                  onCaptionChanged: (_) {
                    if (!_dirty) setState(() => _dirty = true);
                  },
                ),
                const SizedBox(height: 4),
                Text(
                  movies.isEmpty
                      ? t.usedInNothing
                      : t.usedIn(movies.map((m) => m.name).join(', ')),
                  style: AppText.small,
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: PrimaryButton(
              label: t.save,
              onPressed: _dirty ? _save : null,
            ),
          ),
        ],
      ),
    );
  }
}
