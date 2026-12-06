import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:rs_video_engine/rs_video_engine.dart';

import '../../domain/clip.dart';
import '../../domain/local_date.dart';
import '../../l10n/generated/app_localizations.dart';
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
 * first, grouped by day. Originals already used in this movie are greyed
 * out but can still be picked, to cut another clip from them. Picked
 * items are copied in and handed to the cutting screen in the order they
 * were tapped.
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
 * Loads access and the list, reloads them when the app comes back from
 * Settings, and keeps the picked ids in tapping order.
 *
 */
class _PhotosPickerScreenState extends State<PhotosPickerScreen> {
  PhotosAccess? _access;
  List<PickerRow>? _rows;
  final List<String> _picked = [];
  bool _copying = false;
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
    super.dispose();
  }

  ///
  /// Asks for access the first time, then loads the list.
  ///
  Future<void> _start() async {
    final engine = LibraryScope.read(context).engine;
    var access = await engine.photosAccess();
    if (access == PhotosAccess.notDetermined) {
      access = await engine.requestPhotosAccess();
    }
    await _load(access);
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
  /// Shows [access] and, when the app may read Photos, the list.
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
  }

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
  /// Where a copied item came from, for the clip.
  ///
  static ClipSource _sourceOf(PickedMedia media) =>
      media.kind == MediaKind.photo ? ClipSource.photo : ClipSource.video;

  ///
  /// Draws the bar, then the list, the "no access" note or a spinner, and
  /// the cut button.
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
    final rows = _rows;
    final readable =
        access == PhotosAccess.full || access == PhotosAccess.limited;
    return Scaffold(
      body: Stack(
        children: [
          Column(
            children: [
              ScreenBar(title: t.fromPhotos, closeIcon: Icons.close),
              if (access == PhotosAccess.limited)
                _LimitedBanner(onChooseMore: _chooseMore),
              Expanded(
                child: access == null || rows == null
                    ? const Center(child: CircularProgressIndicator())
                    : !readable
                    ? _NoAccess(
                        onSettings: () => controller.engine.openSettings(),
                        onSystemPicker: _useSystemPicker,
                      )
                    : rows.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            t.photosEmpty,
                            textAlign: TextAlign.center,
                            style: AppText.small,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(2, 0, 2, 16),
                        itemCount: rows.length,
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
                            onTap: _toggle,
                          ),
                        },
                      ),
              ),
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
    );
  }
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
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 8),
      child: Semantics(
        header: true,
        child: Text(text, style: AppText.smallStrong),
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
    required this.onTap,
  });

  final List<Original> items;
  final List<String> picked;
  final Set<String> used;
  final ThumbnailCache thumbnails;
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
 * numbered circle when picked, and a grey veil with "Used" when it's
 * already in this movie.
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
    required this.onTap,
  });

  final Original original;

  /// Its place in the picked order, starting at 1, or null.
  final int? number;
  final bool used;
  final ThumbnailCache thumbnails;
  final VoidCallback onTap;

  /// Turns a picture grey.
  static const _grey = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  ///
  /// Draws the thumbnail and its marks.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final number = this.number;
    final duration = original.duration;
    Widget picture = FutureBuilder<Uint8List?>(
      future: thumbnails.get(original.id),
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
      label: [kind, if (used) t.usedHere].join(', '),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: AppColors.white, child: picture),
            if (duration != null)
              Positioned(
                right: 5,
                bottom: 4,
                child: Text(
                  formatLength(duration),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.white,
                    shadows: [Shadow(blurRadius: 3)],
                  ),
                ),
              ),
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
            if (used)
              Positioned(
                left: 5,
                bottom: 4,
                child: Text(
                  t.usedHere,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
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
