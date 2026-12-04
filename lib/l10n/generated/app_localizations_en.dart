// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Ridiculously Simple Video Diary';

  @override
  String get moviesEmpty =>
      'No movies yet. Start one, then add clips cut from your videos and photos.';

  @override
  String get newMovie => 'New movie';

  @override
  String movieSummary(int count, String length) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips',
      one: '1 clip',
      zero: 'No clips',
    );
    return '$_temp0 · $length';
  }

  @override
  String get openClips => 'All clips';

  @override
  String get nameMovieTitle => 'Name your movie';

  @override
  String get renameMovieTitle => 'Rename movie';

  @override
  String get movieNameHint => 'Summer 2026';

  @override
  String defaultMovieName(int number) {
    return 'Movie $number';
  }

  @override
  String get create => 'Create';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get done => 'Done';

  @override
  String get clipsTitle => 'Clips';

  @override
  String get clipsEmpty =>
      'No clips yet. Cut your first one from a video or photo.';

  @override
  String get fromPhotos => 'From Photos';

  @override
  String get fromCamera => 'Camera';

  @override
  String get fromMyClips => 'From my clips';

  @override
  String get addClips => 'Add clips';

  @override
  String addCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count clips',
      one: 'Add 1 clip',
      zero: 'Add clips',
    );
    return '$_temp0';
  }

  @override
  String get alreadyInMovie => 'In this movie';

  @override
  String clipLength(int seconds) {
    return '$seconds s';
  }

  @override
  String get newClip => 'New clip';

  @override
  String clipOfCount(int index, int count) {
    return 'Clip $index of $count';
  }

  @override
  String get length => 'Length';

  @override
  String shorterOriginal(String length) {
    return 'The original is only $length long, so the clip uses all of it.';
  }

  @override
  String get dragToChoose => 'Drag the frame to choose where the clip starts.';

  @override
  String get playClip => 'Play clip';

  @override
  String get pauseClip => 'Pause';

  @override
  String get frameBack => 'One frame back';

  @override
  String get frameForward => 'One frame forward';

  @override
  String get shorter => 'Shorter';

  @override
  String get longer => 'Longer';

  @override
  String get date => 'Date';

  @override
  String get caption => 'Caption';

  @override
  String get captionHint => 'What happened?';

  @override
  String get saveClip => 'Save clip';

  @override
  String get saveAndNext => 'Save, next clip';

  @override
  String get skip => 'Skip';

  @override
  String get cutting => 'Cutting the clip…';

  @override
  String get cutFailed =>
      'That one couldn\'t be cut. Try another video or photo.';

  @override
  String get backupNoAlbum =>
      'Clip saved. Its backup copy went to Photos without an album, because the app may only add to Photos.';

  @override
  String get backupNotAllowed =>
      'Clip saved, but no backup copy went to Photos. Allow Photos access in Settings to back up clips.';

  @override
  String get clipTitle => 'Clip';

  @override
  String usedIn(String names) {
    return 'In $names';
  }

  @override
  String get usedInNothing => 'Not in any movie yet.';

  @override
  String get deleteClip => 'Delete clip';

  @override
  String get deleteClipTitle => 'Delete this clip?';

  @override
  String get deleteClipBody =>
      'It\'s deleted from the app. The backup copy in Photos stays.';

  @override
  String deleteClipBodyUsed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'It\'s also taken out of $count movies.',
      one: 'It\'s also taken out of 1 movie.',
    );
    return '$_temp0 The backup copy in Photos stays.';
  }

  @override
  String get movieEmpty =>
      'No clips yet. Add some, then drag them into the order you like.';

  @override
  String get dragHint => 'Touch and hold a clip to move it.';

  @override
  String get preview => 'Preview';

  @override
  String get render => 'Render';

  @override
  String get movieSettings => 'Movie settings';

  @override
  String get moreActions => 'More';

  @override
  String get renameMovie => 'Rename';

  @override
  String get deleteMovie => 'Delete movie';

  @override
  String get deleteMovieTitle => 'Delete this movie?';

  @override
  String get deleteMovieBody => 'Its clips stay in your clips.';

  @override
  String get editClip => 'Edit clip';

  @override
  String get removeFromMovie => 'Remove from movie';

  @override
  String clipNumber(int number) {
    return 'Clip $number';
  }

  @override
  String get showDates => 'Show dates';

  @override
  String get showCaptions => 'Show captions';

  @override
  String get position => 'Position';

  @override
  String get positionTop => 'Top';

  @override
  String get positionMiddle => 'Middle';

  @override
  String get positionBottom => 'Bottom';

  @override
  String get size => 'Size';

  @override
  String get sizeSmall => 'Small';

  @override
  String get sizeMedium => 'Medium';

  @override
  String get sizeLarge => 'Large';

  @override
  String get font => 'Font';

  @override
  String get sound => 'Sound';

  @override
  String get quality => 'Quality';

  @override
  String get only4K => '4K is offered when at least one clip is 4K.';

  @override
  String get sampleCaption => 'A day to remember';

  @override
  String get previewEmpty => 'Add clips to see a preview.';

  @override
  String previewPosition(int index, int count) {
    return '$index / $count';
  }

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String get rendering => 'Rendering your movie…';

  @override
  String get keepOpen => 'Keep the app open until it\'s done.';

  @override
  String get renderDone => 'Saved to Photos';

  @override
  String get renderDoneNoAlbum => 'Saved to Photos, without an album';

  @override
  String get renderNotSaved =>
      'Rendered, but not saved to Photos. Allow Photos access in Settings, or share it.';

  @override
  String get renderFailed =>
      'The movie couldn\'t be rendered. Please try again.';

  @override
  String get share => 'Share';

  @override
  String get stop => 'Stop';
}
