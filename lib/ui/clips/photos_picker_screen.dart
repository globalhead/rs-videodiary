import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:rs_video_engine/rs_video_engine.dart';

import '../../domain/clip.dart';
import '../../domain/local_date.dart';
import '../../domain/movie.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../state/library_controller.dart';
import '../common/buttons.dart';
import '../common/formats.dart';
import '../common/title_bar.dart';
import '../library_scope.dart';
import '../theme.dart';
import 'cut_screen.dart';
import 'picker_rows.dart';

/* *****************************************
 *
 * The app's own Photos picker for a movie: the videos and photos, newest
 * first, grouped by day, or album by album. Each tile shows the day it
 * was taken. The days open scrolled so the movie's latest clip sits at
 * the bottom of the screen. Originals already used in this movie are greyed out but can
 * still be picked, to cut another clip from them. What's picked stays
 * picked across days and albums; it's copied in and handed to the
 * cutting screen in the order it was tapped. When the last pick was cut
 * from an album, the picker opens on that album again.
 *
 * Without Photos access it explains why it needs it, and offers Settings
 * or the system picker, which needs no access but can't mark anything.
 *
 */
class PhotosPickerScreen extends StatefulWidget {
  ///
  /// Creates the picker for the movie [movieId].
  ///
  const PhotosPickerScreen({super.key, required this.movieId});

  final String movieId;

  ///
  /// Creates the state that holds the list, the choice and the thumbnails.
  ///
  @override
  State<PhotosPickerScreen> createState() => _PhotosPickerScreenState();
}

/* *****************************************
 *
 * The two ways to browse: everything by day, or album by album.
 *
 */
enum _View { days, albums }

/* *****************************************
 *
 * Loads access, the list and the albums, reloads them when the app comes
 * back from Settings, and keeps the picked ids in tapping order.
 *
 */
class _PhotosPickerScreenState extends State<PhotosPickerScreen> {
  PhotosAccess? _access;
  List<PickerRow>? _rows;
  _View _view = _View.days;

  /// Null until the albums view is first opened.
  List<Album>? _albums;

  /// The open album and its rows; the rows are null while loading.
  Album? _album;
  List<PickerRow>? _albumRows;

  final List<String> _picked = [];
  bool _copying = false;

  /// The days list's scroll position, made when the list is first shown
  /// so it can start at the movie's latest clip.
  ScrollController? _daysScroll;

  /// Space left and right of the tiles, and below the last row.
  static const _sidePadding = 2.0;
  static const _endPadding = 16.0;
  late final ThumbnailCache _thumbnails;
  late final AppLifecycleListener _lifecycle;

  ///
  /// Starts loading, and listens for the app coming back to the front.
  ///
  @override
  void initState() {
    super.initState();
    _thumbnails = ThumbnailCache(LibraryScope.read(context).engine);
    _lifecycle = AppLifecycleListener(onResume: _reload);
    unawaited(_start());
  }

  ///
  /// Stops listening.
  ///
  @override
  void dispose() {
    _lifecycle.dispose();
    _daysScroll?.dispose();
    super.dispose();
  }

  ///
  /// Asks for access the first time, then loads the list, and opens the
  /// album the last pick came from when it's still there.
  ///
  Future<void> _start() async {
    final controller = LibraryScope.read(context);
    final engine = controller.engine;
    var access = await engine.photosAccess();
    if (access == PhotosAccess.notDetermined) {
      access = await engine.requestPhotosAccess();
    }
    await _load(access);
    final albumId = controller.settings.pickAlbumId;
    final readable =
        access == PhotosAccess.full || access == PhotosAccess.limited;
    if (albumId == null || !readable || !mounted) return;
    await _loadAlbums();
    final album = _albums?.where((a) => a.id == albumId).firstOrNull;
    if (album == null || !mounted || _view != _View.days) return;
    setState(() => _view = _View.albums);
    await _openAlbum(album);
  }

