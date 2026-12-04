import 'package:flutter/material.dart';
import 'package:rs_video_engine/rs_video_engine.dart';

import '../../domain/clip.dart';
import '../../l10n/generated/app_localizations.dart';
import '../library_scope.dart';
import '../theme.dart';
import 'cut_screen.dart';
import 'library_screen.dart';

///
/// Opens the Photos picker and then the cutting screen for each picked
/// item. Clips go into the movie [intoMovieId] too, when given.
///
Future<void> addFromPhotos(BuildContext context, {String? intoMovieId}) async {
  final controller = LibraryScope.read(context);
  final dir = await controller.folders.freshTemp('pick');
  final picked = await controller.engine.pickFromLibrary(tempDir: dir.path);
  if (picked.isEmpty || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => CutScreen(
        items: [
          for (final m in picked)
            CutItem(
              m,
              m.kind == MediaKind.photo ? ClipSource.photo : ClipSource.video,
            ),
        ],
        intoMovieId: intoMovieId,
      ),
    ),
  );
}

///
/// Opens the camera and then the cutting screen for the recording.
///
Future<void> addFromCamera(BuildContext context, {String? intoMovieId}) async {
  final controller = LibraryScope.read(context);
  final dir = await controller.folders.freshTemp('camera');
  final recorded = await controller.engine.record(tempDir: dir.path);
  if (recorded == null || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => CutScreen(
        items: [CutItem(recorded, ClipSource.camera)],
        intoMovieId: intoMovieId,
      ),
    ),
  );
}

///
/// Asks where new clips should come from: the library of clips (only for
/// a movie), Photos, or the camera, then starts that.
///
Future<void> showAddClipSheet(
  BuildContext context, {
  String? intoMovieId,
}) async {
  final t = AppLocalizations.of(context);
  final choice = await showModalBottomSheet<_AddChoice>(
    context: context,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (intoMovieId != null)
              _SheetOption(
                icon: Icons.video_library_outlined,
                label: t.fromMyClips,
                choice: _AddChoice.library,
              ),
            _SheetOption(
              icon: Icons.photo_library_outlined,
              label: t.fromPhotos,
              choice: _AddChoice.photos,
            ),
            _SheetOption(
              icon: Icons.videocam_outlined,
              label: t.fromCamera,
              choice: _AddChoice.camera,
            ),
          ],
        ),
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case _AddChoice.library:
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LibraryScreen(selectForMovieId: intoMovieId),
        ),
      );
    case _AddChoice.photos:
      await addFromPhotos(context, intoMovieId: intoMovieId);
    case _AddChoice.camera:
      await addFromCamera(context, intoMovieId: intoMovieId);
  }
}

/* *****************************************
 *
 * Where new clips come from.
 *
 */
enum _AddChoice { library, photos, camera }

/* *****************************************
 *
 * One row in the "add clips" sheet.
 *
 */
class _SheetOption extends StatelessWidget {
  ///
  /// Creates the row; tapping it closes the sheet with [choice].
  ///
  const _SheetOption({
    required this.icon,
    required this.label,
    required this.choice,
  });

  final IconData icon;
  final String label;
  final _AddChoice choice;

  ///
  /// Draws the icon and label.
  ///
  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppColors.violet),
      title: Text(label, style: AppText.body),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onTap: () => Navigator.of(context).pop(choice),
    );
  }
}
