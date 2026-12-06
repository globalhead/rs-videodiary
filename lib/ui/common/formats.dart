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
/// A clip's length in seconds to the nearest half, such as "1.5" or "12"
/// ("1,5" in German), at least "0.5".
///
String formatSeconds(Duration length, String localeName) {
  final halves = (length.inMilliseconds / 500).round().clamp(1, 1 << 30);
  return NumberFormat('0.#', localeName).format(halves / 2);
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