  ///
  /// Reads access and the list again, for example after Settings or after
  /// the user chose more photos.
  ///
  Future<void> _reload() async {
    final access = await LibraryScope.read(context).engine.photosAccess();
    await _load(access);
  }

  ///
  /// Shows [access] and, when the app may read Photos, the list, and the
  /// albums when they're showing. Picked items that are gone are dropped.
  ///
  Future<void> _load(PhotosAccess access) async {
    final engine = LibraryScope.read(context).engine;
    final readable =
        access == PhotosAccess.full || access == PhotosAccess.limited;
    final originals = readable ? await engine.listOriginals() : <Original>[];
    if (!mounted) return;
    final ids = {for (final o in originals) o.id};
    setState(() {
      _access = access;
      _rows = pickerRows(originals);
      _picked.retainWhere(ids.contains);
    });
    if (readable && _view == _View.albums) {
      await _loadAlbums();
      final album = _album;
      if (album != null) await _openAlbum(album);
    }
  }

  ///
  /// Switches between days and albums. Albums are read the first time.
  ///
  Future<void> _show(_View view) async {
    setState(() {
      _view = view;
      _album = null;
      _albumRows = null;
    });
    if (view == _View.albums && _albums == null) await _loadAlbums();
  }

  ///
  /// Reads the albums.
  ///
  Future<void> _loadAlbums() async {
    final albums = await LibraryScope.read(context).engine.listAlbums();
    if (mounted) setState(() => _albums = albums);
  }

  ///
  /// Opens [album] and reads its items.
  ///
  Future<void> _openAlbum(Album album) async {
    setState(() {
      _album = album;
      _albumRows = null;
    });
    final items = await LibraryScope.read(context).engine
        .listOriginals(albumId: album.id);
    if (mounted && _album?.id == album.id) {
      setState(() => _albumRows = pickerRows(items));
    }
  }

  ///
  /// Goes from an open album back to the list of albums.
  ///
  void _closeAlbum() => setState(() {
    _album = null;
    _albumRows = null;
  });

  ///
  /// Picks [original], or unpicks it when it was picked.
  ///
  void _toggle(Original original) {
    setState(() {
      if (!_picked.remove(original.id)) _picked.add(original.id);
    });
  }

