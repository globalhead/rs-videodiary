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
  String get speedShort => 'Speed';

  @override
  String get qualityShort => 'Quality';

  @override
  String get renderHint => 'Saves the movie to your device.';

  @override
  String get cancelSelecting => 'Cancel Selecting';

  @override
  String get delete => 'Delete';

  @override
  String get done => 'Done';

  @override
  String get fromPhotos => 'From Photos';

  @override
  String get fromCamera => 'Camera';

  @override
  String cutCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cut $count clips',
      one: 'Cut 1 clip',
      zero: 'Choose videos or photos',
    );
    return '$_temp0';
  }

  @override
  String get copyingOriginals => 'Getting your videos and photos…';

  @override
  String get copyOriginalsFailed =>
      'Those couldn\'t be read. Try again, or pick others.';

  @override
  String get limitedAccess => 'The app sees only the photos you chose.';

  @override
  String get chooseMore => 'Choose more';

  @override
  String get noAccessTitle => 'Allow access to Photos';

  @override
  String get noAccessBody =>
      'To show your videos and photos by day, and mark the ones this movie already uses, the app needs to read Photos. It never changes your originals.';

  @override
  String get openSettings => 'Open Settings';

  @override
  String get useSystemPicker => 'Pick without access';

  @override
  String get photosEmpty => 'No videos or photos to show.';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get noDate => 'No date';

  @override
  String get byDays => 'Days';

  @override
  String get byAlbums => 'Albums';

  @override
  String get collections => 'Collections';

  @override
  String get myAlbums => 'My albums';

  @override
  String get albumsEmpty => 'No albums with videos or photos.';

  @override
  String albumCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get usedHere => 'Used';

  @override
  String get kindVideo => 'Video';

  @override
  String get kindLivePhoto => 'Live Photo';

  @override
  String get kindPhoto => 'Photo';

  @override
  String get addClips => 'Add clips';

  @override
  String clipLength(String seconds) {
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
  String get editFromBase =>
      'The original isn\'t in Photos any more, so the clip can only be shortened or moved within itself.';

  @override
  String get editStartUnknown =>
      'This clip was cut before the app remembered where it starts, so find the part again.';

  @override
  String get saveChanges => 'Save changes';

  @override
  String get picture => 'Picture';

  @override
  String get rotate => 'Rotate';

  @override
  String get flip => 'Flip';

  @override
  String get brightness => 'Brightness';

  @override
  String get contrast => 'Contrast';

  @override
  String get saturation => 'Saturation';

  @override
  String get brilliance => 'Brilliance';

  @override
  String get vibrance => 'Vibrance';

  @override
  String get vignette => 'Vignette';

  @override
  String get cover => 'Cover';

  @override
  String get chooseCover => 'Choose';

  @override
  String get chooseCoverTitle => 'Choose a cover';

  @override
  String get coverEmpty =>
      'Once the movie has clips, you can choose one as its cover. Until then the home screen shows the movie\'s name.';

  @override
  String get appSettings => 'Settings';

  @override
  String get saveClipsToPhotos => 'Save clips to Photos';

  @override
  String saveClipsToPhotosHint(String album) {
    return 'Each new clip is also saved to the album “$album” in Photos.';
  }

  @override
  String get saveClipsNeedsAccess =>
      'To save clips to an album, allow the app to use Photos in Settings.';

  @override
  String get storage => 'Storage';

  @override
  String get storageCounting => 'Counting…';

  @override
  String storageApp(String app) {
    return 'This app uses $app.';
  }

  @override
  String storageUsed(String app, String free, String total) {
    return 'This app uses $app. $free free of $total.';
  }

  @override
  String get soundEffects => 'Sound effects';

  @override
  String get noOtherMovies =>
      'There are no other movies to copy this clip to yet.';

  @override
  String get effectsForPhotos => 'Effects are for photos.';

  @override
  String get clipIsPhoto => 'Photo';

  @override
  String get clipIsVideo => 'Video';

  @override
  String get clipIsLive => 'Live Photo';

  @override
  String get liveAsVideo => 'Video';

  @override
  String get liveAsPhoto => 'Photo';

  @override
  String get frameWhole => 'Whole picture';

  @override
  String get frameFill => 'Fill frame';

  @override
  String get fillHint =>
      'Drag the picture to move it. Pinch, or use the slider, to enlarge it.';

  @override
  String get enlarge => 'Enlarge';

  @override
  String get moveLeft => 'Move picture left';

  @override
  String get moveRight => 'Move picture right';

  @override
  String get moveUp => 'Move picture up';

  @override
  String get moveDown => 'Move picture down';

  @override
  String get photoEffect => 'Effect';

  @override
  String get effectNone => 'None';

  @override
  String get effectBounceIn => 'Bounce intro';

  @override
  String get effectShakeLeftRightIn => 'Shake left–right intro';

  @override
  String get effectShakeUpDownIn => 'Shake up–down intro';

  @override
  String get effectBounceIntoCameraIn => 'Camera bounce intro';

  @override
  String get effectExpandIn => 'Expand in';

  @override
  String get effectSwipeInLeft => 'Swipe in left';

  @override
  String get effectSwipeInRight => 'Swipe in right';

  @override
  String get effectSpinIn => 'Spin in';

  @override
  String get effectSwipeInFromAbove => 'Swipe in from above';

  @override
  String get effectSwipeInFromBelow => 'Swipe in from below';

  @override
  String get effectWiggle => 'Wiggle';

  @override
  String get photoSound => 'Sound';

  @override
  String get soundsForPhotos => 'Sounds are for photos.';

  @override
  String get soundHint =>
      'Tap a sound to hear it. It plays in the movie as the photo comes in.';

  @override
  String get soundMatchEffect => 'Match effect';

  @override
  String get soundWhoosh => 'Whoosh';

  @override
  String get soundPop => 'Pop';

  @override
  String get soundBoing => 'Boing';

  @override
  String get soundDing => 'Ding';

  @override
  String get soundClick => 'Click';

  @override
  String get soundChime => 'Chime';

  @override
  String get soundThump => 'Thump';

  @override
  String get soundSparkle => 'Sparkle';

  @override
  String get volume => 'Volume';

  @override
  String get reset => 'Reset';

  @override
  String get toolText => 'Text';

  @override
  String get textStyle => 'Text style';

  @override
  String get sameAsMovie => 'Use the movie\'s';

  @override
  String get gettingOriginal => 'Getting the original…';

  @override
  String get editFailed => 'The clip couldn\'t be opened for editing.';

  @override
  String get playVideo => 'Play the whole video';

  @override
  String get preview => 'Preview';

  @override
  String get stopPreview => 'Stop';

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
  String get clipTitle => 'Clip';

  @override
  String get deleteClip => 'Delete clip';

  @override
  String get deleteClipTitle => 'Delete this clip?';

  @override
  String get deleteClipBody =>
      'It\'s deleted from this movie. The original in Photos stays.';

  @override
  String get movieEmpty =>
      'No clips yet. Add some, then drag them into the order you like.';

  @override
  String get select => 'Select';

  @override
  String get selectClips => 'Select clips';

  @override
  String selectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips selected',
      one: '1 clip selected',
    );
    return '$_temp0';
  }

  @override
  String get selectAll => 'Select all';

  @override
  String get deselectAll => 'Deselect all';

  @override
  String get deleteSelected => 'Delete selected clips';

  @override
  String deleteSelectedTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count clips?',
      one: 'Delete this clip?',
    );
    return '$_temp0';
  }

  @override
  String deleteSelectedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'They\'re deleted from this movie. The originals in Photos stay.',
      one: 'It\'s deleted from this movie. The original in Photos stays.',
    );
    return '$_temp0';
  }

  @override
  String get render => 'Render';

  @override
  String get movieSettings => 'Movie settings';

  @override
  String get moreActions => 'More';

  @override
  String get renameMovie => 'Rename';

  @override
  String get duplicateMovie => 'Duplicate';

  @override
  String get duplicateMovieTitle => 'Duplicate movie';

  @override
  String duplicateName(String name) {
    return '$name copy';
  }

  @override
  String get duplicate => 'Duplicate';

  @override
  String get duplicateFailed => 'The movie couldn\'t be duplicated.';

  @override
  String get deleteMovie => 'Delete movie';

  @override
  String get deleteMovieTitle => 'Delete this movie?';

  @override
  String get deleteMovieBody =>
      'Its clips are deleted with it. The originals in Photos stay.';

  @override
  String get editClip => 'Edit clip';

  @override
  String get postToMovie => 'Copy to other movies';

  @override
  String get postToMovieTitle => 'Copy to which movies?';

  @override
  String postCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Copy to $count movies',
      one: 'Copy to 1 movie',
      zero: 'Copy',
    );
    return '$_temp0';
  }

  @override
  String postedTo(String name) {
    return 'Copied to $name';
  }

  @override
  String postedToCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Copied to $count movies',
      one: 'Copied to 1 movie',
    );
    return '$_temp0';
  }

  @override
  String get postFailed => 'The clip couldn\'t be copied.';

  @override
  String get showDates => 'Show dates';

  @override
  String get showCaptions => 'Show captions';

  @override
  String get datePill => 'Grey pill behind the date';

  @override
  String get pillNone => 'None';

  @override
  String get pillLight => 'Light';

  @override
  String get pillMedium => 'Medium';

  @override
  String get pillStrong => 'Strong';

  @override
  String get position => 'Position';

  @override
  String get positionTop => 'Top';

  @override
  String get positionMiddle => 'Middle';

  @override
  String get positionBottom => 'Bottom';

  @override
  String get alignLeft => 'Left';

  @override
  String get alignCenter => 'Center';

  @override
  String get alignRight => 'Right';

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
  String get soundOff => 'Sound off';

  @override
  String get noSoundInClip => 'No sound in this clip';

  @override
  String get orientation => 'Orientation';

  @override
  String get landscape => 'Landscape';

  @override
  String get portrait => 'Portrait';

  @override
  String get playbackSpeed => 'Playback speed';

  @override
  String get beat => 'Beat';

  @override
  String get beatOff => 'Off';

  @override
  String get beatKick => 'Kick drum';

  @override
  String get beatSnare => 'Snare';

  @override
  String get beatClap => 'Clap';

  @override
  String get beatHiHat => 'Hi-hat';

  @override
  String get beatRimshot => 'Rimshot';

  @override
  String get beatWoodBlock => 'Wood block';

  @override
  String get beatCowbell => 'Cowbell';

  @override
  String get beatConga => 'Conga';

  @override
  String get beatHint =>
      'A beat works best with movies where all clips have the same length. The beat may be off slightly in the preview, but will be accurate after rendering the movie.';

  @override
  String beatMisfits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count clips don\'t fit the beat.',
      one: '1 clip doesn\'t fit the beat.',
    );
    return '$_temp0';
  }

  @override
  String movieLengthNormal(String length) {
    return 'At normal speed the movie is $length long.';
  }

  @override
  String movieLengthAtSpeed(String length) {
    return 'At this speed the movie will be $length long.';
  }

  @override
  String renderSpeed(String speed, String length) {
    return 'At $speed speed · $length';
  }

  @override
  String get quality => 'Movie quality';

  @override
  String get renderQualityTitle => 'Render in which quality?';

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
  String get renderDone => 'Saved to your camera roll';

  @override
  String get renderNotSaved =>
      'Rendered, but not saved. Allow adding to Photos in Settings, or share it.';

  @override
  String get renderFailed =>
      'The movie couldn\'t be rendered. Please try again.';

  @override
  String renderErrorCode(String code) {
    return 'Error code: $code';
  }

  @override
  String get share => 'Share';

  @override
  String get stop => 'Stop';
}
