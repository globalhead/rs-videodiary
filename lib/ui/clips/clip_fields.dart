import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/clip.dart';
import '../../domain/local_date.dart';
import '../../l10n/generated/app_localizations.dart';
import '../common/formats.dart';
import '../library_scope.dart';
import '../theme.dart';

/* *****************************************
 *
 * The date and caption of a clip, as on the cutting and clip screens:
 * the date opens a calendar, the caption wraps up to 120 characters.
 *
 */
class ClipFields extends StatelessWidget {
  ///
  /// Creates the fields for [date] and the [caption] text.
  ///
  const ClipFields({
    super.key,
    required this.date,
    required this.onDate,
    required this.caption,
    this.onCaptionChanged,
  });

  final LocalDate date;
  final ValueChanged<LocalDate> onDate;
  final TextEditingController caption;
  final ValueChanged<String>? onCaptionChanged;

  ///
  /// Draws the date row and the caption field.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final controller = LibraryScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.date, style: AppText.title),
        const SizedBox(height: 8),
        Material(
          color: AppColors.lavender,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.lavenderBorder),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _pickDate(context, controller.today),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  const Icon(Icons.event, color: AppColors.violet, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      formatDay(date, controller.localeName),
                      style: AppText.body,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(t.caption, style: AppText.title),
        const SizedBox(height: 8),
        TextField(
          controller: caption,
          onChanged: onCaptionChanged,
          minLines: 2,
          maxLines: 4,
          maxLength: Clip.maxCaptionLength,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
          textCapitalization: TextCapitalization.sentences,
          style: AppText.body,
          decoration: InputDecoration(
            hintText: t.captionHint,
            filled: true,
            fillColor: AppColors.lavender,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.lavenderBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.lavenderBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.violet, width: 2),
            ),
          ),
        ),
      ],
    );
  }

  ///
  /// Opens the calendar at the clip's date. Any day up to a year ahead can
  /// be picked, for clips filmed on a phone with a wrong clock.
  ///
  Future<void> _pickDate(BuildContext context, LocalDate today) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: date.toDateTime(),
      firstDate: DateTime(1900),
      lastDate: today.addDays(366).toDateTime(),
    );
    if (picked != null) onDate(LocalDate.fromDateTime(picked));
  }
}