  ///
  /// Copies the picked items in and swaps this screen for the cutting
  /// screen.
  ///
  Future<void> _cut() async {
    final controller = LibraryScope.read(context);
    final t = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _copying = true);
    final dir = await controller.folders.freshTemp('pick');
    List<PickedMedia> media;
    try {
      media = await controller.engine.copyOriginals(
        List.of(_picked),
        tempDir: dir.path,
      );
    } on Object {
      media = const [];
    }
    if (!mounted) return;
    if (media.isEmpty) {
      setState(() => _copying = false);
      messenger.showSnackBar(SnackBar(content: Text(t.copyOriginalsFailed)));
      return;
    }
    // Remembers where this pick came from, for the next time.
    final albumId = _view == _View.albums ? _album?.id : null;
    if (controller.settings.pickAlbumId != albumId) {
      unawaited(
        controller.setSettings(controller.settings.withPickAlbum(albumId)),
      );
    }
    await navigator.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => CutScreen(
          items: [for (final m in media) CutItem(m, _sourceOf(m))],
          movieId: widget.movieId,
        ),
      ),
    );
  }

  ///
  /// Uses the system picker instead, which needs no access.
  ///
  Future<void> _useSystemPicker() async {
    final controller = LibraryScope.read(context);
    final navigator = Navigator.of(context);
    final dir = await controller.folders.freshTemp('pick');
    final media = await controller.engine.pickFromLibrary(tempDir: dir.path);
    if (media.isEmpty || !mounted) return;
    await navigator.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => CutScreen(
          items: [for (final m in media) CutItem(m, _sourceOf(m))],
          movieId: widget.movieId,
        ),
      ),
    );
  }

  ///
  /// Opens the system screen for sharing more photos, then reloads.
  ///
  Future<void> _chooseMore() async {
    await LibraryScope.read(context).engine.choosePhotos();
    if (mounted) await _reload();
  }

  ///
  /// How far down the days list starts, so the row holding the movie's
  /// latest clip sits at the bottom of the screen with everything newer
  /// above it. The top when the movie has no clips or nothing matches.
  ///
  static double _startOffset(
    List<PickerRow> rows, {
    required double width,
    required double viewport,
    required Movie? movie,
    required LibraryController controller,
  }) {
    final clips = movie == null ? const <Clip>[] : controller.clipsOf(movie);
    if (clips.isEmpty) return 0;
    final day = clips.map((c) => c.date).reduce((a, b) => a.isAfter(b) ? a : b);
    final index = rowToEndAt(
      rows,
      day: day,
      originalIds: {
        for (final c in clips)
          if (c.date == day) ?c.originalId,
      },
    );
    if (index == null) return 0;
    var bottom = 0.0;
    var total = 0.0;
    for (var i = 0; i < rows.length; i++) {
      total += pickerRowExtent(rows[i], width);
      if (i == index) bottom = total;
    }
    final most = total + _endPadding - viewport;
    return (bottom - viewport).clamp(0, most < 0 ? 0 : most).toDouble();
  }

  ///
  /// Where a copied item came from, for the clip.
  ///
  static ClipSource _sourceOf(PickedMedia media) =>
      media.kind == MediaKind.photo ? ClipSource.photo : ClipSource.video;

  ///
  /// Draws the bar, the days/albums switch, then the list, the albums,
  /// the "no access" note or a spinner, and the cut button. Going back
  /// from an open album returns to the albums.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.of(context);
    final movie = controller.movieById(widget.movieId);
    final used = movie == null
        ? const <String>{}
        : controller.originalsIn(movie);
    final access = _access;
    final readable =
        access == PhotosAccess.full || access == PhotosAccess.limited;
    final album = _album;

    Widget rowsList(List<PickerRow>? rows, {bool startAtMovie = false}) =>
        rows == null
        ? const Center(child: CircularProgressIndicator())
        : rows.isEmpty
        ? _Note(t.photosEmpty)
        : LayoutBuilder(
            builder: (context, box) {
              final width = box.maxWidth - 2 * _sidePadding;
              final scroll = startAtMovie
                  ? _daysScroll ??= ScrollController(
                      initialScrollOffset: _startOffset(
                        rows,
                        width: width,
                        viewport: box.maxHeight,
                        movie: movie,
                        controller: controller,
                      ),
                    )
                  : null;
              return ListView.builder(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(
                  _sidePadding,
                  0,
                  _sidePadding,
                  _endPadding,
                ),
                itemCount: rows.length,
                itemExtentBuilder: (i, _) => pickerRowExtent(rows[i], width),
                itemBuilder: (context, i) => switch (rows[i]) {
                  DayHeading(:final day) => _Heading(
                    day: day,
                    today: controller.today,
                    localeName: controller.localeName,
                  ),
                  ItemRow(:final items) => _Row(
                    items: items,
                    picked: _picked,
                    used: used,
                    thumbnails: _thumbnails,
                    localeName: controller.localeName,
                    onTap: _toggle,
                  ),
                },
              );
            },
          );

    final Widget body;
    if (access == null || _rows == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (!readable) {
      body = _NoAccess(
        onSettings: () => controller.engine.openSettings(),
        onSystemPicker: _useSystemPicker,
      );
    } else if (_view == _View.days) {
      body = rowsList(_rows, startAtMovie: true);
    } else if (album != null) {
      body = rowsList(_albumRows);
    } else {
      final albums = _albums;
      body = albums == null
          ? const Center(child: CircularProgressIndicator())
          : albums.isEmpty
          ? _Note(t.albumsEmpty)
          : _AlbumList(
              albums: albums,
              thumbnails: _thumbnails,
              onOpen: _openAlbum,
            );
    }

    return PopScope(
      canPop: album == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeAlbum();
      },
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                ScreenBar(
                  title: album?.title ?? t.fromPhotos,
                  closeIcon: album == null ? Icons.close : Icons.arrow_back,
                ),
                if (access == PhotosAccess.limited)
                  _LimitedBanner(onChooseMore: _chooseMore),
                if (readable)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                    child: SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<_View>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: _View.days,
                            label: Text(t.byDays),
                          ),
                          ButtonSegment(
                            value: _View.albums,
                            label: Text(t.byAlbums),
                          ),
                        ],
                        selected: {_view},
                        onSelectionChanged: (v) => _show(v.first),
                        style: SegmentedButton.styleFrom(
                          selectedBackgroundColor: AppColors.violet,
                          selectedForegroundColor: AppColors.white,
                          foregroundColor: AppColors.ink,
                          side: const BorderSide(
                            color: AppColors.lavenderBorder,
                          ),
                          textStyle: AppText.smallStrong,
                        ),
                      ),
                    ),
                  ),
                Expanded(child: body),
                if (readable)
                  SafeArea(
                    top: false,
                    minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: PrimaryButton(
                      label: t.cutCount(_picked.length),
                      icon: Icons.content_cut,
                      onPressed: _picked.isEmpty || _copying ? null : _cut,
                    ),
                  ),
              ],
            ),
            if (_copying)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0xCCFFFFFF),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(t.copyingOriginals, style: AppText.smallStrong),
                      ],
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

