import 'package:flutter/foundation.dart';

import 'clip_look.dart';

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
  const AppSettings({
    this.saveClipsToPhotos = false,
    this.soundEffects = true,
    this.lastText = const ClipText(),
  });

  ///
  /// Reads settings saved by [toJson]; anything missing takes its default.
  ///
  factory AppSettings.fromJson(Map<String, Object?> json) => AppSettings(
    saveClipsToPhotos: json['saveClipsToPhotos'] as bool? ?? false,
    soundEffects: json['soundEffects'] as bool? ?? true,
    lastText: ClipText.fromJson(
      (json['lastText'] as Map<String, Object?>?) ?? const {},
    ),
  );

  /// The album in Photos that clips are saved to.
  static const String album = 'Simple Video Diary';

  /// Whether each new clip is also saved to the [album] in Photos.
  final bool saveClipsToPhotos;

  /// Whether the app plays its short sounds, such as when a clip is cut.
  /// They stay quiet when the phone is on silent either way.
  final bool soundEffects;

  /// The font, size and place of the date and caption the last new clip
  /// was cut with, which the next new clip starts with.
  final ClipText lastText;

  /// The sound played when a clip has been cut.
  static const String cutSound = 'assets/sounds/cut.wav';

  ///
  /// A copy with the given values changed.
  ///
  AppSettings copyWith({
    bool? saveClipsToPhotos,
    bool? soundEffects,
    ClipText? lastText,
  }) => AppSettings(
    saveClipsToPhotos: saveClipsToPhotos ?? this.saveClipsToPhotos,
    soundEffects: soundEffects ?? this.soundEffects,
    lastText: lastText ?? this.lastText,
  );

  ///
  /// The settings as JSON, the form [AppSettings.fromJson] reads back.
  ///
  Map<String, Object?> toJson() => {
    'saveClipsToPhotos': saveClipsToPhotos,
    'soundEffects': soundEffects,
    'lastText': lastText.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.saveClipsToPhotos == saveClipsToPhotos &&
      other.soundEffects == soundEffects &&
      other.lastText == lastText;

  @override
  int get hashCode => Object.hash(saveClipsToPhotos, soundEffects, lastText);
}
