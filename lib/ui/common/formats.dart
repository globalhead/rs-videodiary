import 'package:intl/intl.dart';

import '../../domain/local_date.dart';

///
/// A length as minutes and seconds, such as "0:42" or "12:05", with hours
/// in front once it reaches an hour. Parts of a second are rounded up, so a
/// movie of 0.4 seconds doesn't read as "0:00".
///
String formatLength(Duration length) {
  final total = (length.inMilliseconds / 1000).ceil();
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final seconds = (total % 60).toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:$seconds';
  }
  return '$minutes:$seconds';
}

///
/// A position in a video with tenths of a second, such as "0:03.4", for
/// the cutting screen.
///
String formatPosition(Duration position) {
  final tenths = position.inMilliseconds ~/ 100;
  final minutes = tenths ~/ 600;
  final seconds = ((tenths % 600) ~/ 10).toString().padLeft(2, '0');
  return '$minutes:$seconds.${tenths % 10}';
}

///
/// A clip's length in seconds to the nearest tenth, such as "1.5", "2.3"
/// or "12" ("1,5" in German), at least "0.1".
///
String formatSeconds(Duration length, String localeName) {
  final tenths = (length.inMilliseconds / 100).round().clamp(1, 1 << 30);
  return NumberFormat('0.#', localeName).format(tenths / 10);
}

///
/// A day written short in the phone's language, such as "Dec 4, 2026".
///
String formatDay(LocalDate day, String localeName) =>
    DateFormat.yMMMd(localeName).format(day.toDateTime());

///
/// A day written short without the year, such as "Dec 4", for tiles.
///
String formatDayShort(LocalDate day, String localeName) =>
    DateFormat.MMMd(localeName).format(day.toDateTime());

///
/// A number of bytes in the largest unit that keeps it at least 1, with
/// one decimal below 10, such as "820 KB", "4.2 GB" or "128 GB" ("4,2 GB"
/// in German). Units go up by 1000, as the iPhone counts storage.
///
String formatBytes(int bytes, String localeName) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1000 && unit < units.length - 1) {
    value /= 1000;
    unit++;
  }
  final pattern = value < 10 && unit > 0 ? '0.#' : '0';
  return '${NumberFormat(pattern, localeName).format(value)} ${units[unit]}';
}

///
/// A playback speed such as "1×", "1.5×" or "2.25×" ("1,5×" in German).
///
String formatSpeed(double speed, String localeName) =>
    '${NumberFormat('0.##', localeName).format(speed)}×';
