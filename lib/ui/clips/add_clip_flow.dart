import 'package:flutter/material.dart';

import '../../domain/clip.dart';
import '../../l10n/generated/app_localizations.dart';
import '../library_scope.dart';
import '../theme.dart';
import 'cut_screen.dart';
import 'photos_picker_screen.dart';

///
/// Opens the app's Photos picker for the movie [movieId]; it goes on to
/// the cutting screen for the picked items.
///
Future<void> addFromPhotos(BuildContext context, String movieId) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotosPickerScreen(movieId: movieId),
      ),
    );

///
/// Opens the camera and then the cutting screen for the recording. The
/// clip goes into the movie [movieId].
///
Future<void> addFromCamera(BuildContext context, String movieId) async {
  final controller = LibraryScope.read(context);
  final dir = await controller.folders.freshTemp('camera');
  final recorded = await controller.engine.record(tempDir: dir.path);
  if (recorded == null || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => CutScreen(
        items: [CutItem(recorded, ClipSource.camera)],
        movieId: movieId,
      ),
    ),
  );
}

///
/// Asks where the movie's new clips should come from, Photos or the
/// camera, then starts that.
///
Future<void> showAddClipSheet(BuildContext context, String movieId) async {
  final t = AppLocalizations.of(context);
  final choice = await showModalBottomSheet<_AddChoice>(
    context: context,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
    case _AddChoice.photos:
      await addFromPhotos(context, movieId);
    case _AddChoice.camera:
      await addFromCamera(context, movieId);
  }
}

/* *****************************************
 *
 * Where new clips come from.
 *
 */
enum _AddChoice { photos, camera }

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
