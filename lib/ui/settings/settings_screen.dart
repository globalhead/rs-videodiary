import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rs_video_engine/rs_video_engine.dart';

import '../../domain/app_settings.dart';
import '../../l10n/generated/app_localizations.dart';
import '../common/formats.dart';
import '../common/title_bar.dart';
import '../library_scope.dart';
import '../theme.dart';

/* *****************************************
 *
 * The app's own settings, which apply to every movie. Each change is
 * saved straight away.
 *
 */
class SettingsScreen extends StatelessWidget {
  ///
  /// Creates the screen.
  ///
  const SettingsScreen({super.key});

  ///
  /// Turns saving clips to Photos on or off. Turning it on asks for
  /// Photos access first, which the album needs; when it's refused the
  /// setting stays off and the user is told where to allow it.
  ///
  Future<void> _setSaveClips(BuildContext context, bool on) async {
    final controller = LibraryScope.read(context);
    final t = AppLocalizations.of(context);
    if (on) {
      var access = await controller.engine.photosAccess();
      if (access == PhotosAccess.notDetermined) {
        access = await controller.engine.requestPhotosAccess();
      }
      if (access == PhotosAccess.denied) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t.saveClipsNeedsAccess),
            action: SnackBarAction(
              label: t.openSettings,
              onPressed: controller.engine.openSettings,
            ),
          ),
        );
        return;
      }
    }
    await controller.setSettings(
      controller.settings.copyWith(saveClipsToPhotos: on),
    );
  }

  ///
  /// Draws the settings.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final settings = LibraryScope.of(context).settings;
    return Scaffold(
      body: Column(
        children: [
          ScreenBar(title: t.appSettings),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.saveClipsToPhotos, style: AppText.body),
                  subtitle: Text(
                    t.saveClipsToPhotosHint(AppSettings.album),
                    style: AppText.small,
                  ),
                  value: settings.saveClipsToPhotos,
                  onChanged: (on) => _setSaveClips(context, on),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.soundEffects, style: AppText.body),
                  value: settings.soundEffects,
                  onChanged: (on) {
                    final controller = LibraryScope.read(context);
                    controller.setSettings(
                      controller.settings.copyWith(soundEffects: on),
                    );
                  },
                ),
                const SizedBox(height: 20),
                Text(t.storage, style: AppText.label),
                const SizedBox(height: 10),
                const _StorageBar(),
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
 * How much of the phone's storage the app takes up: a bar with the app's
 * share in violet, the rest of what's used in grey and the free space
 * empty, with the numbers under it. Counted once when the screen opens.
 *
 */
class _StorageBar extends StatefulWidget {
  ///
  /// Creates the bar.
  ///
  const _StorageBar();

  ///
  /// Creates the state that counts the space.
  ///
  @override
  State<_StorageBar> createState() => _StorageBarState();
}

/* *****************************************
 *
 * The counted space, once it's known.
 *
 */
class _StorageBarState extends State<_StorageBar> {
  late final Future<({int app, int total, int free})> _space = _count();

  ///
  /// Adds up the app's files and asks the phone for its storage.
  ///
  Future<({int app, int total, int free})> _count() async {
    final controller = LibraryScope.read(context);
    final app = await controller.folders.usedBytes();
    final disk = await controller.engine.diskSpace();
    return (app: app, total: disk.total, free: disk.free);
  }

  ///
  /// Draws the bar and its numbers, or a thin empty bar while counting.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final locale = LibraryScope.of(context).localeName;
    return FutureBuilder(
      future: _space,
      builder: (context, snapshot) {
        final space = snapshot.data;
        final total = space?.total ?? 0;
        // The app's part is kept visible as a sliver even when it's tiny.
        double share(int bytes) =>
            total <= 0 ? 0 : (bytes / total).clamp(0, 1).toDouble();
        final app = space == null || space.app == 0
            ? 0.0
            : math.max(share(space.app), 0.01);
        final other = space == null
            ? 0.0
            : math.max(0.0, share(total - space.free) - app);
        Widget part(double flex, Color color) => Expanded(
          flex: (flex * 1000).round(),
          child: ColoredBox(color: color),
        );
        return Semantics(
          label: space == null || total <= 0
              ? null
              : t.storageUsed(
                  formatBytes(space.app, locale),
                  formatBytes(space.free, locale),
                  formatBytes(total, locale),
                ),
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 14,
                  child: ColoredBox(
                    color: AppColors.violetTrack,
                    child: Row(
                      children: [
                        if (app > 0) part(app, AppColors.violet),
                        if (other > 0) part(other, AppColors.mutedOnDark),
                        part(
                          math.max(0, 1 - app - other),
                          AppColors.violetTrack,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                space == null
                    ? t.storageCounting
                    : total <= 0
                    ? t.storageApp(formatBytes(space.app, locale))
                    : t.storageUsed(
                        formatBytes(space.app, locale),
                        formatBytes(space.free, locale),
                        formatBytes(total, locale),
                      ),
                style: AppText.small,
              ),
            ],
          ),
        );
      },
    );
  }
}
