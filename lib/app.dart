import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';

import 'l10n/generated/app_localizations.dart';
import 'state/library_controller.dart';
import 'ui/home/home_screen.dart';
import 'ui/library_scope.dart';
import 'ui/theme.dart';

///
/// The phone's locale as intl expects it, such as `de_DE`.
///
String deviceLocaleName() => Intl.canonicalizedLocale(
  WidgetsBinding.instance.platformDispatcher.locale.toString(),
);

/* *****************************************
 *
 * The whole app: theme, languages, and the first screen.
 *
 */
class VideoDiaryApp extends StatefulWidget {
  ///
  /// Creates the app around the one [controller] that holds the library.
  ///
  const VideoDiaryApp({super.key, required this.controller});

  final LibraryController controller;

  ///
  /// Creates the state that watches for language changes.
  ///
  @override
  State<VideoDiaryApp> createState() => _VideoDiaryAppState();
}

/* *****************************************
 *
 * Picks up a new phone language or region, which changes how dates are
 * written.
 *
 */
class _VideoDiaryAppState extends State<VideoDiaryApp>
    with WidgetsBindingObserver {
  ///
  /// Starts listening for locale changes.
  ///
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  ///
  /// Stops listening.
  ///
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  ///
  /// Hands the new locale to the controller and redraws.
  ///
  @override
  void didChangeLocales(List<Locale>? locales) {
    setState(() => widget.controller.localeName = deviceLocaleName());
  }

  ///
  /// Builds the app with its theme and languages. Large text sizes are
  /// respected only up to the point where the layouts still fit.
  ///
  @override
  Widget build(BuildContext context) {
    return LibraryScope(
      controller: widget.controller,
      child: MaterialApp(
        onGenerateTitle: (context) => AppLocalizations.of(context).appName,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        themeMode: ThemeMode.light,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              textScaler: media.textScaler.clamp(maxScaleFactor: 1.4),
            ),
            child: child!,
          );
        },
        home: const HomeScreen(),
      ),
    );
  }
}