/* *****************************************
 *
 * A short centred note, for an empty list.
 *
 */
class _Note extends StatelessWidget {
  ///
  /// Creates the note with [text].
  ///
  const _Note(this.text);

  final String text;

  ///
  /// Draws the text in the middle.
  ///
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(text, textAlign: TextAlign.center, style: AppText.small),
    ),
  );
}

/* *****************************************
 *
 * The albums, two side by side: Photos' own under "Collections", then the
 * user's under "My albums".
 *
 */
class _AlbumList extends StatelessWidget {
  ///
  /// Creates the list of [albums].
  ///
  const _AlbumList({
    required this.albums,
    required this.thumbnails,
    required this.onOpen,
  });

  final List<Album> albums;
  final ThumbnailCache thumbnails;
  final ValueChanged<Album> onOpen;

  ///
  /// Draws the headings and rows of album tiles.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final rows = <Widget>[];
    void section(String title, List<Album> group) {
      if (group.isEmpty) return;
      rows.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 8),
          child: Semantics(
            header: true,
            child: Text(title, style: AppText.smallStrong),
          ),
        ),
      );
      for (var i = 0; i < group.length; i += 2) {
        rows.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var k = i; k < i + 2; k++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: k < group.length
                          ? _AlbumTile(
                              album: group[k],
                              thumbnails: thumbnails,
                              onTap: () => onOpen(group[k]),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
              ],
            ),
          ),
        );
      }
    }

    section(t.collections, [
      for (final a in albums)
        if (!a.own) a,
    ]);
    section(t.myAlbums, [
      for (final a in albums)
        if (a.own) a,
    ]);
    return ListView(padding: const EdgeInsets.only(bottom: 16), children: rows);
  }
}

/* *****************************************
 *
 * One album: its newest item as the cover, its name and how many items
 * it holds.
 *
 */
class _AlbumTile extends StatelessWidget {
  ///
  /// Creates the tile for [album].
  ///
  const _AlbumTile({
    required this.album,
    required this.thumbnails,
    required this.onTap,
  });

  final Album album;
  final ThumbnailCache thumbnails;
  final VoidCallback onTap;

