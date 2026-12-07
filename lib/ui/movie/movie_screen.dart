import 'dart:async';

import 'package:flutter/material.dart' hide Clip;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import '../../domain/clip.dart';
import '../../domain/movie.dart';
import '../../domain/movie_rules.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/library_controller.dart';
import '../clips/add_clip_flow.dart';
import '../clips/clip_screen.dart';
import '../clips/cut_screen.dart';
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
class MovieScreen extends StatefulWidget {
  ///
  /// Creates the screen for the movie with [movieId].
  ///
  const MovieScreen({super.key, required this.movieId});

  final String movieId;

  ///
  /// Creates the state that holds the clips chosen in select mode.
  ///
  @override
  State<MovieScreen> createState() => _MovieScreenState();
}

/* *****************************************
 *
 * Holds select mode: null when off, otherwise the clips chosen to preview
 * and render, the way photos are selected in Photos.
 *
 */
class _MovieScreenState extends State<MovieScreen> {
  /// The line above the grid, light on the dark background.
  static final _headerText = AppText.small.copyWith(
    color: AppColors.mutedOnDark,
  );

  Set<String>? _selected;

  String get movieId => widget.movieId;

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
  /// Opens the clip in the editor, once its original is copied in again
  /// (or its base is found), with a note while that takes.
  ///
  Future<void> _editClip(BuildContext context, Clip clip) async {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.read(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PopScope(
          canPop: false,
          child: AlertDialog(
            content: Row(
              children: [
                const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
                const SizedBox(width: 16),
                Expanded(child: Text(t.gettingOriginal, style: AppText.body)),
              ],
            ),
          ),
        ),
      ),
    );
    EditSource? source;
    try {
      final dir = await controller.folders.freshTemp('edit');
      source = await controller.editSourceFor(clip, tempDir: dir.path);
    } on Object {
      source = null;
    }
    navigator.pop();
    if (source == null) {
      messenger.showSnackBar(SnackBar(content: Text(t.editFailed)));
      return;
    }
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) =>
            CutScreen.edit(clip: clip, source: source!, movieId: movieId),
      ),
    );
  }

  ///
  /// The menu of a held clip, next to its [tile]: edit it, turn its sound
  /// on or off, post copies of it to other movies, or delete it.
  ///
  Future<void> _clipMenu(BuildContext context, Clip clip, Rect tile) async {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.read(context);
    final others = controller.moviesRecentFirst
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
            value: 'post',
            child: entry(Icons.library_add_outlined, t.postToMovie),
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
        await _editClip(context, clip);
      case 'sound':
        await controller.editClip(clip.id, sound: !clip.sound);
      case 'post':
        await _post(context, clip, others);
      case 'delete':
        await confirmDeleteClip(context, clip);
    }
  }

  ///
  /// Lets the user tick the [others] movies, last worked on first, that
  /// get a copy of the clip, posts it to them, and says where it went.
  ///
  Future<void> _post(
    BuildContext context,
    Clip clip,
    List<Movie> others,
  ) async {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final chosen = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _PostSheet(movies: others),
    );
    if (chosen == null || chosen.isEmpty || !context.mounted) return;
    final ordered = [
      for (final m in others)
        if (chosen.contains(m.id)) m.id,
    ];
    final posted = await controller.postClipToMovies(clip.id, ordered);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          posted.isEmpty
              ? t.postFailed
              : posted.length == 1
              ? t.postedTo(posted.single.name)
              : t.postedToCount(posted.length),
        ),
      ),
    );
  }

  ///
  /// Opens the preview or the render of the movie, or only of the chosen
  /// clips in select mode.
  ///
  void _open(BuildContext context, {required bool render}) {
    final only = _selected == null ? null : Set.of(_selected!);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => render
            ? RenderScreen(movieId: movieId, only: only)
            : PreviewScreen(movieId: movieId, only: only),
      ),
    );
  }

  ///
  /// Draws the bar, the grid of clips and the preview and render buttons.
  /// In select mode the bar offers cancel, the grid select all, and
  /// preview and render use only the chosen clips.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.of(context);
    final movie = controller.movieById(movieId);
    if (movie == null) return const Scaffold();
    final clips = controller.clipsOf(movie);
    final ids = {for (final c in clips) c.id};
    final selected = _selected?.intersection(ids);
    final selecting = selected != null;
    final allChosen = selecting && selected.length == clips.length;
    final playable = selecting ? selected.isNotEmpty : clips.isNotEmpty;
    return PopScope(
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _selected = null);
      },
      // Light clock and battery on the dark background.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: AppColors.gridBackground,
          body: Column(
            children: [
              ScreenBar(
                onDark: true,
                title: selecting
                    ? (selected.isEmpty
                          ? t.selectClips
                          : t.selectedCount(selected.length))
                    : movie.name,
                onTitleTap: selecting ? null : () => _rename(context, movie),
                actions: selecting
                    ? [
                        _BarTextButton(
                          label: t.cancel,
                          onPressed: () => setState(() => _selected = null),
                        ),
                      ]
                    : [
                        if (clips.isNotEmpty)
                          _BarTextButton(
                            label: t.select,
                            onPressed: () => setState(() => _selected = {}),
                          ),
                        CircleIconButton(
                          icon: Icons.tune,
                          tooltip: t.movieSettings,
                          onPressed: () => showStyleSheet(context, movieId),
                        ),
                        PopupMenuButton<String>(
                          tooltip: t.moreActions,
                          icon: const Icon(
                            Icons.more_horiz,
                            color: AppColors.white,
                          ),
                          onSelected: (v) => v == 'rename'
                              ? _rename(context, movie)
                              : _delete(context, movie),
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'rename',
                              child: Text(t.renameMovie),
                            ),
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
                  selected: selected,
                  onSelect: (ids) => setState(() => _selected = ids),
                  header: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: selecting
                        ? Row(
                            children: [
                              Expanded(
                                child: Text(t.selectHint, style: _headerText),
                              ),
                              const SizedBox(width: 8),
                              _BarTextButton(
                                label: allChosen ? t.deselectAll : t.selectAll,
                                onPressed: () => setState(
                                  () =>
                                      _selected = allChosen ? {} : Set.of(ids),
                                ),
                              ),
                            ],
                          )
                        : Text(
                            clips.isEmpty
                                ? t.movieEmpty
                                : '${t.movieSummary(clips.length, formatLength(totalDuration(clips)))} · ${t.dragHint}',
                            style: _headerText,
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
                        light: true,
                        small: true,
                        onPressed: playable
                            ? () => _open(context, render: false)
                            : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PrimaryButton(
                        label: t.render,
                        icon: Icons.movie_creation_outlined,
                        small: true,
                        onPressed: playable
                            ? () => _open(context, render: true)
                            : null,
                      ),
                    ),
                  ],
                ),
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
 * A word-labelled button, such as Select or Cancel in the bar.
 *
 */
class _BarTextButton extends StatelessWidget {
  ///
  /// Creates the button.
  ///
  const _BarTextButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  ///
  /// Draws the label on a soft violet pill.
  ///
  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.violet,
        backgroundColor: AppColors.lavender,
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        textStyle: AppText.smallStrong,
      ),
      child: Text(label),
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
        child: InkWell(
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

/* *****************************************
 *
 * The list of other movies, last worked on first, to tick the ones a
 * clip is posted to, with a button that posts it.
 *
 */
class _PostSheet extends StatefulWidget {
  ///
  /// Creates the sheet for [movies].
  ///
  const _PostSheet({required this.movies});

  final List<Movie> movies;

  ///
  /// Creates the state that holds the ticked movies.
  ///
  @override
  State<_PostSheet> createState() => _PostSheetState();
}

/* *****************************************
 *
 * Keeps which movies are ticked and closes with them.
 *
 */
class _PostSheetState extends State<_PostSheet> {
  final _chosen = <String>{};

  ///
  /// Draws the title, a tick box per movie and the post button.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 20, 28, 8),
              child: Text(t.postToMovieTitle, style: AppText.label),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final movie in widget.movies)
                    CheckboxListTile(
                      value: _chosen.contains(movie.id),
                      onChanged: (on) => setState(() {
                        if (on ?? false) {
                          _chosen.add(movie.id);
                        } else {
                          _chosen.remove(movie.id);
                        }
                      }),
                      activeColor: AppColors.violet,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(movie.name, style: AppText.body),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: PrimaryButton(
                label: t.postCount(_chosen.length),
                icon: Icons.library_add_outlined,
                small: true,
                onPressed: _chosen.isEmpty
                    ? null
                    : () => Navigator.of(context).pop(Set.of(_chosen)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
