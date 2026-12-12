import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// Full app name, shown at the top of the home screen.
  ///
  /// In en, this message translates to:
  /// **'Ridiculously Simple Video Diary'**
  String get appName;

  /// No description provided for @moviesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No movies yet. Start one, then add clips cut from your videos and photos.'**
  String get moviesEmpty;

  /// No description provided for @newMovie.
  ///
  /// In en, this message translates to:
  /// **'New movie'**
  String get newMovie;

  /// No description provided for @movieSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No clips} =1{1 clip} other{{count} clips}} · {length}'**
  String movieSummary(int count, String length);

  /// No description provided for @nameMovieTitle.
  ///
  /// In en, this message translates to:
  /// **'Name your movie'**
  String get nameMovieTitle;

  /// No description provided for @renameMovieTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename movie'**
  String get renameMovieTitle;

  /// Example name in the empty name field.
  ///
  /// In en, this message translates to:
  /// **'Summer 2026'**
  String get movieNameHint;

  /// No description provided for @defaultMovieName.
  ///
  /// In en, this message translates to:
  /// **'Movie {number}'**
  String defaultMovieName(int number);

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Short name of the playback speed setting, under its tool button.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get speedShort;

  /// Short name of the movie quality setting, under its tool button.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get qualityShort;

  /// Small hint under the Render button on the clip grid.
  ///
  /// In en, this message translates to:
  /// **'Saves the movie to your device.'**
  String get renderHint;

  /// Leaves select mode in the movie's clip grid without doing anything to the chosen clips.
  ///
  /// In en, this message translates to:
  /// **'Cancel Selecting'**
  String get cancelSelecting;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @fromPhotos.
  ///
  /// In en, this message translates to:
  /// **'From Photos'**
  String get fromPhotos;

  /// No description provided for @fromCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get fromCamera;

  /// No description provided for @cutCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Choose videos or photos} =1{Cut 1 clip} other{Cut {count} clips}}'**
  String cutCount(int count);

  /// No description provided for @copyingOriginals.
  ///
  /// In en, this message translates to:
  /// **'Getting your videos and photos…'**
  String get copyingOriginals;

  /// No description provided for @copyOriginalsFailed.
  ///
  /// In en, this message translates to:
  /// **'Those couldn\'t be read. Try again, or pick others.'**
  String get copyOriginalsFailed;

  /// No description provided for @limitedAccess.
  ///
  /// In en, this message translates to:
  /// **'The app sees only the photos you chose.'**
  String get limitedAccess;

  /// No description provided for @chooseMore.
  ///
  /// In en, this message translates to:
  /// **'Choose more'**
  String get chooseMore;

  /// No description provided for @noAccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow access to Photos'**
  String get noAccessTitle;

  /// No description provided for @noAccessBody.
  ///
  /// In en, this message translates to:
  /// **'To show your videos and photos by day, and mark the ones this movie already uses, the app needs to read Photos. It never changes your originals.'**
  String get noAccessBody;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get openSettings;

  /// No description provided for @useSystemPicker.
  ///
  /// In en, this message translates to:
  /// **'Pick without access'**
  String get useSystemPicker;

  /// No description provided for @photosEmpty.
  ///
  /// In en, this message translates to:
  /// **'No videos or photos to show.'**
  String get photosEmpty;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @noDate.
  ///
  /// In en, this message translates to:
  /// **'No date'**
  String get noDate;

  /// No description provided for @byDays.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get byDays;

  /// No description provided for @byAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get byAlbums;

  /// No description provided for @collections.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get collections;

  /// No description provided for @myAlbums.
  ///
  /// In en, this message translates to:
  /// **'My albums'**
  String get myAlbums;

  /// No description provided for @albumsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No albums with videos or photos.'**
  String get albumsEmpty;

  /// No description provided for @albumCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String albumCount(int count);

  /// Mark on a picker tile whose original this movie already uses.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get usedHere;

  /// No description provided for @kindVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get kindVideo;

  /// No description provided for @kindLivePhoto.
  ///
  /// In en, this message translates to:
  /// **'Live Photo'**
  String get kindLivePhoto;

  /// No description provided for @kindPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get kindPhoto;

  /// No description provided for @addClips.
  ///
  /// In en, this message translates to:
  /// **'Add clips'**
  String get addClips;

  /// No description provided for @clipLength.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String clipLength(String seconds);

  /// No description provided for @newClip.
  ///
  /// In en, this message translates to:
  /// **'New clip'**
  String get newClip;

  /// No description provided for @clipOfCount.
  ///
  /// In en, this message translates to:
  /// **'Clip {index} of {count}'**
  String clipOfCount(int index, int count);

  /// No description provided for @length.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get length;

  /// No description provided for @shorterOriginal.
  ///
  /// In en, this message translates to:
  /// **'The original is only {length} long, so the clip uses all of it.'**
  String shorterOriginal(String length);

  /// No description provided for @editFromBase.
  ///
  /// In en, this message translates to:
  /// **'The original isn\'t in Photos any more, so the clip can only be shortened or moved within itself.'**
  String get editFromBase;

  /// No description provided for @editStartUnknown.
  ///
  /// In en, this message translates to:
  /// **'This clip was cut before the app remembered where it starts, so find the part again.'**
  String get editStartUnknown;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get saveChanges;

  /// No description provided for @picture.
  ///
  /// In en, this message translates to:
  /// **'Picture'**
  String get picture;

  /// No description provided for @rotate.
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get rotate;

  /// No description provided for @flip.
  ///
  /// In en, this message translates to:
  /// **'Flip'**
  String get flip;

  /// No description provided for @brightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get brightness;

  /// The tool and slider for how far light and dark parts are pulled apart.
  ///
  /// In en, this message translates to:
  /// **'Contrast'**
  String get contrast;

  /// The tool and slider for how strong all colours are.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get saturation;

  /// The tool and slider that brightens dark parts while leaving highlights alone.
  ///
  /// In en, this message translates to:
  /// **'Brilliance'**
  String get brilliance;

  /// The tool and slider for how strong muted colours are, leaving strong ones be.
  ///
  /// In en, this message translates to:
  /// **'Vibrance'**
  String get vibrance;

  /// The tool and slider that darkens the corners of the picture.
  ///
  /// In en, this message translates to:
  /// **'Vignette'**
  String get vignette;

  /// No description provided for @cover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get cover;

  /// No description provided for @chooseCover.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get chooseCover;

  /// No description provided for @chooseCoverTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a cover'**
  String get chooseCoverTitle;

  /// No description provided for @coverEmpty.
  ///
  /// In en, this message translates to:
  /// **'Once the movie has clips, you can choose one as its cover. Until then the home screen shows the movie\'s name.'**
  String get coverEmpty;

  /// No description provided for @appSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get appSettings;

  /// No description provided for @saveClipsToPhotos.
  ///
  /// In en, this message translates to:
  /// **'Save clips to Photos'**
  String get saveClipsToPhotos;

  /// No description provided for @saveClipsToPhotosHint.
  ///
  /// In en, this message translates to:
  /// **'Each new clip is also saved to the album “{album}” in Photos.'**
  String saveClipsToPhotosHint(String album);

  /// No description provided for @saveClipsNeedsAccess.
  ///
  /// In en, this message translates to:
  /// **'To save clips to an album, allow the app to use Photos in Settings.'**
  String get saveClipsNeedsAccess;

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storage;

  /// No description provided for @storageCounting.
  ///
  /// In en, this message translates to:
  /// **'Counting…'**
  String get storageCounting;

  /// No description provided for @storageApp.
  ///
  /// In en, this message translates to:
  /// **'This app uses {app}.'**
  String storageApp(String app);

  /// No description provided for @storageUsed.
  ///
  /// In en, this message translates to:
  /// **'This app uses {app}. {free} free of {total}.'**
  String storageUsed(String app, String free, String total);

  /// No description provided for @soundEffects.
  ///
  /// In en, this message translates to:
  /// **'Sound effects'**
  String get soundEffects;

  /// No description provided for @noOtherMovies.
  ///
  /// In en, this message translates to:
  /// **'There are no other movies to copy this clip to yet.'**
  String get noOtherMovies;

  /// No description provided for @effectsForPhotos.
  ///
  /// In en, this message translates to:
  /// **'Effects are for photos.'**
  String get effectsForPhotos;

  /// No description provided for @clipIsPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get clipIsPhoto;

  /// No description provided for @clipIsVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get clipIsVideo;

  /// No description provided for @clipIsLive.
  ///
  /// In en, this message translates to:
  /// **'Live Photo'**
  String get clipIsLive;

  /// No description provided for @liveAsVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get liveAsVideo;

  /// No description provided for @liveAsPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get liveAsPhoto;

  /// No description provided for @frameWhole.
  ///
  /// In en, this message translates to:
  /// **'Whole picture'**
  String get frameWhole;

  /// No description provided for @frameFill.
  ///
  /// In en, this message translates to:
  /// **'Fill frame'**
  String get frameFill;

  /// No description provided for @fillHint.
  ///
  /// In en, this message translates to:
  /// **'Drag the picture to move it. Pinch, or use the slider, to enlarge it.'**
  String get fillHint;

  /// No description provided for @enlarge.
  ///
  /// In en, this message translates to:
  /// **'Enlarge'**
  String get enlarge;

  /// No description provided for @moveLeft.
  ///
  /// In en, this message translates to:
  /// **'Move picture left'**
  String get moveLeft;

  /// No description provided for @moveRight.
  ///
  /// In en, this message translates to:
  /// **'Move picture right'**
  String get moveRight;

  /// No description provided for @moveUp.
  ///
  /// In en, this message translates to:
  /// **'Move picture up'**
  String get moveUp;

  /// No description provided for @moveDown.
  ///
  /// In en, this message translates to:
  /// **'Move picture down'**
  String get moveDown;

  /// No description provided for @photoEffect.
  ///
  /// In en, this message translates to:
  /// **'Effect'**
  String get photoEffect;

  /// No description provided for @effectNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get effectNone;

  /// A photo effect: bounces at the start, then stays still.
  ///
  /// In en, this message translates to:
  /// **'Bounce intro'**
  String get effectBounceIn;

  /// A photo effect: shakes left and right at the start, then stays still.
  ///
  /// In en, this message translates to:
  /// **'Shake left–right intro'**
  String get effectShakeLeftRightIn;

  /// A photo effect: shakes up and down at the start, then stays still.
  ///
  /// In en, this message translates to:
  /// **'Shake up–down intro'**
  String get effectShakeUpDownIn;

  /// A photo effect: springs towards the camera at the start, then stays still.
  ///
  /// In en, this message translates to:
  /// **'Camera bounce intro'**
  String get effectBounceIntoCameraIn;

  /// A photo effect: grows from the middle to the whole frame, then stays still.
  ///
  /// In en, this message translates to:
  /// **'Expand in'**
  String get effectExpandIn;

  /// A photo effect: sweeps in fast from the right edge, moving left, then stays still.
  ///
  /// In en, this message translates to:
  /// **'Swipe in left'**
  String get effectSwipeInLeft;

  /// A photo effect: sweeps in fast from the left edge, moving right, then stays still.
  ///
  /// In en, this message translates to:
  /// **'Swipe in right'**
  String get effectSwipeInRight;

  /// A photo effect: grows from the middle while turning once, then stays still.
  ///
  /// In en, this message translates to:
  /// **'Spin in'**
  String get effectSpinIn;

  /// A photo effect: sweeps in fast from the top edge, then stays still.
  ///
  /// In en, this message translates to:
  /// **'Swipe in from above'**
  String get effectSwipeInFromAbove;

  /// A photo effect: sweeps in fast from the bottom edge, then stays still.
  ///
  /// In en, this message translates to:
  /// **'Swipe in from below'**
  String get effectSwipeInFromBelow;

  /// No description provided for @effectWiggle.
  ///
  /// In en, this message translates to:
  /// **'Wiggle'**
  String get effectWiggle;

  /// A photo clip's short sound, such as a whoosh or a ding.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get photoSound;

  /// No description provided for @soundsForPhotos.
  ///
  /// In en, this message translates to:
  /// **'Sounds are for photos.'**
  String get soundsForPhotos;

  /// No description provided for @soundHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a sound to hear it. It plays in the movie as the photo comes in.'**
  String get soundHint;

  /// Picks the sound that suits the photo's effect.
  ///
  /// In en, this message translates to:
  /// **'Match effect'**
  String get soundMatchEffect;

  /// No description provided for @soundWhoosh.
  ///
  /// In en, this message translates to:
  /// **'Whoosh'**
  String get soundWhoosh;

  /// No description provided for @soundPop.
  ///
  /// In en, this message translates to:
  /// **'Pop'**
  String get soundPop;

  /// No description provided for @soundBoing.
  ///
  /// In en, this message translates to:
  /// **'Boing'**
  String get soundBoing;

  /// No description provided for @soundDing.
  ///
  /// In en, this message translates to:
  /// **'Ding'**
  String get soundDing;

  /// No description provided for @soundClick.
  ///
  /// In en, this message translates to:
  /// **'Click'**
  String get soundClick;

  /// No description provided for @soundChime.
  ///
  /// In en, this message translates to:
  /// **'Chime'**
  String get soundChime;

  /// No description provided for @soundThump.
  ///
  /// In en, this message translates to:
  /// **'Thump'**
  String get soundThump;

  /// No description provided for @soundSparkle.
  ///
  /// In en, this message translates to:
  /// **'Sparkle'**
  String get soundSparkle;

  /// No description provided for @volume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get volume;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @toolText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get toolText;

  /// No description provided for @textStyle.
  ///
  /// In en, this message translates to:
  /// **'Text style'**
  String get textStyle;

  /// No description provided for @sameAsMovie.
  ///
  /// In en, this message translates to:
  /// **'Use the movie\'s'**
  String get sameAsMovie;

  /// No description provided for @gettingOriginal.
  ///
  /// In en, this message translates to:
  /// **'Getting the original…'**
  String get gettingOriginal;

  /// No description provided for @editFailed.
  ///
  /// In en, this message translates to:
  /// **'The clip couldn\'t be opened for editing.'**
  String get editFailed;

  /// No description provided for @playVideo.
  ///
  /// In en, this message translates to:
  /// **'Play the whole video'**
  String get playVideo;

  /// No description provided for @preview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get preview;

  /// No description provided for @stopPreview.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stopPreview;

  /// No description provided for @pauseClip.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pauseClip;

  /// No description provided for @frameBack.
  ///
  /// In en, this message translates to:
  /// **'One frame back'**
  String get frameBack;

  /// No description provided for @frameForward.
  ///
  /// In en, this message translates to:
  /// **'One frame forward'**
  String get frameForward;

  /// No description provided for @shorter.
  ///
  /// In en, this message translates to:
  /// **'Shorter'**
  String get shorter;

  /// No description provided for @longer.
  ///
  /// In en, this message translates to:
  /// **'Longer'**
  String get longer;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @caption.
  ///
  /// In en, this message translates to:
  /// **'Caption'**
  String get caption;

  /// No description provided for @captionHint.
  ///
  /// In en, this message translates to:
  /// **'What happened?'**
  String get captionHint;

  /// No description provided for @saveClip.
  ///
  /// In en, this message translates to:
  /// **'Save clip'**
  String get saveClip;

  /// No description provided for @saveAndNext.
  ///
  /// In en, this message translates to:
  /// **'Save, next clip'**
  String get saveAndNext;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @cutting.
  ///
  /// In en, this message translates to:
  /// **'Cutting the clip…'**
  String get cutting;

  /// No description provided for @cutFailed.
  ///
  /// In en, this message translates to:
  /// **'That one couldn\'t be cut. Try another video or photo.'**
  String get cutFailed;

  /// No description provided for @clipTitle.
  ///
  /// In en, this message translates to:
  /// **'Clip'**
  String get clipTitle;

  /// No description provided for @deleteClip.
  ///
  /// In en, this message translates to:
  /// **'Delete clip'**
  String get deleteClip;

  /// No description provided for @deleteClipTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this clip?'**
  String get deleteClipTitle;

  /// No description provided for @deleteClipBody.
  ///
  /// In en, this message translates to:
  /// **'It\'s deleted from this movie. The original in Photos stays.'**
  String get deleteClipBody;

  /// No description provided for @movieEmpty.
  ///
  /// In en, this message translates to:
  /// **'No clips yet. Add some, then drag them into the order you like.'**
  String get movieEmpty;

  /// No description provided for @select.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get select;

  /// No description provided for @selectClips.
  ///
  /// In en, this message translates to:
  /// **'Select clips'**
  String get selectClips;

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 clip selected} other{{count} clips selected}}'**
  String selectedCount(int count);

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @deselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect all'**
  String get deselectAll;

  /// Tooltip of the delete button in select mode on the clip grid.
  ///
  /// In en, this message translates to:
  /// **'Delete selected clips'**
  String get deleteSelected;

  /// No description provided for @deleteSelectedTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Delete this clip?} other{Delete {count} clips?}}'**
  String deleteSelectedTitle(int count);

  /// No description provided for @deleteSelectedBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{It\'s deleted from this movie. The original in Photos stays.} other{They\'re deleted from this movie. The originals in Photos stay.}}'**
  String deleteSelectedBody(int count);

  /// No description provided for @render.
  ///
  /// In en, this message translates to:
  /// **'Render'**
  String get render;

  /// No description provided for @movieSettings.
  ///
  /// In en, this message translates to:
  /// **'Movie settings'**
  String get movieSettings;

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get moreActions;

  /// No description provided for @renameMovie.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get renameMovie;

  /// No description provided for @duplicateMovie.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicateMovie;

  /// No description provided for @duplicateMovieTitle.
  ///
  /// In en, this message translates to:
  /// **'Duplicate movie'**
  String get duplicateMovieTitle;

  /// No description provided for @duplicateName.
  ///
  /// In en, this message translates to:
  /// **'{name} copy'**
  String duplicateName(String name);

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @duplicateFailed.
  ///
  /// In en, this message translates to:
  /// **'The movie couldn\'t be duplicated.'**
  String get duplicateFailed;

  /// No description provided for @deleteMovie.
  ///
  /// In en, this message translates to:
  /// **'Delete movie'**
  String get deleteMovie;

  /// No description provided for @deleteMovieTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this movie?'**
  String get deleteMovieTitle;

  /// No description provided for @deleteMovieBody.
  ///
  /// In en, this message translates to:
  /// **'Its clips are deleted with it. The originals in Photos stay.'**
  String get deleteMovieBody;

  /// No description provided for @editClip.
  ///
  /// In en, this message translates to:
  /// **'Edit clip'**
  String get editClip;

  /// No description provided for @postToMovie.
  ///
  /// In en, this message translates to:
  /// **'Copy to other movies'**
  String get postToMovie;

  /// No description provided for @postToMovieTitle.
  ///
  /// In en, this message translates to:
  /// **'Copy to which movies?'**
  String get postToMovieTitle;

  /// No description provided for @postCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Copy} =1{Copy to 1 movie} other{Copy to {count} movies}}'**
  String postCount(int count);

  /// No description provided for @postedTo.
  ///
  /// In en, this message translates to:
  /// **'Copied to {name}'**
  String postedTo(String name);

  /// No description provided for @postedToCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Copied to 1 movie} other{Copied to {count} movies}}'**
  String postedToCount(int count);

  /// No description provided for @postFailed.
  ///
  /// In en, this message translates to:
  /// **'The clip couldn\'t be copied.'**
  String get postFailed;

  /// No description provided for @showDates.
  ///
  /// In en, this message translates to:
  /// **'Show dates'**
  String get showDates;

  /// No description provided for @showCaptions.
  ///
  /// In en, this message translates to:
  /// **'Show captions'**
  String get showCaptions;

  /// Heading of the choice of a translucent grey pill behind the date, which sets it apart from the picture.
  ///
  /// In en, this message translates to:
  /// **'Grey pill behind the date'**
  String get datePill;

  /// No description provided for @pillNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get pillNone;

  /// No description provided for @pillLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get pillLight;

  /// No description provided for @pillMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get pillMedium;

  /// No description provided for @pillStrong.
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get pillStrong;

  /// No description provided for @position.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get position;

  /// No description provided for @positionTop.
  ///
  /// In en, this message translates to:
  /// **'Top'**
  String get positionTop;

  /// No description provided for @positionMiddle.
  ///
  /// In en, this message translates to:
  /// **'Middle'**
  String get positionMiddle;

  /// No description provided for @positionBottom.
  ///
  /// In en, this message translates to:
  /// **'Bottom'**
  String get positionBottom;

  /// No description provided for @alignLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get alignLeft;

  /// No description provided for @alignCenter.
  ///
  /// In en, this message translates to:
  /// **'Center'**
  String get alignCenter;

  /// No description provided for @alignRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get alignRight;

  /// No description provided for @size.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get size;

  /// No description provided for @sizeSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get sizeSmall;

  /// No description provided for @sizeMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get sizeMedium;

  /// No description provided for @sizeLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get sizeLarge;

  /// No description provided for @font.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get font;

  /// No description provided for @sound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get sound;

  /// No description provided for @soundOff.
  ///
  /// In en, this message translates to:
  /// **'Sound off'**
  String get soundOff;

  /// No description provided for @noSoundInClip.
  ///
  /// In en, this message translates to:
  /// **'No sound in this clip'**
  String get noSoundInClip;

  /// No description provided for @orientation.
  ///
  /// In en, this message translates to:
  /// **'Orientation'**
  String get orientation;

  /// No description provided for @landscape.
  ///
  /// In en, this message translates to:
  /// **'Landscape'**
  String get landscape;

  /// No description provided for @portrait.
  ///
  /// In en, this message translates to:
  /// **'Portrait'**
  String get portrait;

  /// No description provided for @playbackSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get playbackSpeed;

  /// A drum beat laid under the whole movie, one hit every chosen number of seconds.
  ///
  /// In en, this message translates to:
  /// **'Beat'**
  String get beat;

  /// No description provided for @beatOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get beatOff;

  /// One of the percussion sounds a movie's beat can use.
  ///
  /// In en, this message translates to:
  /// **'Kick drum'**
  String get beatKick;

  /// No description provided for @beatSnare.
  ///
  /// In en, this message translates to:
  /// **'Snare'**
  String get beatSnare;

  /// No description provided for @beatClap.
  ///
  /// In en, this message translates to:
  /// **'Clap'**
  String get beatClap;

  /// No description provided for @beatHiHat.
  ///
  /// In en, this message translates to:
  /// **'Hi-hat'**
  String get beatHiHat;

  /// No description provided for @beatRimshot.
  ///
  /// In en, this message translates to:
  /// **'Rimshot'**
  String get beatRimshot;

  /// No description provided for @beatWoodBlock.
  ///
  /// In en, this message translates to:
  /// **'Wood block'**
  String get beatWoodBlock;

  /// No description provided for @beatCowbell.
  ///
  /// In en, this message translates to:
  /// **'Cowbell'**
  String get beatCowbell;

  /// No description provided for @beatConga.
  ///
  /// In en, this message translates to:
  /// **'Conga'**
  String get beatConga;

  /// No description provided for @beatHint.
  ///
  /// In en, this message translates to:
  /// **'A beat works best with movies where all clips have the same length. The beat may be off slightly in the preview, but will be accurate after rendering the movie.'**
  String get beatHint;

  /// No description provided for @beatMisfits.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 clip doesn\'t fit the beat.} other{{count} clips don\'t fit the beat.}}'**
  String beatMisfits(int count);

  /// No description provided for @movieLengthNormal.
  ///
  /// In en, this message translates to:
  /// **'At normal speed the movie is {length} long.'**
  String movieLengthNormal(String length);

  /// No description provided for @movieLengthAtSpeed.
  ///
  /// In en, this message translates to:
  /// **'At this speed the movie will be {length} long.'**
  String movieLengthAtSpeed(String length);

  /// No description provided for @renderSpeed.
  ///
  /// In en, this message translates to:
  /// **'At {speed} speed · {length}'**
  String renderSpeed(String speed, String length);

  /// No description provided for @quality.
  ///
  /// In en, this message translates to:
  /// **'Movie quality'**
  String get quality;

  /// No description provided for @renderQualityTitle.
  ///
  /// In en, this message translates to:
  /// **'Render in which quality?'**
  String get renderQualityTitle;

  /// No description provided for @only4K.
  ///
  /// In en, this message translates to:
  /// **'4K is offered when at least one clip is 4K.'**
  String get only4K;

  /// Example caption in the font list and settings preview.
  ///
  /// In en, this message translates to:
  /// **'A day to remember'**
  String get sampleCaption;

  /// No description provided for @previewEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add clips to see a preview.'**
  String get previewEmpty;

  /// No description provided for @previewPosition.
  ///
  /// In en, this message translates to:
  /// **'{index} / {count}'**
  String previewPosition(int index, int count);

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @rendering.
  ///
  /// In en, this message translates to:
  /// **'Rendering your movie…'**
  String get rendering;

  /// No description provided for @keepOpen.
  ///
  /// In en, this message translates to:
  /// **'Keep the app open until it\'s done.'**
  String get keepOpen;

  /// No description provided for @renderDone.
  ///
  /// In en, this message translates to:
  /// **'Saved to your camera roll'**
  String get renderDone;

  /// No description provided for @renderNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Rendered, but not saved. Allow adding to Photos in Settings, or share it.'**
  String get renderNotSaved;

  /// No description provided for @renderFailed.
  ///
  /// In en, this message translates to:
  /// **'The movie couldn\'t be rendered. Please try again.'**
  String get renderFailed;

  /// Shown small under a failed render, so a screenshot says what went wrong.
  ///
  /// In en, this message translates to:
  /// **'Error code: {code}'**
  String renderErrorCode(String code);

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
