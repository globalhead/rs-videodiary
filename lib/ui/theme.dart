import 'package:flutter/material.dart';

/* *****************************************
 *
 * The palette. Every colour in the app comes from here. Violet is this
 * app's accent, the way orange is the budget app's.
 *
 */
abstract final class AppColors {
  static const violet = Color(0xFF6C4BFF);
  static const ink = Color(0xFF15111F);
  static const muted = Color(0xFF5C566B);
  static const violetTrack = Color(0xFFE7E0FF);
  static const lavender = Color(0xFFF4F1FF);
  static const lavenderBorder = Color(0xFFDCD3FF);

  /// Translucent violet, behind violet labels on the dark clip grid, so
  /// its buttons don't glare.
  static const violetTint = Color(0x386C4BFF);
  static const line = Color(0xFFEDEAF2);

  /// The light grey behind a control card, set apart from the screen.
  static const panel = Color(0xFFF1F1F4);
  static const border = Color(0xFFE6E3EC);
  static const danger = Color(0xFFB3261E);
  static const white = Color(0xFFFFFFFF);

  /// The black around clips that don't fill the frame.
  static const screen = Color(0xFF000000);

  /// Behind a movie's grid of clips, its bar and its buttons, as in Photos.
  static const gridBackground = Color(0xFF1C1C1E);

  /// Quieter text on [gridBackground].
  static const mutedOnDark = Color(0xFFAEAEB2);

  /// The Ridiculously Simple logo's green. Only for the logo and its dot.
  static const logoGreen = Color(0xFF4BE895);
}

/* *****************************************
 *
 * The type sizes. Every text style in the app starts from one of these.
 *
 */
abstract final class AppText {
  static const label = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.8,
    color: AppColors.ink,
  );
  static const small = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.muted,
  );
  static const smallStrong = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.ink,
  );
  static const body = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    color: AppColors.ink,
  );
  static const button = TextStyle(fontSize: 20, fontWeight: FontWeight.w800);
  static const title = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.ink,
  );
  static const heading = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w800,
    letterSpacing: -1,
    height: 1.15,
    color: AppColors.ink,
  );

  ///
  /// The big number: tight letter spacing, figures that don't jump around.
  /// Spacing grows with [size], so every big number looks the same.
  ///
  static TextStyle bigNumber(double size, Color color) => TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.05 * size,
    height: 1,
    color: color,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

///
/// The app's Material theme, built from [AppColors]: the colour scheme,
/// font, snack bars, text selection, switches and the date picker.
///
ThemeData buildTheme() {
  const scheme = ColorScheme.light(
    primary: AppColors.violet,
    onPrimary: AppColors.white,
    secondary: AppColors.ink,
    onSecondary: AppColors.white,
    surface: AppColors.white,
    onSurface: AppColors.ink,
    error: AppColors.danger,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: scheme,
    fontFamily: 'Sora',
    scaffoldBackgroundColor: AppColors.white,
    splashFactory: InkSparkle.splashFactory,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.violet,
      selectionColor: AppColors.violetTrack,
      selectionHandleColor: AppColors.violet,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.ink,
      contentTextStyle: TextStyle(
        fontFamily: 'Sora',
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: AppColors.white,
      ),
      actionTextColor: AppColors.violetTrack,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(18)),
      ),
    ),
    datePickerTheme: const DatePickerThemeData(
      backgroundColor: AppColors.white,
      headerBackgroundColor: AppColors.violet,
      headerForegroundColor: AppColors.white,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.white
            : AppColors.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.violet
            : AppColors.line,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.white,
      showDragHandle: true,
    ),
    dialogTheme: const DialogThemeData(backgroundColor: AppColors.white),
  );
}