  ///
  /// Draws the cover, the name and the count.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final count = t.albumCount(album.count);
    return Semantics(
      button: true,
      label: '${album.title}, $count',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('album-${album.id}'),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _Thumbnail(id: album.coverId, thumbnails: thumbnails),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              album.title,
              style: AppText.smallStrong,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(count, style: AppText.small.copyWith(fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

/* *****************************************
 *
 * An item's thumbnail from the cache, filling its box; a plain grey box
 * until it arrives or when there is none.
 *
 */
class _Thumbnail extends StatelessWidget {
  ///
  /// Creates the thumbnail for the item [id].
  ///
  const _Thumbnail({required this.id, required this.thumbnails});

  final String id;
  final ThumbnailCache thumbnails;

  ///
  /// Draws the picture once it's loaded.
  ///
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    future: thumbnails.get(id),
    builder: (context, snapshot) {
      final bytes = snapshot.data;
      return bytes == null
          ? const ColoredBox(color: AppColors.line)
          : Image.memory(
              bytes,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              gaplessPlayback: true,
            );
    },
  );
}

/* *****************************************
 *
 * Thumbnails already fetched, so scrolling back doesn't fetch them again.
 * Keeps the most recently used few hundred.
 *
 */
class ThumbnailCache {
  ///
  /// Creates the cache, fetching through [engine].
  ///
  ThumbnailCache(this.engine);

  final VideoEngine engine;

  /// How many thumbnails are kept.
  static const int capacity = 400;

  /// Pixel size asked for; enough for a quarter of the screen width.
  static const int size = 300;

  final LinkedHashMap<String, Future<Uint8List?>> _entries = LinkedHashMap();

  ///
  /// The thumbnail for [id], fetched once and then kept.
  ///
  Future<Uint8List?> get(String id) {
    final found = _entries.remove(id);
    final entry = found ?? engine.thumbnail(id, size: size);
    _entries[id] = entry;
    if (_entries.length > capacity) _entries.remove(_entries.keys.first);
    return entry;
  }
}

/* *****************************************
 *
 * The note shown when the app may see only some photos, with a way to
 * share more.
 *
 */
class _LimitedBanner extends StatelessWidget {
  ///
  /// Creates the note.
  ///
  const _LimitedBanner({required this.onChooseMore});

  final VoidCallback onChooseMore;

  ///
  /// Draws the text and the button on lavender.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppColors.lavender,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.lavenderBorder),
      ),
      child: Row(
        children: [
          Expanded(child: Text(t.limitedAccess, style: AppText.small)),
          TextButton(onPressed: onChooseMore, child: Text(t.chooseMore)),
        ],
      ),
    );
  }
}

/* *****************************************
 *
 * Why the picker needs Photos access, with the two ways on.
 *
 */
class _NoAccess extends StatelessWidget {
  ///
  /// Creates the note.
  ///
  const _NoAccess({required this.onSettings, required this.onSystemPicker});

  final VoidCallback onSettings;
  final VoidCallback onSystemPicker;

  ///
  /// Draws the heading, the reason and both buttons.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.photo_library_outlined,
              size: 48,
              color: AppColors.violet,
            ),
            const SizedBox(height: 16),
            Text(
              t.noAccessTitle,
              textAlign: TextAlign.center,
              style: AppText.title,
            ),
            const SizedBox(height: 8),
            Text(
              t.noAccessBody,
              textAlign: TextAlign.center,
              style: AppText.small,
            ),
            const SizedBox(height: 24),
            PrimaryButton(label: t.openSettings, onPressed: onSettings),
            const SizedBox(height: 8),
            TextButton(
              onPressed: onSystemPicker,
              child: Text(t.useSystemPicker),
            ),
          ],
        ),
      ),
    );
  }
}

/* *****************************************
 *
 * A day's heading: "Today", "Yesterday", or the date.
 *
 */
class _Heading extends StatelessWidget {
  ///
  /// Creates the heading for [day]; null means "no date".
  ///
  const _Heading({
    required this.day,
    required this.today,
    required this.localeName,
  });

  final LocalDate? day;
  final LocalDate today;
  final String localeName;

