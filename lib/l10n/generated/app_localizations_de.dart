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
  String get openClips => 'Alle Clips';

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
  String get delete => 'Löschen';

  @override
  String get done => 'Fertig';

  @override
  String get clipsTitle => 'Clips';

  @override
  String get clipsEmpty =>
      'Noch keine Clips. Schneide deinen ersten aus einem Video oder Foto.';

  @override
  String get fromPhotos => 'Aus Fotos';

  @override
  String get fromCamera => 'Kamera';

  @override
  String get fromMyClips => 'Aus meinen Clips';

  @override
  String get addClips => 'Clips hinzufügen';

  @override
  String addCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Clips hinzufügen',
      one: '1 Clip hinzufügen',
      zero: 'Clips hinzufügen',
    );
    return '$_temp0';
  }

  @override
  String get alreadyInMovie => 'Im Film';

  @override
  String clipLength(int seconds) {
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
  String get dragToChoose =>
      'Zieh den Rahmen dahin, wo der Clip anfangen soll.';

  @override
  String get playClip => 'Clip abspielen';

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
  String get backupNoAlbum =>
      'Clip gesichert. Die Kopie liegt ohne Album in Fotos, weil die App dort nur hinzufügen darf.';

  @override
  String get backupNotAllowed =>
      'Clip gesichert, aber ohne Kopie in Fotos. Erlaube in den Einstellungen den Zugriff auf Fotos, um Clips zu sichern.';

  @override
  String get clipTitle => 'Clip';

  @override
  String usedIn(String names) {
    return 'In $names';
  }

  @override
  String get usedInNothing => 'Noch in keinem Film.';

  @override
  String get deleteClip => 'Clip löschen';

  @override
  String get deleteClipTitle => 'Diesen Clip löschen?';

  @override
  String get deleteClipBody =>
      'Er wird aus der App gelöscht. Die Kopie in Fotos bleibt.';

  @override
  String deleteClipBodyUsed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Er wird auch aus $count Filmen genommen.',
      one: 'Er wird auch aus 1 Film genommen.',
    );
    return '$_temp0 Die Kopie in Fotos bleibt.';
  }

  @override
  String get movieEmpty =>
      'Noch keine Clips. Füge welche hinzu und zieh sie in die Reihenfolge, die du magst.';

  @override
  String get dragHint => 'Halte einen Clip gedrückt, um ihn zu verschieben.';

  @override
  String get preview => 'Vorschau';

  @override
  String get render => 'Erstellen';

  @override
  String get movieSettings => 'Film-Einstellungen';

  @override
  String get moreActions => 'Mehr';

  @override
  String get renameMovie => 'Umbenennen';

  @override
  String get deleteMovie => 'Film löschen';

  @override
  String get deleteMovieTitle => 'Diesen Film löschen?';

  @override
  String get deleteMovieBody => 'Seine Clips bleiben in deinen Clips.';

  @override
  String get editClip => 'Clip bearbeiten';

  @override
  String get removeFromMovie => 'Aus dem Film nehmen';

  @override
  String clipNumber(int number) {
    return 'Clip $number';
  }

  @override
  String get showDates => 'Datum zeigen';

  @override
  String get showCaptions => 'Text zeigen';

  @override
  String get position => 'Position';

  @override
  String get positionTop => 'Oben';

  @override
  String get positionMiddle => 'Mitte';

  @override
  String get positionBottom => 'Unten';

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
  String get quality => 'Qualität';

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
  String get renderDoneNoAlbum => 'In Fotos gesichert, ohne Album';

  @override
  String get renderNotSaved =>
      'Erstellt, aber nicht in Fotos gesichert. Erlaube in den Einstellungen den Zugriff auf Fotos, oder teile ihn.';

  @override
  String get renderFailed =>
      'Der Film ließ sich nicht erstellen. Bitte versuch es noch mal.';

  @override
  String get share => 'Teilen';

  @override
  String get stop => 'Stopp';
}
