import 'package:flutter/foundation.dart';

/* *****************************************
 *
 * The app's own settings, which apply to every movie.
 *
 */
@immutable
class AppSettings {
  ///
  /// Creates the settings; with no arguments, those of a fresh install.
  ///
  const AppSettings({this.saveClipsToPhotos = false});

  ///
  /// Reads settings saved by [toJson]; anything missing takes its default.
  ///
  factory AppSettings.fromJson(Map<String, Object?> json) => AppSettings(
    saveClipsToPhotos: json['saveClipsToPhotos'] as bool? ?? false,
  );

  /// The album in Photos that clips are saved to.
  static const String album = 'Simple Video Diary';

  /// Whether each new clip is also saved to the [album] in Photos.
  final bool saveClipsToPhotos;

  ///
  /// A copy with the given values changed.
  ///
  AppSettings copyWith({bool? saveClipsToPhotos}) => AppSettings(
    saveClipsToPhotos: saveClipsToPhotos ?? this.saveClipsToPhotos,
  );

  ///
  /// The settings as JSON, the form [AppSettings.fromJson] reads back.
  ///
  Map<String, Object?> toJson() => {'saveClipsToPhotos': saveClipsToPhotos};

  @override
  bool operator ==(Object other) =>
      other is AppSettings && other.saveClipsToPhotos == saveClipsToPhotos;

  @override
  int get hashCode => saveClipsToPhotos.hashCode;
}
