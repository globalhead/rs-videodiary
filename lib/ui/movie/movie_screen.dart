import 'package:flutter/material.dart' hide Clip;

import '../../domain/clip.dart';
import '../../domain/movie.dart';
import '../../domain/movie_rules.dart';
import '../../l10n/generated/app_localizations.dart';
import '../clips/add_clip_flow.dart';
import '../clips/clip_screen.dart';
import '../common/buttons.dart';
import '../common/formats.dart';
import '../common/title_bar.dart';
import '../library_scope.dart';
import '../theme.dart';
import 'clip_grid.dart';
import 'name_dialog.dart';
import 'preview_screen.dart';
import 'render_screen.dart';
import 'style_sheet.dart';

/* *****************************************
 *
 * One movie: its clips as tiles in playing order, ways to add, move and
 * remove clips, its settings, the preview and rendering.
 *
 */
class MovieScreen extends StatelessWidget {
  ///
  /// Creates the screen for the movie with [movieId].
  ///
  const MovieScreen({super.key, required this.movieId});

  final String movieId;

  ///
  /// Asks for a new name and saves it.
  ///
  Future<void> _rename(BuildContext context, Movie movie) async {
    final t = AppLocalizations.of(context);
    final name = await showNameDialog(
      context,
      title: t.renameMovieTitle,
      initial: movie.name,
      confirm: t.save,
    );
    if (name == null || !context.mounted) return;
    await LibraryScope.read(context).renameMovie(movie.id, name);
  }

