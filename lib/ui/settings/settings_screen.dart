import 'package:flutter/material.dart';
import 'package:rs_video_engine/rs_video_engine.dart';

import '../../domain/app_settings.dart';
import '../../l10n/generated/app_localizations.dart';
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
                  subtitle: Text(t.soundEffectsHint, style: AppText.small),
                  value: settings.soundEffects,
                  onChanged: (on) {
                    final controller = LibraryScope.read(context);
                    controller.setSettings(
                      controller.settings.copyWith(soundEffects: on),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
