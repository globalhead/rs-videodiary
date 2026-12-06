import 'package:flutter/material.dart';

import '../theme.dart';

/* *****************************************
 *
 * A row of choices, one of them picked, as in the movie's settings and
 * the clip editor. Choices not in [enabled] are greyed out.
 *
 */
class ChoiceSegments<T> extends StatelessWidget {
  ///
  /// Creates the row with [options], each value with its label.
  ///
  const ChoiceSegments({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.enabled,
  });

  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;
  final Set<T>? enabled;

  ///
  /// Draws the full-width segmented row.
  ///
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: SegmentedButton<T>(
      showSelectedIcon: false,
      segments: [
        for (final e in options.entries)
          ButtonSegment<T>(
            value: e.key,
            label: Text(e.value),
            enabled: enabled?.contains(e.key) ?? true,
          ),
      ],
      selected: {value},
      onSelectionChanged: (s) => onChanged(s.first),
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: AppColors.violet,
        selectedForegroundColor: AppColors.white,
        foregroundColor: AppColors.ink,
        side: const BorderSide(color: AppColors.lavenderBorder),
        textStyle: AppText.smallStrong,
      ),
    ),
  );
}
