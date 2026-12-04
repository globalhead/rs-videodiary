import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:rs_video_engine/rs_video_engine.dart';

import 'app.dart';
import 'data/folders.dart';
import 'data/library_store.dart';
import 'state/library_controller.dart';

///
/// Starts the app: sets up date formats and portrait mode, clears leftover
/// temporary files, loads the library, then shows the first screen.
/// The library is loaded before anything is drawn, so the first frame
/// already shows the movies instead of an empty screen.
///
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Dates are formatted in the phone's own locale, even ones the app's text
  // isn't translated into.
  await initializeDateFormatting();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  final folders = await Folders.onDevice();
  await folders.clearTemp();
  final controller = LibraryController(
    store: FileLibraryStore(folders.root),
    engine: const MethodChannelVideoEngine(),
    folders: folders,
    localeName: deviceLocaleName(),
  );
  await controller.load();

  runApp(VideoDiaryApp(controller: controller));
}
