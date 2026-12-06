# Ridiculously Simple Video Diary

Cut short clips (1 to 20 seconds) out of the videos and photos on your
iPhone, give each a date and a caption, arrange them as tiles, and render
them into a movie that's saved to Photos. No account, no ads, nothing
leaves the phone.

The rules the code follows are in [docs/PLAN.md](docs/PLAN.md).

## Run it

You need Flutter 3.47 or later and Xcode. iPhone only.

```sh
flutter pub get
flutter run
```

From VS Code: open the folder, pick your iPhone in the status bar, press F5.
Use a real iPhone: the simulator has no camera, and cutting and rendering
video is much slower there.

## Checks

```sh
dart format lib test packages/rs_video_engine/lib
flutter analyze
flutter test
```

GitHub Actions runs the same three on every push to `main`. They don't
build the Swift code; only Xcode does.

## Version check on push

Run this once on each machine (cloning doesn't do it):

```sh
./scripts/install_git_hooks.sh
```

From then on, a push whose `pubspec.yaml` version is the same as the branch's
last pushed version is stopped. The hook raises the version for you (for
example `0.1.0+1` to `0.1.1+2`, with `scripts/bump_version.sh`), commits
`pubspec.yaml`, and asks you to push again. The first push of a new branch
isn't checked.

## Where things are

```
lib/
  main.dart               start-up
  app.dart                theme, languages, first screen
  domain/                 plain Dart, no Flutter
    clip.dart  movie.dart caption_font.dart local_date.dart
    movie_rules.dart      order by date, moving, 4K rule, cut lengths
  data/
    library_store.dart    saves the movies and their clips in one JSON file
    folders.dart          where clips and temporary files live
  state/
    library_controller.dart  the one place that changes data
  render/
    movie_renderer.dart   draws captions, hands the movie to the iPhone side
  ui/
    home/                 the movies
    clips/                adding clips, cutting screen, one clip
    movie/                tiles, settings, preview, render
    overlay/              date and caption layout (preview and movie)
  l10n/                   English and German texts
packages/rs_video_engine/ the Swift video engine (AVFoundation)
assets/fonts/             Sora, and the ten caption fonts with licences
docs/                     the plan, and the TestFlight setup
test/                     unit and screen tests
```

Changing a text: edit `lib/l10n/app_en.arb` and `app_de.arb`, then run
`flutter gen-l10n` (or just `flutter run`, which does it too).