  ///
  /// Draws the day's name.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final day = this.day;
    final text = day == null
        ? t.noDate
        : day == today
        ? t.today
        : day == today.addDays(-1)
        ? t.yesterday
        : formatDay(day, localeName);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Semantics(
          header: true,
          child: Text(
            text,
            style: AppText.smallStrong,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

/* *****************************************
 *
 * One row of square tiles.
 *
 */
class _Row extends StatelessWidget {
  ///
  /// Creates the row of [items].
  ///
  const _Row({
    required this.items,
    required this.picked,
    required this.used,
    required this.thumbnails,
    required this.localeName,
    required this.onTap,
  });

  final List<Original> items;
  final List<String> picked;
  final Set<String> used;
  final ThumbnailCache thumbnails;
  final String localeName;
  final ValueChanged<Original> onTap;

  ///
  /// Draws the tiles, leaving empty space where a short row ends.
  ///
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < pickerColumns; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(1),
              child: AspectRatio(
                aspectRatio: 1,
                child: i < items.length
                    ? _Tile(
                        key: ValueKey('original-${items[i].id}'),
                        original: items[i],
                        number: picked.contains(items[i].id)
                            ? picked.indexOf(items[i].id) + 1
                            : null,
                        used: used.contains(items[i].id),
                        thumbnails: thumbnails,
                        localeName: localeName,
                        onTap: () => onTap(items[i]),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
      ],
    );
  }
}

/* *****************************************
 *
 * One item: its thumbnail, a video's length or a Live Photo mark, a
 * numbered circle when picked, and a grey look when it's already in this
 * movie. The day heading above the row says when it was taken; VoiceOver
 * also reads the day on each item. Only VoiceOver says "Used"; on screen
 * the grey is enough.
 *
 */
class _Tile extends StatelessWidget {
  ///
  /// Creates the tile for [original].
  ///
  const _Tile({
    super.key,
    required this.original,
    required this.number,
    required this.used,
    required this.thumbnails,
    required this.localeName,
    required this.onTap,
  });

  final Original original;

  /// Its place in the picked order, starting at 1, or null.
  final int? number;
  final bool used;
  final ThumbnailCache thumbnails;
  final String localeName;
  final VoidCallback onTap;

  /// Turns a picture grey.
  static const _grey = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  /// White text that stays readable on any picture.
  static const _onPicture = TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w700,
    color: AppColors.white,
    shadows: [Shadow(blurRadius: 3)],
  );

  ///
  /// Draws the thumbnail and its marks.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final number = this.number;
    final duration = original.duration;
    final taken = original.takenAt;
    final day = taken == null
        ? null
        : formatDay(LocalDate.fromDateTime(taken), localeName);
    Widget picture = _Thumbnail(id: original.id, thumbnails: thumbnails);
    if (used) {
      picture = ColorFiltered(
        colorFilter: _grey,
        child: Opacity(opacity: 0.45, child: picture),
      );
    }
    final kind = switch (original.kind) {
      OriginalKind.video => t.kindVideo,
      OriginalKind.live => t.kindLivePhoto,
      OriginalKind.photo => t.kindPhoto,
    };
    return Semantics(
      button: true,
      selected: number != null,
      label: [kind, ?day, if (used) t.usedHere].join(', '),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: AppColors.white, child: picture),
            if (duration != null) ...[
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x80000000)],
                  ),
                ),
              ),
              Positioned(
                right: 4,
                bottom: 3,
                child: Text(formatLength(duration), style: _onPicture),
              ),
            ],
            if (original.kind == OriginalKind.live)
              const Positioned(
                left: 5,
                top: 5,
                child: Icon(
                  Icons.motion_photos_on_outlined,
                  size: 16,
                  color: AppColors.white,
                  shadows: [Shadow(blurRadius: 3)],
                ),
              ),
            if (number != null)
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.violet, width: 3),
                ),
              ),
            if (number != null)
              Positioned(
                right: 5,
                top: 5,
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.violet,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$number',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.white,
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
