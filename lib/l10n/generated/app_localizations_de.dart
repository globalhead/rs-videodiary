// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appName => 'Ridiculously Simple Video Diary';

  @override
  String get moviesEmpty =>
      'Noch keine Filme. Leg einen an und füge Clips aus deinen Videos und Fotos hinzu.';

  @override
  String get newMovie => 'Neuer Film';

  @override
  String movieSummary(int count, String length) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Clips',
      one: '1 Clip',
      zero: 'Keine Clips',
    );
    return '$_temp0 · $length';
  }

  @override
  String get nameMovieTitle => 'Wie heißt dein Film?';

  @override
  String get renameMovieTitle => 'Film umbenennen';

  @override
  String get movieNameHint => 'Sommer 2026';

  @override
  String defaultMovieName(int number) {
    return 'Film $number';
  }

  @override
  String get create => 'Anlegen';

  @override
  String get save => 'Sichern';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get speedShort => 'Tempo';

  @override
  String get qualityShort => 'Qualität';

  @override
  String get renderHint => 'Speichert den Film auf deinem Gerät.';

  @override
  String get cancelSelecting => 'Auswahl beenden';

  @override
  String get delete => 'Löschen';

  @override
  String get done => 'Fertig';

  @override
  String get fromPhotos => 'Aus Fotos';

  @override
  String get fromCamera => 'Kamera';

  @override
  String cutCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Clips schneiden',
      one: '1 Clip schneiden',
      zero: 'Videos oder Fotos wählen',
    );
    return '$_temp0';
  }

  @override
  String get copyingOriginals => 'Videos und Fotos werden geholt …';

  @override
  String get copyOriginalsFailed =>
      'Die konnten nicht gelesen werden. Versuch es noch mal oder wähle andere.';

  @override
  String get limitedAccess =>
      'Die App sieht nur die Fotos, die du ausgewählt hast.';

  @override
  String get chooseMore => 'Mehr auswählen';

  @override
  String get noAccessTitle => 'Zugriff auf Fotos erlauben';

  @override
  String get noAccessBody =>
      'Um deine Videos und Fotos nach Tagen zu zeigen und die zu markieren, die dieser Film schon nutzt, muss die App Fotos lesen dürfen. Deine Originale ändert sie nie.';

  @override
  String get openSettings => 'Einstellungen öffnen';

  @override
  String get useSystemPicker => 'Ohne Zugriff auswählen';

  @override
  String get photosEmpty => 'Keine Videos oder Fotos zum Anzeigen.';

  @override
  String get today => 'Heute';

  @override
  String get yesterday => 'Gestern';

  @override
  String get noDate => 'Ohne Datum';

  @override
  String get byDays => 'Tage';

  @override
  String get byAlbums => 'Alben';

  @override
  String get collections => 'Sammlungen';

  @override
  String get myAlbums => 'Meine Alben';

  @override
  String get albumsEmpty => 'Keine Alben mit Videos oder Fotos.';

  @override
  String albumCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Objekte',
      one: '1 Objekt',
    );
    return '$_temp0';
  }

  @override
  String get usedHere => 'Benutzt';

  @override
  String get kindVideo => 'Video';

  @override
  String get kindLivePhoto => 'Live Photo';

  @override
  String get kindPhoto => 'Foto';

  @override
  String get addClips => 'Clips hinzufügen';

  @override
  String clipLength(String seconds) {
    return '$seconds s';
  }

  @override
  String get newClip => 'Neuer Clip';

  @override
  String clipOfCount(int index, int count) {
    return 'Clip $index von $count';
  }

  @override
  String get length => 'Länge';

  @override
  String shorterOriginal(String length) {
    return 'Das Original ist nur $length lang, darum nutzt der Clip alles davon.';
  }

  @override
  String get editFromBase =>
      'Das Original ist nicht mehr in Fotos, darum lässt sich der Clip nur kürzen oder in sich verschieben.';

  @override
  String get editStartUnknown =>
      'Dieser Clip wurde geschnitten, bevor sich die App den Anfang gemerkt hat. Such die Stelle bitte noch einmal.';

  @override
  String get saveChanges => 'Änderungen sichern';

  @override
  String get picture => 'Bild';

  @override
  String get rotate => 'Drehen';

  @override
  String get flip => 'Spiegeln';

  @override
  String get brightness => 'Helligkeit';

  @override
  String get contrast => 'Kontrast';

  @override
  String get saturation => 'Sättigung';

  @override
  String get brilliance => 'Brillanz';

  @override
  String get vibrance => 'Lebendigkeit';

  @override
  String get vignette => 'Vignette';

  @override
  String get cover => 'Titelbild';

  @override
  String get chooseCover => 'Wählen';

  @override
  String get chooseCoverTitle => 'Titelbild wählen';

  @override
  String get coverEmpty =>
      'Sobald der Film Clips hat, kannst du einen als Titelbild wählen. Bis dahin zeigt der Startbildschirm den Namen des Films.';

  @override
  String get appSettings => 'Einstellungen';

  @override
  String get saveClipsToPhotos => 'Clips in Fotos sichern';

  @override
  String saveClipsToPhotosHint(String album) {
    return 'Jeder neue Clip wird auch im Album „$album“ in Fotos gesichert.';
  }

  @override
  String get saveClipsNeedsAccess =>
      'Um Clips in einem Album zu sichern, erlaube der App in den Einstellungen den Zugriff auf Fotos.';

  @override
  String get storage => 'Speicher';

  @override
  String get storageCounting => 'Wird gezählt …';

  @override
  String storageApp(String app) {
    return 'Diese App belegt $app.';
  }

  @override
  String storageUsed(String app, String free, String total) {
    return 'Diese App belegt $app. $free von $total frei.';
  }

  @override
  String get soundEffects => 'Toneffekte';

  @override
  String get noOtherMovies =>
      'Es gibt noch keine anderen Filme, in die du diesen Clip kopieren kannst.';

  @override
  String get effectsForPhotos => 'Effekte gibt es für Fotos.';

  @override
  String get clipIsPhoto => 'Foto';

  @override
  String get clipIsVideo => 'Video';

  @override
  String get clipIsLive => 'Live Photo';

  @override
  String get liveAsVideo => 'Video';

  @override
  String get liveAsPhoto => 'Foto';

  @override
  String get frameWhole => 'Ganzes Bild';

  @override
  String get frameFill => 'Bild füllen';

  @override
  String get fillHint =>
      'Zieh das Bild, um es zu verschieben. Vergrößere es mit zwei Fingern oder mit dem Regler.';

  @override
  String get enlarge => 'Vergrößern';

  @override
  String get moveLeft => 'Bild nach links schieben';

  @override
  String get moveRight => 'Bild nach rechts schieben';

  @override
  String get moveUp => 'Bild nach oben schieben';

  @override
  String get moveDown => 'Bild nach unten schieben';

  @override
  String get photoEffect => 'Effekt';

  @override
  String get effectNone => 'Keiner';

  @override
  String get effectBounceIn => 'Hüpf-Intro';

  @override
  String get effectShakeLeftRightIn => 'Links-rechts-Schüttel-Intro';

  @override
  String get effectShakeUpDownIn => 'Hoch-runter-Schüttel-Intro';

  @override
  String get effectBounceIntoCameraIn => 'Kamera-Hüpf-Intro';

  @override
  String get effectExpandIn => 'Aus der Mitte aufziehen';

  @override
  String get effectSwipeInLeft => 'Nach links hereinwischen';

  @override
  String get effectSwipeInRight => 'Nach rechts hereinwischen';

  @override
  String get effectSpinIn => 'Hereindrehen';

  @override
  String get effectSwipeInFromAbove => 'Von oben hereinwischen';

  @override
  String get effectSwipeInFromBelow => 'Von unten hereinwischen';

  @override
  String get effectWiggle => 'Wackeln';

  @override
  String get photoSound => 'Klang';

  @override
  String get soundsForPhotos => 'Klänge gibt es für Fotos.';

  @override
  String get soundHint =>
      'Tippe auf einen Klang, um ihn zu hören. Er spielt im Film, wenn das Foto erscheint.';

  @override
  String get soundMatchEffect => 'Passend zum Effekt';

  @override
  String get soundWhoosh => 'Wusch';

  @override
  String get soundPop => 'Plopp';

  @override
  String get soundBoing => 'Boing';

  @override
  String get soundDing => 'Ding';

  @override
  String get soundClick => 'Klick';

  @override
  String get soundChime => 'Glöckchen';

  @override
  String get soundThump => 'Rumms';

  @override
  String get soundSparkle => 'Glitzer';

  @override
  String get volume => 'Lautstärke';

  @override
  String get reset => 'Zurücksetzen';

  @override
  String get toolText => 'Text';

  @override
  String get textStyle => 'Textstil';

  @override
  String get sameAsMovie => 'Wie im Film';

  @override
  String get gettingOriginal => 'Original wird geholt …';

  @override
  String get editFailed =>
      'Der Clip konnte nicht zum Bearbeiten geöffnet werden.';

  @override
  String get playVideo => 'Ganzes Video abspielen';

  @override
  String get preview => 'Vorschau';

  @override
  String get stopPreview => 'Stopp';

  @override
  String get pauseClip => 'Pause';

  @override
  String get frameBack => 'Ein Bild zurück';

  @override
  String get frameForward => 'Ein Bild vor';

  @override
  String get shorter => 'Kürzer';

  @override
  String get longer => 'Länger';

  @override
  String get date => 'Datum';

  @override
  String get caption => 'Text';

  @override
  String get captionHint => 'Was ist passiert?';

  @override
  String get saveClip => 'Clip sichern';

  @override
  String get saveAndNext => 'Sichern, nächster Clip';

  @override
  String get skip => 'Überspringen';

  @override
  String get cutting => 'Clip wird geschnitten …';

  @override
  String get cutFailed =>
      'Das ließ sich nicht schneiden. Versuch ein anderes Video oder Foto.';

  @override
  String get clipTitle => 'Clip';

  @override
  String get deleteClip => 'Clip löschen';

  @override
  String get deleteClipTitle => 'Diesen Clip löschen?';

  @override
  String get deleteClipBody =>
      'Er wird aus diesem Film gelöscht. Das Original in Fotos bleibt.';

  @override
  String get movieEmpty =>
      'Noch keine Clips. Füge welche hinzu und zieh sie in die Reihenfolge, die du magst.';

  @override
  String get select => 'Auswählen';

  @override
  String get selectClips => 'Clips auswählen';

  @override
  String selectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Clips ausgewählt',
      one: '1 Clip ausgewählt',
    );
    return '$_temp0';
  }

  @override
  String get selectAll => 'Alle auswählen';

  @override
  String get deselectAll => 'Keine auswählen';

  @override
  String get deleteSelected => 'Ausgewählte Clips löschen';

  @override
  String deleteSelectedTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Clips löschen?',
      one: 'Diesen Clip löschen?',
    );
    return '$_temp0';
  }

  @override
  String deleteSelectedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sie werden aus diesem Film gelöscht. Die Originale in Fotos bleiben.',
      one: 'Er wird aus diesem Film gelöscht. Das Original in Fotos bleibt.',
    );
    return '$_temp0';
  }

  @override
  String get render => 'Erstellen';

  @override
  String get movieSettings => 'Film-Einstellungen';

  @override
  String get moreActions => 'Mehr';

  @override
  String get renameMovie => 'Umbenennen';

  @override
  String get duplicateMovie => 'Duplizieren';

  @override
  String get duplicateMovieTitle => 'Film duplizieren';

  @override
  String duplicateName(String name) {
    return '$name Kopie';
  }

  @override
  String get duplicate => 'Duplizieren';

  @override
  String get duplicateFailed => 'Der Film konnte nicht dupliziert werden.';

  @override
  String get deleteMovie => 'Film löschen';

  @override
  String get deleteMovieTitle => 'Diesen Film löschen?';

  @override
  String get deleteMovieBody =>
      'Seine Clips werden mit gelöscht. Die Originale in Fotos bleiben.';

  @override
  String get editClip => 'Clip bearbeiten';

  @override
  String get postToMovie => 'In andere Filme kopieren';

  @override
  String get postToMovieTitle => 'In welche Filme kopieren?';

  @override
  String postCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count Filme kopieren',
      one: 'In 1 Film kopieren',
      zero: 'Kopieren',
    );
    return '$_temp0';
  }

  @override
  String postedTo(String name) {
    return 'In $name kopiert';
  }

  @override
  String postedToCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count Filme kopiert',
      one: 'In 1 Film kopiert',
    );
    return '$_temp0';
  }

  @override
  String get postFailed => 'Der Clip konnte nicht kopiert werden.';

  @override
  String get showDates => 'Datum zeigen';

  @override
  String get showCaptions => 'Text zeigen';

  @override
  String get datePill => 'Grauer Hintergrund fürs Datum';

  @override
  String get pillNone => 'Keine';

  @override
  String get pillLight => 'Leicht';

  @override
  String get pillMedium => 'Mittel';

  @override
  String get pillStrong => 'Stark';

  @override
  String get position => 'Position';

  @override
  String get positionTop => 'Oben';

  @override
  String get positionMiddle => 'Mitte';

  @override
  String get positionBottom => 'Unten';

  @override
  String get alignLeft => 'Links';

  @override
  String get alignCenter => 'Mitte';

  @override
  String get alignRight => 'Rechts';

  @override
  String get size => 'Größe';

  @override
  String get sizeSmall => 'Klein';

  @override
  String get sizeMedium => 'Mittel';

  @override
  String get sizeLarge => 'Groß';

  @override
  String get font => 'Schrift';

  @override
  String get sound => 'Ton';

  @override
  String get soundOff => 'Ton aus';

  @override
  String get noSoundInClip => 'Clip hat keinen Ton';

  @override
  String get orientation => 'Ausrichtung';

  @override
  String get landscape => 'Querformat';

  @override
  String get portrait => 'Hochformat';

  @override
  String get playbackSpeed => 'Wiedergabetempo';

  @override
  String get beat => 'Beat';

  @override
  String get beatOff => 'Aus';

  @override
  String get beatKick => 'Bassdrum';

  @override
  String get beatSnare => 'Snare';

  @override
  String get beatClap => 'Klatschen';

  @override
  String get beatHiHat => 'Hi-Hat';

  @override
  String get beatRimshot => 'Rimshot';

  @override
  String get beatWoodBlock => 'Holzblock';

  @override
  String get beatCowbell => 'Kuhglocke';

  @override
  String get beatConga => 'Conga';

  @override
  String get beatHint =>
      'Ein Beat passt am besten zu Filmen, in denen alle Clips gleich lang sind. In der Vorschau kann der Beat leicht danebenliegen, im fertigen Film sitzt er genau.';

  @override
  String beatMisfits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Clips passen nicht zum Beat.',
      one: '1 Clip passt nicht zum Beat.',
    );
    return '$_temp0';
  }

  @override
  String movieLengthNormal(String length) {
    return 'Bei normalem Tempo ist der Film $length lang.';
  }

  @override
  String movieLengthAtSpeed(String length) {
    return 'Bei diesem Tempo wird der Film $length lang.';
  }

  @override
  String renderSpeed(String speed, String length) {
    return 'Mit $speed Tempo · $length';
  }

  @override
  String get quality => 'Filmqualität';

  @override
  String get renderQualityTitle => 'In welcher Qualität rendern?';

  @override
  String get only4K => '4K gibt es, sobald mindestens ein Clip 4K ist.';

  @override
  String get sampleCaption => 'Ein Tag zum Erinnern';

  @override
  String get previewEmpty => 'Füge Clips hinzu, um eine Vorschau zu sehen.';

  @override
  String previewPosition(int index, int count) {
    return '$index / $count';
  }

  @override
  String get play => 'Abspielen';

  @override
  String get pause => 'Pause';

  @override
  String get rendering => 'Dein Film wird erstellt …';

  @override
  String get keepOpen => 'Lass die App offen, bis er fertig ist.';

  @override
  String get renderDone => 'In Fotos gesichert';

  @override
  String get renderNotSaved =>
      'Gerendert, aber nicht gesichert. Erlaube in den Einstellungen das Hinzufügen zu Fotos, oder teile den Film.';

  @override
  String get renderFailed =>
      'Der Film ließ sich nicht erstellen. Bitte versuch es noch mal.';

  @override
  String renderErrorCode(String code) {
    return 'Fehlercode: $code';
  }

  @override
  String get share => 'Teilen';

  @override
  String get stop => 'Stopp';
}
