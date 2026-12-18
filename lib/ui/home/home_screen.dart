import 'package:flutter/material.dart';

import '../../domain/movie.dart';
import '../../domain/movie_rules.dart';
import '../../l10n/generated/app_localizations.dart';
import '../common/buttons.dart';
import '../common/clip_tile.dart';
import '../common/formats.dart';
import '../common/title_bar.dart';
import '../library_scope.dart';
import '../movie/movie_actions.dart';
import '../movie/movie_screen.dart';
import '../movie/name_dialog.dart';
import '../movie/style_sheet.dart';
import '../settings/settings_screen.dart';
import '../theme.dart';

/* *****************************************
 *
 * The first screen: the movies, newest first until the user drags them
 * into another order, and a button to start a new one.
 *
 */
class HomeScreen extends StatelessWidget {
  ///
  /// Creates the home screen.
  ///
  const HomeScreen({super.key});

  ///
  /// Asks for a name, makes the movie and opens it.
  ///
  Future<void> _newMovie(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.read(context);
    final name = await showNameDialog(
      context,
      title: t.nameMovieTitle,
      initial: t.defaultMovieName(controller.moviesNewestFirst.length + 1),
      confirm: t.create,
    );
    if (name == null || !context.mounted) return;
    final movie = await controller.createMovie(name);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => MovieScreen(movieId: movie.id)),
    );
  }

  ///
  /// Draws the title bar, the list of movies or a note, and the button.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final movies = LibraryScope.of(context).moviesNewestFirst;
    return Scaffold(
      body: Column(
        children: [
          AppTitleBar(
            title: t.appName,
            action: IconButton(
              tooltip: t.appSettings,
              icon: const Icon(Icons.settings_outlined, color: AppColors.white),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              ),
            ),
          ),
          Expanded(
            child: movies.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        t.moviesEmpty,
                        textAlign: TextAlign.center,
                        style: AppText.small,
                      ),
                    ),
                  )
                // Touching and holding a movie lifts it, to drag it to
                // another place in the list.
                : ReorderableListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
                    itemCount: movies.length,
                    proxyDecorator: (child, _, _) => Material(
                      color: Colors.transparent,
                      elevation: 8,
                      shadowColor: AppColors.ink.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(18),
                      child: child,
                    ),
                    onReorderItem: (from, to) =>
                        LibraryScope.read(context).moveMovie(from, to),
                    itemBuilder: (context, i) => Padding(
                      key: ValueKey(movies[i].id),
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _MovieCard(movie: movies[i]),
                    ),
                  ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: PrimaryButton(
              label: t.newMovie,
              icon: Icons.add,
              onPressed: () => _newMovie(context),
            ),
          ),
        ],
      ),
    );
  }
}

/* *****************************************
 *
 * One movie in the list: its cover clip (or the first) as a 16:9 picture,
 * or its name written large while it has no clips; then, in the lower
 * left, a menu with the movie's settings, rename, duplicate and delete,
 * and its name and how many clips and seconds it has.
 *
 */
class _MovieCard extends StatelessWidget {
  ///
  /// Creates the card for [movie].
  ///
  const _MovieCard({required this.movie});

  final Movie movie;

  ///
  /// Draws the card; tapping it opens the movie.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final clips = LibraryScope.of(context).clipsOf(movie);
    final cover = coverClip(movie, clips);
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MovieScreen(movieId: movie.id),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: cover == null
                  ? ColoredBox(
                      color: AppColors.lavender,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: ExcludeSemantics(
                            child: Text(
                              movie.name,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.title.copyWith(
                                fontSize: 28,
                                color: AppColors.violet,
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                  : ClipThumbnail(clip: cover),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 16, 10),
              child: Row(
                children: [
                  _MovieMenu(movie: movie),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          movie.name,
                          style: AppText.title.copyWith(fontSize: 18),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          t.movieSummary(
                            clips.length,
                            formatLength(totalDuration(clips)),
                          ),
                          style: AppText.small,
                        ),
                      ],
                    ),
                  ),
                ],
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
 * The three dots on a movie's card, with the movie's settings, rename,
 * duplicate and delete. The copy stays on the home screen, at the top.
 *
 */
class _MovieMenu extends StatelessWidget {
  ///
  /// Creates the menu for [movie].
  ///
  const _MovieMenu({required this.movie});

  final Movie movie;

  ///
  /// Draws the button and, when tapped, the menu.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return PopupMenuButton<String>(
      tooltip: t.moreActions,
      icon: const Icon(Icons.more_horiz, color: AppColors.muted),
      onSelected: (v) => switch (v) {
        'settings' => showStyleSheet(context, movie.id),
        'rename' => renameMovieAsking(context, movie),
        'duplicate' => duplicateMovieAsking(context, movie),
        _ => deleteMovieAsking(context, movie),
      },
      itemBuilder: (context) => [
        PopupMenuItem(value: 'settings', child: Text(t.movieSettings)),
        PopupMenuItem(value: 'rename', child: Text(t.renameMovie)),
        PopupMenuItem(value: 'duplicate', child: Text(t.duplicateMovie)),
        PopupMenuItem(
          value: 'delete',
          child: Text(
            t.deleteMovie,
            style: const TextStyle(color: AppColors.danger),
          ),
        ),
      ],
    );
  }
}
