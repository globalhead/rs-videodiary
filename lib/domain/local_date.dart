import 'package:meta/meta.dart';

/* *****************************************
 *
 * A calendar day without a time or a time zone, like 7 November 2026.
 *
 * Clip dates are days, not moments. Doing the day arithmetic on UTC
 * midnights keeps it correct across daylight-saving changes, where a local
 * day can be 23 or 25 hours long.
 *
 */
@immutable
class LocalDate implements Comparable<LocalDate> {
  ///
  /// Creates a day. It does not check the values: use [LocalDate.parse] for
  /// text that might not be a real day.
  ///
  const LocalDate(this.year, this.month, this.day);

  ///
  /// The calendar day of [time] in its own time zone.
  ///
  factory LocalDate.fromDateTime(DateTime time) =>
      LocalDate(time.year, time.month, time.day);

  ///
  /// Parses `yyyy-mm-dd`. Throws a [FormatException] for anything else,
  /// including days that don't exist, such as 31 February.
  ///
  factory LocalDate.parse(String text) {
    final parts = text.split('-');
    if (parts.length != 3) {
      throw FormatException('Expected yyyy-mm-dd', text);
    }
    final date = LocalDate(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
    // Rejects impossible days such as 2026-02-30, which DateTime would roll over.
    final check = date._utc;
    if (check.year != date.year ||
        check.month != date.month ||
        check.day != date.day) {
      throw FormatException('Not a calendar day', text);
    }
    return date;
  }

  final int year;
  final int month;
  final int day;

  DateTime get _utc => DateTime.utc(year, month, day);

  ///
  /// Whole days from this day to [other]; negative when [other] is earlier.
  ///
  int daysUntil(LocalDate other) => other._utc.difference(_utc).inDays;

  ///
  /// The day [days] days later, or earlier when [days] is negative.
  ///
  LocalDate addDays(int days) =>
      LocalDate.fromDateTime(_utc.add(Duration(days: days)));

  ///
  /// Local midnight at the start of this day, for formatting and pickers.
  ///
  DateTime toDateTime() => DateTime(year, month, day);

  ///
  /// Whether this day comes before [other].
  ///
  bool isBefore(LocalDate other) => compareTo(other) < 0;

  ///
  /// Whether this day comes after [other].
  ///
  bool isAfter(LocalDate other) => compareTo(other) > 0;

  ///
  /// The day as `yyyy-mm-dd`, the form [LocalDate.parse] reads back.
  ///
  String toIso() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  ///
  /// Orders days by year, then month, then day.
  ///
  @override
  int compareTo(LocalDate other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  ///
  /// Two days are equal when year, month and day match.
  ///
  @override
  bool operator ==(Object other) =>
      other is LocalDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  ///
  /// The day as `yyyy-mm-dd`, for logs and test failures.
  ///
  @override
  String toString() => toIso();
}
