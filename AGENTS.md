# Agent instructions: Ridiculously Simple Video Diary (rs_videodiary)

This is the main instruction file for this repository, for AI coding assistants. [CLAUDE.md](CLAUDE.md) only points here.

The rules the app follows (clips, movies, captions, rendering, colours) are in [docs/PLAN.md](docs/PLAN.md). How to run it and the checks are in [README.md](README.md).

## Shared skills

General skills for coding, building apps, and architecture live in `~/iljasskills`, outside this repository, and every project shares them. [`~/iljasskills/README.md`](../iljasskills/README.md) lists them. For **run skill &lt;name&gt;**, read and follow `~/iljasskills/<name>/SKILL.md`. This repository has no `skills/` folder yet, so there are no project additions to read.

**Every change to the app follows the shared skills**, even when no skill is named:

- **Code comments.** Every file you create or edit follows `~/iljasskills/code-comments/SKILL.md`: the class banner, the three-line `///` method comments, and plain-word comments with no changeable specifics. The Swift files in `packages/rs_video_engine/ios/` follow it too. Generated files in `lib/l10n/generated/` stay as `flutter gen-l10n` writes them; comment the `.arb` sources instead.
- **Review your own work** against `~/iljasskills/code-review/SKILL.md` before calling a change finished, for the changed code.
- **Run the checks** before a change is finished: `dart format lib test packages/rs_video_engine/lib`, `flutter analyze`, `flutter test` (the unit-test-suite skill finds these on its own).

Whenever creating or updating a skill, including **run skill make-skill**, follow `~/iljasskills/make-skill/SKILL.md`. General content goes in `~/iljasskills`, never in this repository.

## Project facts the shared skills need

- **Stack:** Flutter app, **iPhone only** for now (no iPad, no Android folder). All video work is native Swift with AVFoundation, in the local plugin `packages/rs_video_engine`. The app reaches it only through the `VideoEngine` interface in `packages/rs_video_engine/lib/rs_video_engine.dart`; tests use a fake.
- **No backend.** Everything stays on the phone: the movies and their clips in one JSON file (`lib/data/library_store.dart`), the clips as files in the app's support folder (`lib/data/folders.dart`). Backup copies of clips and the finished movies go to Photos albums.
- **One text layout for preview and movie.** `lib/ui/overlay/caption_layout.dart` lays out dates and captions for both the preview and the rendered movie (`lib/render/movie_renderer.dart` draws it into raw RGBA pixel files that the Swift side lays over the video). Change it there only, never in Swift.
- **Never hide an option; grey it out.** A button, menu entry, switch or setting that doesn't apply right now stays in its place, greyed out (a null `onPressed`/`onChanged`, or ChoiceSegments' `enabled`), and says why where that isn't obvious. An entry that opens a list still opens it, with a line saying the list is empty.
- **Text:** all user-facing strings are in `lib/l10n/app_en.arb` and `lib/l10n/app_de.arb`. The iPhone permission prompts are in `ios/Runner/Info.plist`, English only for now. Text styles and colours are in `lib/ui/theme.dart`.
- **Fonts:** Sora for the app; ten caption fonts in `assets/fonts/captions/`, one weight each, cut to Latin letters. `lib/domain/caption_font.dart` and `pubspec.yaml` list them; keep both in step. Each font's licence file sits next to it.
- **Releases** come from Xcode Cloud (`ios/ci_scripts/ci_post_clone.sh`), which builds every push to `main` and sends it to TestFlight. GitHub's Macs (`.github/workflows/ios.yml`) compile every push; started by hand, that workflow still uploads, as a fallback. The setup steps are in [docs/testflight.md](docs/testflight.md). The developer's Mac has Xcode 16.3 and builds for the phone; uploads need the newest SDK, so only the cloud builds upload. The Swift code is only compiled in those builds: after changing it, push a branch and read the iOS workflow's log. The pre-push hook in `scripts/git-hooks/pre-push` bumps the version on pushes to `main` and stops the first push on purpose; push again.
- **Can't be checked in the cloud:** the Swift code needs Xcode to build, and video work needs a real iPhone (the simulator has no camera). Say so when a change touches Swift and wasn't built.