  ///
  /// Asks first, then deletes the movie with its clips and goes back.
  ///
  Future<void> _delete(BuildContext context, Movie movie) async {
    final t = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.deleteMovieTitle),
        content: Text(t.deleteMovieBody),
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
    if (yes != true || !context.mounted) return;
    final navigator = Navigator.of(context);
    await LibraryScope.read(context).deleteMovie(movie.id);
    navigator.pop();
  }

  ///
  /// Opens the clip's own screen, to watch it and change its date and
  /// caption.
  ///
  Future<void> _openClip(BuildContext context, Clip clip) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => ClipScreen(clipId: clip.id)));

  ///
  /// The menu of a held clip, next to its [tile]: edit it, turn its sound
  /// on or off, copy it into another movie, or delete it.
  ///
  Future<void> _clipMenu(BuildContext context, Clip clip, Rect tile) async {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.read(context);
    final others = controller.moviesNewestFirst
        .where((m) => m.id != movieId)
        .toList();
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    Widget entry(IconData icon, String label, {Color? color, Widget? end}) =>
        Row(
          children: [
            Icon(icon, size: 22, color: color ?? AppColors.violet),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: AppText.body.copyWith(
                  color: color == AppColors.danger ? color : null,
                ),
              ),
            ),
            ?end,
          ],
        );
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(tile, Offset.zero & overlay.size),
      color: AppColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      constraints: const BoxConstraints(minWidth: 230),
      items: [
        PopupMenuItem(
          value: 'edit',
          child: entry(Icons.edit_outlined, t.editClip),
        ),
        PopupMenuItem(
          value: 'sound',
          enabled: clip.hasAudio,
          child: entry(
            clip.hasAudio && clip.sound ? Icons.volume_up : Icons.volume_off,
            clip.hasAudio ? t.sound : t.noSoundInClip,
            color: clip.hasAudio ? null : AppColors.muted,
            end: clip.hasAudio
                ? IgnorePointer(
                    child: Switch(
                      value: clip.sound,
                      onChanged: (_) {},
                      activeTrackColor: AppColors.violet,
                    ),
                  )
                : null,
          ),
        ),
        if (others.isNotEmpty)
          PopupMenuItem(
            value: 'copy',
            child: entry(Icons.copy_outlined, t.copyToMovie),
          ),
        PopupMenuItem(
          value: 'delete',
          child: entry(
            Icons.delete_outline,
            t.deleteClip,
            color: AppColors.danger,
          ),
        ),
      ],
    );
    if (!context.mounted) return;
    switch (choice) {
      case 'edit':
        await _openClip(context, clip);
      case 'sound':
        await controller.editClip(clip.id, sound: !clip.sound);
      case 'copy':
        await _copy(context, clip, others);
      case 'delete':
        await confirmDeleteClip(context, clip);
    }
  }

  ///
  /// Asks which of the [others] movies gets a copy of the clip, makes the
  /// copy, and says where it went.
  ///
  Future<void> _copy(
    BuildContext context,
    Clip clip,
    List<Movie> others,
  ) async {
    final t = AppLocalizations.of(context);
    final target = await showModalBottomSheet<Movie>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.6,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(t.copyToMovieTitle, style: AppText.label),
              ),
              for (final movie in others)
                ListTile(
                  leading: const Icon(
                    Icons.movie_outlined,
                    color: AppColors.violet,
                  ),
                  title: Text(movie.name, style: AppText.body),
                  onTap: () => Navigator.of(context).pop(movie),
                ),
            ],
          ),
        ),
      ),
    );
    if (target == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final copy = await LibraryScope.read(context)
        .copyClipToMovie(clip.id, target.id);
    messenger.showSnackBar(
      SnackBar(
        content: Text(copy == null ? t.copyFailed : t.copied(target.name)),
      ),
    );
  }

  ///
  /// Draws the bar, the grid of clips and the preview and render buttons.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.of(context);
    final movie = controller.movieById(movieId);
    if (movie == null) return const Scaffold();
    final clips = controller.clipsOf(movie);
    return Scaffold(
      body: Column(
        children: [
          ScreenBar(
            title: movie.name,
            onTitleTap: () => _rename(context, movie),
            actions: [
              CircleIconButton(
                icon: Icons.tune,
                tooltip: t.movieSettings,
                onPressed: () => showStyleSheet(context, movieId),
              ),
              PopupMenuButton<String>(
                tooltip: t.moreActions,
                icon: const Icon(Icons.more_horiz),
                onSelected: (v) => v == 'rename'
                    ? _rename(context, movie)
                    : _delete(context, movie),
                itemBuilder: (context) => [
                  PopupMenuItem(value: 'rename', child: Text(t.renameMovie)),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      t.deleteMovie,
                      style: const TextStyle(color: AppColors.danger),
                    ),
                  ),
                ],
              ),
            ],
          ),
          Expanded(
            child: ReorderableClipGrid(
              clips: clips,
              header: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  clips.isEmpty
                      ? t.movieEmpty
                      : '${t.movieSummary(clips.length, formatLength(totalDuration(clips)))} · ${t.dragHint}',
                  style: AppText.small,
                ),
              ),
              onReorder: (from, to) =>
                  controller.moveClipInMovie(movieId, from, to),
              onTap: (clip) => _openClip(context, clip),
              onMenu: (clip, tile) => _clipMenu(context, clip, tile),
              addTile: _AddTile(
                label: t.addClips,
                onTap: () => showAddClipSheet(context, movieId),
              ),
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Row(
              children: [
                Expanded(
                  child: PrimaryButton(
                    label: t.preview,
                    icon: Icons.play_arrow,
                    dark: true,
                    small: true,
                    onPressed: clips.isEmpty
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => PreviewScreen(movieId: movieId),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PrimaryButton(
                    label: t.render,
                    icon: Icons.movie_creation_outlined,
                    small: true,
                    onPressed: clips.isEmpty
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => RenderScreen(movieId: movieId),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/* *****************************************
 *
 * The "+" tile after the last clip.
 *
 */
class _AddTile extends StatelessWidget {
  ///
  /// Creates the tile.
  ///
  const _AddTile({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  ///
  /// Draws a lavender tile with a plus and the label.
  ///
  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: AppColors.lavender,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: const BorderSide(color: AppColors.lavenderBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.add, color: AppColors.violet, size: 32),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: AppText.label.copyWith(
                    fontSize: 11,
                    color: AppColors.violet,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
