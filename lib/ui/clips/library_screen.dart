import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../common/buttons.dart';
import '../common/clip_tile.dart';
import '../common/title_bar.dart';
import '../library_scope.dart';
import '../theme.dart';
import 'add_clip_flow.dart';
import 'clip_screen.dart';

/* *****************************************
 *
 * Every clip, newest date first, as a grid of tiles.
 *
 * On its own it adds new clips and opens a clip to edit it. Opened for a
 * movie ([selectForMovieId]), it lets the user tick clips and adds them to
 * that movie.
 *
 */
class LibraryScreen extends StatefulWidget {
  ///
  /// Creates the screen, in choosing mode when [selectForMovieId] is set.
  ///
  const LibraryScreen({super.key, this.selectForMovieId});

  final String? selectForMovieId;

  ///
  /// Creates the state that remembers the ticked clips.
  ///
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

/* *****************************************
 *
 * Holds the ticked clips while choosing.
 *
 */
class _LibraryScreenState extends State<LibraryScreen> {
  final _selected = <String>{};

  bool get _choosing => widget.selectForMovieId != null;

  ///
  /// Adds the ticked clips to the movie and closes the screen.
  ///
  Future<void> _addSelected() async {
    final controller = LibraryScope.read(context);
    final navigator = Navigator.of(context);
    await controller.addClipsToMovie(widget.selectForMovieId!, _selected);
    navigator.pop();
  }

  ///
  /// Draws the grid, or a note when there are no clips, and the buttons
  /// at the bottom.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.of(context);
    final clips = controller.clipsNewestFirst;
    final movie = _choosing
        ? controller.movieById(widget.selectForMovieId!)
        : null;
    return Scaffold(
      body: Column(
        children: [
          ScreenBar(
            title: _choosing ? t.addClips : t.clipsTitle,
            closeIcon: _choosing ? Icons.close : Icons.arrow_back,
          ),
          Expanded(
            child: clips.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        t.clipsEmpty,
                        textAlign: TextAlign.center,
                        style: AppText.small,
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 4,
                        ),
                    itemCount: clips.length,
                    itemBuilder: (context, i) {
                      final clip = clips[i];
                      final inMovie = movie?.clipIds.contains(clip.id) ?? false;
                      if (!_choosing) {
                        return ClipTile(
                          clip: clip,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ClipScreen(clipId: clip.id),
                            ),
                          ),
                        );
                      }
                      return ClipTile(
                        clip: clip,
                        dimLabel: inMovie ? t.alreadyInMovie : null,
                        selected: inMovie ? null : _selected.contains(clip.id),
                        onTap: inMovie
                            ? null
                            : () => setState(() {
                                if (!_selected.remove(clip.id)) {
                                  _selected.add(clip.id);
                                }
                              }),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: _choosing
                ? PrimaryButton(
                    label: t.addCount(_selected.length),
                    icon: Icons.add,
                    onPressed: _selected.isEmpty ? null : _addSelected,
                  )
                : Row(
                    children: [
                      Expanded(
                        child: PrimaryButton(
                          label: t.fromPhotos,
                          icon: Icons.photo_library_outlined,
                          small: true,
                          onPressed: () => addFromPhotos(context),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: PrimaryButton(
                          label: t.fromCamera,
                          icon: Icons.videocam_outlined,
                          small: true,
                          dark: true,
                          onPressed: () => addFromCamera(context),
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
