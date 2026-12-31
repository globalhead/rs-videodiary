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
import '../common/choice_segments.dart';
import '../common/formats.dart';
import '../common/measure_size.dart';
import '../common/title_bar.dart';
import '../library_scope.dart';
import '../theme.dart';
import 'clip_grid.dart';
import 'clip_menu.dart';
import 'movie_actions.dart';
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

  /// How tall the bar floating over the top of the grid is, and the
  /// buttons floating over its bottom, once they're laid out.
  double _topBar = 0;
  double _bottomBar = 0;

  /// The shade behind the floating bars, so they read over any picture.
  static const _shade = Color(0xD91C1C1E);

  String get movieId => widget.movieId;

  ///
  /// Duplicates the movie after asking for the copy's name, and opens the
  /// copy in place of this one.
  ///
  Future<void> _duplicate(BuildContext context, Movie movie) async {
    final navigator = Navigator.of(context);
    final copy = await duplicateMovieAsking(context, movie);
    if (copy == null) return;
    final id = copy.id;
    await navigator.pushReplacement(
      MaterialPageRoute<void>(builder: (_) => MovieScreen(movieId: id)),
    );
  }

  ///
  /// Deletes the movie after asking, and goes back.
  ///
  Future<void> _delete(BuildContext context, Movie movie) async {
    final navigator = Navigator.of(context);
    if (await deleteMovieAsking(context, movie)) navigator.pop();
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
    final choice = await showClipMenu(
      context,
      clip: clip,
      videoPath: controller.videoPath(clip),
      heading: formatDay(clip.date, controller.localeName),
      groups: [
        [
          ClipMenuEntry(
            icon: Icons.edit_outlined,
            label: t.editClip,
            value: 'edit',
          ),
          ClipMenuEntry(
            icon: clip.hasAudio && clip.sound
                ? Icons.volume_up
                : Icons.volume_off,
            label: clip.hasAudio ? t.sound : t.noSoundInClip,
            value: clip.hasAudio ? 'sound' : null,
            on: clip.hasAudio ? clip.sound : null,
          ),
        ],
        [
          ClipMenuEntry(
            icon: Icons.library_add_outlined,
            label: t.postToMovie,
            value: 'post',
          ),
        ],
        [
          ClipMenuEntry(
            icon: Icons.delete_outline,
            label: t.deleteClip,
            value: 'delete',
            danger: true,
          ),
        ],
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
  /// With no other movies the sheet says so, and nothing can be sent.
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
  /// Asks whether to delete the chosen clips and, on yes, deletes them
  /// and leaves select mode. The originals in Photos are not touched.
  ///
  Future<void> _deleteSelected(BuildContext context, Set<String> ids) async {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.read(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.deleteSelectedTitle(ids.length)),
        content: Text(t.deleteSelectedBody(ids.length)),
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
    if (yes != true) return;
    // Select mode ends at once; the files go in the background.
    if (mounted) setState(() => _selected = null);
    await controller.deleteClips(ids);
  }

  ///
  /// Opens the preview or the render of the movie, or only of the chosen
  /// clips in select mode. A render first asks for the quality, starting
  /// from the movie's; the answer is for this render only.
  ///
  Future<void> _open(BuildContext context, {required bool render}) async {
    final only = _selected == null ? null : Set.of(_selected!);
    MovieQuality? quality;
    if (render) {
      final controller = LibraryScope.read(context);
      final movie = controller.movieById(movieId);
      if (movie == null) return;
      final clips = controller.clipsOf(movie, only: only);
      quality = await showModalBottomSheet<MovieQuality>(
        context: context,
        builder: (context) => _QualitySheet(
          start: effectiveQuality(movie.style, clips),
          offered: availableQualities(clips).toSet(),
        ),
      );
      if (quality == null || !context.mounted) return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => render
            ? RenderScreen(movieId: movieId, only: only, quality: quality)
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
    final grid = ReorderableClipGrid(
      clips: clips,
      selected: selected,
      onSelect: (ids) => setState(() => _selected = ids),
      // No line above the clips, except Delete and Select all
      // in select mode or a note for an empty movie.
      header: selecting
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  // Greyed out until a clip is chosen.
                  _BarTextButton(
                    label: t.delete,
                    icon: Icons.delete_outline,
                    tooltip: t.deleteSelected,
                    onPressed: selected.isEmpty
                        ? null
                        : () => _deleteSelected(context, selected),
                  ),
                  const Spacer(),
                  _BarTextButton(
                    label: allChosen ? t.deselectAll : t.selectAll,
                    onPressed: () => setState(
                      () => _selected = allChosen ? {} : Set.of(ids),
                    ),
                  ),
                ],
              ),
            )
          : clips.isEmpty
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(t.movieEmpty, style: _headerText),
            )
          : null,
      onReorder: (from, to) => controller.moveClipInMovie(movieId, from, to),
      onTap: (clip) => _openClip(context, clip),
      onMenu: (clip, tile) => _clipMenu(context, clip, tile),
      insets: EdgeInsets.only(top: _topBar, bottom: _bottomBar),
      addTile: _AddTile(
        label: t.addClips,
        onTap: () => showAddClipSheet(context, movieId),
      ),
    );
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
          // The grid fills the whole screen, like Photos; the bar and the
          // buttons float over it on a shade that fades into the tiles.
          body: Stack(
            children: [
              // Its own node for VoiceOver: with the bars over it in one
              // Stack, Flutter's semantics tripped over tiles that moved
              // under the top bar when clips were deleted.
              Positioned.fill(child: Semantics(container: true, child: grid)),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: MeasureSize(
                  onChange: (size) => setState(() => _topBar = size.height),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [_shade, Color(0x001C1C1E)],
                      ),
                    ),
                    child: ScreenBar(
                      onDark: true,
                      title: selecting
                          ? (selected.isEmpty
                                ? t.selectClips
                                : t.selectedCount(selected.length))
                          : movie.name,
                      onTitleTap: selecting
                          ? null
                          : () => renameMovieAsking(context, movie),
                      actions: selecting
                          ? [
                              _BarTextButton(
                                label: t.cancelSelecting,
                                onPressed: () =>
                                    setState(() => _selected = null),
                              ),
                            ]
                          : [
                              // Greyed out while there's nothing to select.
                              _BarTextButton(
                                label: t.select,
                                onPressed: clips.isEmpty
                                    ? null
                                    : () => setState(() => _selected = {}),
                              ),
                              CircleIconButton(
                                icon: Icons.tune,
                                tooltip: t.movieSettings,
                                onPressed: () =>
                                    showStyleSheet(context, movieId),
                                tinted: true,
                              ),
                              PopupMenuButton<String>(
                                tooltip: t.moreActions,
                                icon: const Icon(
                                  Icons.more_horiz,
                                  color: AppColors.white,
                                ),
                                onSelected: (v) => switch (v) {
                                  'rename' => renameMovieAsking(context, movie),
                                  'duplicate' => _duplicate(context, movie),
                                  _ => _delete(context, movie),
                                },
                                itemBuilder: (context) => [
                                  PopupMenuItem(
                                    value: 'rename',
                                    child: Text(t.renameMovie),
                                  ),
                                  PopupMenuItem(
                                    value: 'duplicate',
                                    child: Text(t.duplicateMovie),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text(
                                      t.deleteMovie,
                                      style: const TextStyle(
                                        color: AppColors.danger,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: MeasureSize(
                  onChange: (size) => setState(() => _bottomBar = size.height),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        stops: [0, 0.7, 1],
                        colors: [_shade, _shade, Color(0x001C1C1E)],
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      minimum: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                      // Top-aligned, so the hint under Render doesn't push the
                      // buttons out of line.
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: PrimaryButton(
                              label: t.preview,
                              icon: Icons.play_arrow,
                              tinted: true,
                              small: true,
                              onPressed: playable
                                  ? () => _open(context, render: false)
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              children: [
                                PrimaryButton(
                                  label: t.render,
                                  icon: Icons.movie_creation_outlined,
                                  tinted: true,
                                  outlined: true,
                                  small: true,
                                  onPressed: playable
                                      ? () => _open(context, render: true)
                                      : null,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  t.renderHint,
                                  textAlign: TextAlign.center,
                                  style: AppText.small.copyWith(
                                    color: AppColors.mutedOnDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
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
 * A word-labelled button, such as Select or Cancel in the bar.
 *
 */
class _BarTextButton extends StatelessWidget {
  ///
  /// Creates the button.
  ///
  const _BarTextButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.tooltip,
  });

  final String label;

  /// Shown before the label when given.
  final IconData? icon;

  /// Said by screen readers and shown on a long press, when the label
  /// alone isn't enough.
  final String? tooltip;

  /// Null greys the button out.
  final VoidCallback? onPressed;

  ///
  /// Draws the label on a translucent violet pill.
  ///
  @override
  Widget build(BuildContext context) {
    final style = TextButton.styleFrom(
      foregroundColor: AppColors.white,
      disabledForegroundColor: AppColors.white.withValues(alpha: 0.4),
      backgroundColor: AppColors.violetTint,
      shape: const StadiumBorder(),
      minimumSize: const Size(0, 40),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      textStyle: AppText.smallStrong,
    );
    final button = icon == null
        ? TextButton(onPressed: onPressed, style: style, child: Text(label))
        : TextButton.icon(
            onPressed: onPressed,
            style: style,
            icon: Icon(icon, size: 18),
            label: Text(label),
          );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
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
  /// Draws a translucent violet tile with a plus and the label.
  ///
  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: AppColors.violetTint,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.add, color: AppColors.white, size: 32),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: AppText.label.copyWith(
                    fontSize: 11,
                    color: AppColors.white,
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
                  if (widget.movies.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Text(t.noOtherMovies, style: AppText.small),
                    ),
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

/* *****************************************
 *
 * Asks for the quality just before a render: 720p, 1080p, or 4K when a
 * clip is 4K. It starts at [start] and changes nothing in the movie.
 *
 */
class _QualitySheet extends StatefulWidget {
  ///
  /// Creates the sheet starting at [start], with [offered] enabled.
  ///
  const _QualitySheet({required this.start, required this.offered});

  final MovieQuality start;
  final Set<MovieQuality> offered;

  ///
  /// Creates the state that keeps the choice.
  ///
  @override
  State<_QualitySheet> createState() => _QualitySheetState();
}

/* *****************************************
 *
 * The quality chosen so far.
 *
 */
class _QualitySheetState extends State<_QualitySheet> {
  late MovieQuality _quality = widget.start;

  ///
  /// Draws the title, the choices and the Render button.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.renderQualityTitle, style: AppText.label),
            const SizedBox(height: 12),
            ChoiceSegments<MovieQuality>(
              value: _quality,
              options: const {
                MovieQuality.hd720: '720p',
                MovieQuality.hd1080: '1080p',
                MovieQuality.uhd4K: '4K',
              },
              enabled: widget.offered,
              onChanged: (v) => setState(() => _quality = v),
            ),
            if (!widget.offered.contains(MovieQuality.uhd4K))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(t.only4K, style: AppText.small),
              ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: t.render,
              icon: Icons.movie_creation_outlined,
              small: true,
              onPressed: () => Navigator.of(context).pop(_quality),
            ),
          ],
        ),
      ),
    );
  }
}
