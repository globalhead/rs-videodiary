import 'package:rs_video_engine/rs_video_engine.dart';

import '../../domain/local_date.dart';

/* *****************************************
 *
 * One row of the picker's list: either a day's heading, or up to a full
 * row of that day's items.
 *
 */
sealed class PickerRow {
  const PickerRow();
}

/* *****************************************
 *
 * The heading above a day's items. [day] is null for items Photos has no
 * date for, which come last.
 *
 */
final class DayHeading extends PickerRow {
  ///
  /// Creates the heading for [day].
  ///
  const DayHeading(this.day);

  final LocalDate? day;
}

/* *****************************************
 *
 * Up to [pickerColumns] items of one day, side by side.
 *
 */
final class ItemRow extends PickerRow {
  ///
  /// Creates the row with [items].
  ///
  const ItemRow(this.items);

  final List<Original> items;
}

/// How many tiles sit side by side in the picker.
const pickerColumns = 3;

///
/// The picker's rows for [originals], which come newest first: a heading
/// for each day, then that day's items in rows of [columns]. Items
/// without a date come last, under one heading.
///
List<PickerRow> pickerRows(
  List<Original> originals, {
  int columns = pickerColumns,
}) {
  final days = <LocalDate?, List<Original>>{};
  for (final item in originals) {
    final taken = item.takenAt;
    final day = taken == null ? null : LocalDate.fromDateTime(taken);
    days.putIfAbsent(day, () => []).add(item);
  }
  final undated = days.remove(null);
  final rows = <PickerRow>[];
  void addDay(LocalDate? day, List<Original> items) {
    rows.add(DayHeading(day));
    for (var i = 0; i < items.length; i += columns) {
      rows.add(ItemRow(items.sublist(i, (i + columns).clamp(0, items.length))));
    }
  }

  for (final entry in days.entries) {
    addDay(entry.key, entry.value);
  }
  if (undated != null) addDay(null, undated);
  return rows;
}

/// The height of a day's heading in the picker.
const pickerHeadingExtent = 44.0;

///
/// The height of [row] in a list [width] wide: a heading's fixed height,
/// or one square tile's width for a row of tiles.
///
double pickerRowExtent(PickerRow row, double width) => switch (row) {
  DayHeading() => pickerHeadingExtent,
  ItemRow() => width / pickerColumns,
};

///
/// The index of the row the picker should end at when it opens, for a
/// movie whose latest clips are from [day] and were cut from
/// [originalIds]: the first row holding one of those originals, otherwise
/// the last row of items taken on [day] or later. Null when there's no
/// such row.
///
int? rowToEndAt(
  List<PickerRow> rows, {
  required LocalDate day,
  Set<String> originalIds = const {},
}) {
  for (var i = 0; i < rows.length; i++) {
    final row = rows[i];
    if (row is ItemRow && row.items.any((o) => originalIds.contains(o.id))) {
      return i;
    }
  }
  int? last;
  for (var i = 0; i < rows.length; i++) {
    final row = rows[i];
    if (row is! ItemRow) continue;
    final taken = row.items.first.takenAt;
    if (taken == null) break;
    if (LocalDate.fromDateTime(taken).isBefore(day)) break;
    last = i;
  }
  return last;
}
