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

  /// Button on the home screen that opens the clip library.
  ///
  /// In en, this message translates to:
  /// **'All clips'**
  String get openClips;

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

  /// No description provided for @clipsTitle.
  ///
  /// In en, this message translates to:
  /// **'Clips'**
  String get clipsTitle;

  /// No description provided for @clipsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No clips yet. Cut your first one from a video or photo.'**
  String get clipsEmpty;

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

  /// No description provided for @fromMyClips.
  ///
  /// In en, this message translates to:
  /// **'From my clips'**
  String get fromMyClips;

  /// No description provided for @addClips.
  ///
  /// In en, this message translates to:
  /// **'Add clips'**
  String get addClips;

  /// No description provided for @addCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Add clips} =1{Add 1 clip} other{Add {count} clips}}'**
  String addCount(int count);

  /// Label on a library tile whose clip is already in the movie.
  ///
  /// In en, this message translates to:
  /// **'In this movie'**
  String get alreadyInMovie;

  /// No description provided for @clipLength.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String clipLength(int seconds);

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

  /// No description provided for @dragToChoose.
  ///
  /// In en, this message translates to:
  /// **'Drag the frame to choose where the clip starts.'**
  String get dragToChoose;

  /// No description provided for @playClip.
  ///
  /// In en, this message translates to:
  /// **'Play clip'**
  String get playClip;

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

  /// No description provided for @backupNoAlbum.
  ///
  /// In en, this message translates to:
  /// **'Clip saved. Its backup copy went to Photos without an album, because the app may only add to Photos.'**
  String get backupNoAlbum;

  /// No description provided for @backupNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'Clip saved, but no backup copy went to Photos. Allow Photos access in Settings to back up clips.'**
  String get backupNotAllowed;

  /// No description provided for @clipTitle.
  ///
  /// In en, this message translates to:
  /// **'Clip'**
  String get clipTitle;

  /// No description provided for @usedIn.
  ///
  /// In en, this message translates to:
  /// **'In {names}'**
  String usedIn(String names);

  /// No description provided for @usedInNothing.
  ///
  /// In en, this message translates to:
  /// **'Not in any movie yet.'**
  String get usedInNothing;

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
  /// **'It\'s deleted from the app. The backup copy in Photos stays.'**
  String get deleteClipBody;

  /// No description provided for @deleteClipBodyUsed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{It\'s also taken out of 1 movie.} other{It\'s also taken out of {count} movies.}} The backup copy in Photos stays.'**
  String deleteClipBodyUsed(int count);

  /// No description provided for @movieEmpty.
  ///
  /// In en, this message translates to:
  /// **'No clips yet. Add some, then drag them into the order you like.'**
  String get movieEmpty;

  /// No description provided for @dragHint.
  ///
  /// In en, this message translates to:
  /// **'Touch and hold a clip to move it.'**
  String get dragHint;

  /// No description provided for @preview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get preview;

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
  /// **'Its clips stay in your clips.'**
  String get deleteMovieBody;

  /// No description provided for @editClip.
  ///
  /// In en, this message translates to:
  /// **'Edit clip'**
  String get editClip;

  /// No description provided for @removeFromMovie.
  ///
  /// In en, this message translates to:
  /// **'Remove from movie'**
  String get removeFromMovie;

  /// No description provided for @clipNumber.
  ///
  /// In en, this message translates to:
  /// **'Clip {number}'**
  String clipNumber(int number);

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

  /// No description provided for @quality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get quality;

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
  /// **'Saved to Photos'**
  String get renderDone;

  /// No description provided for @renderDoneNoAlbum.
  ///
  /// In en, this message translates to:
  /// **'Saved to Photos, without an album'**
  String get renderDoneNoAlbum;

  /// No description provided for @renderNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Rendered, but not saved to Photos. Allow Photos access in Settings, or share it.'**
  String get renderNotSaved;

  /// No description provided for @renderFailed.
  ///
  /// In en, this message translates to:
  /// **'The movie couldn\'t be rendered. Please try again.'**
  String get renderFailed;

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
