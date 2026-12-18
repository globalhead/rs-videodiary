import 'dart:io';

import 'package:flutter/material.dart';

import '../../domain/movie.dart';
import '../../l10n/generated/app_localizations.dart';
import '../library_scope.dart';
import '../theme.dart';
import 'name_dialog.dart';

/* *****************************************
 *
 * The movie actions shared by the movie's own More menu and its card's
 * menu on the home screen: rename, duplicate and delete, each asking
 * first.
 *
 */

///
/// Asks for a new name for [movie] and saves it.
///
Future<void> renameMovieAsking(BuildContext context, Movie movie) async {
  final t = AppLocalizations.of(context);
  final name = await showNameDialog(
    context,
    title: t.renameMovieTitle,
    initial: movie.name,
    confirm: t.save,
  );
  if (name == null || !context.mounted) return;
  await LibraryScope.read(context).renameMovie(movie.id, name);
}

///
/// Asks for the copy's name, the movie's name and "copy" to start with,
/// and duplicates [movie] with copies of its clips. Returns the copy, or
/// null when cancelled or when the files couldn't be copied, which a
/// note at the bottom of the screen says.
///
Future<Movie?> duplicateMovieAsking(BuildContext context, Movie movie) async {
  final t = AppLocalizations.of(context);
  final controller = LibraryScope.read(context);
  final messenger = ScaffoldMessenger.of(context);
  final name = await showNameDialog(
    context,
    title: t.duplicateMovieTitle,
    initial: t.duplicateName(movie.name),
    confirm: t.duplicate,
  );
  if (name == null || !context.mounted) return null;
  Movie? copy;
  try {
    copy = await controller.duplicateMovie(movie.id, name);
  } on FileSystemException {
    copy = null;
  }
  if (copy == null) {
    messenger.showSnackBar(SnackBar(content: Text(t.duplicateFailed)));
  }
  return copy;
}

///
/// Asks first, then deletes [movie] with its clips. Returns whether it
/// was deleted.
///
Future<bool> deleteMovieAsking(BuildContext context, Movie movie) async {
  final t = AppLocalizations.of(context);
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(t.deleteMovieTitle),
      content: Text(t.deleteMovieBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(t.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: Text(t.delete),
        ),
      ],
    ),
  );
  if (yes != true || !context.mounted) return false;
  await LibraryScope.read(context).deleteMovie(movie.id);
  return true;
}
