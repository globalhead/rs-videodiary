import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/movie.dart';
import '../../l10n/generated/app_localizations.dart';
import '../theme.dart';

///
/// Asks for a movie name, starting with [initial] selected so typing
/// replaces it. Returns the name, or null when cancelled or left blank.
///
Future<String?> showNameDialog(
  BuildContext context, {
  required String title,
  required String initial,
  required String confirm,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) =>
        _NameDialog(title: title, initial: initial, confirm: confirm),
  );
}

/* *****************************************
 *
 * The dialog behind [showNameDialog].
 *
 */
class _NameDialog extends StatefulWidget {
  ///
  /// Creates the dialog.
  ///
  const _NameDialog({
    required this.title,
    required this.initial,
    required this.confirm,
  });

  final String title;
  final String initial;
  final String confirm;

  ///
  /// Creates the state that holds the text field.
  ///
  @override
  State<_NameDialog> createState() => _NameDialogState();
}

/* *****************************************
 *
 * Holds the name field, with its text selected at the start.
 *
 */
class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.initial)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );

  ///
  /// Frees the field.
  ///
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  ///
  /// Closes with the name, unless it's blank.
  ///
  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop(name);
  }

  ///
  /// Draws the title, the field and the two buttons.
  ///
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _name,
        autofocus: true,
        maxLength: Movie.maxNameLength,
        maxLengthEnforcement: MaxLengthEnforcement.enforced,
        textCapitalization: TextCapitalization.sentences,
        style: AppText.body,
        decoration: InputDecoration(hintText: t.movieNameHint),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.cancel),
        ),
        TextButton(onPressed: _submit, child: Text(widget.confirm)),
      ],
    );
  }
}
