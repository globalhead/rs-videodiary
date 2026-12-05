# From GitHub to TestFlight

TestFlight builds are made in Xcode Cloud, like the other RS apps. You do
steps 1 to 4 once. After that, every push to `main` makes a new build, and
it shows up in the TestFlight app on your iPhone.

The signing team (`55HNZ75M7Y`), the bundle identifier
(`com.globalhead.rsvideodiary`), the app icon, the encryption answer and the
Xcode Cloud script (`ios/ci_scripts/ci_post_clone.sh`) are already in the
project.

## 1. Build it once on your Mac

The Swift video code has never been compiled, so build it on the Mac first.
Errors are much quicker to fix there than in Xcode Cloud.

```sh
git pull
./scripts/install_git_hooks.sh
flutter pub get
open ios/Runner.xcworkspace
```

In Xcode, pick your iPhone as the run destination and press **Run**
(⌘R). If Xcode asks about signing, choose your team under **Runner →
Signing & Capabilities**. If it reports errors, copy them to Claude.

When it runs, try one round: add a clip from Photos, make a movie, preview
it and render it.

## 2. Make the app in App Store Connect

1. Open App Store Connect → **Apps** → **+** → **New App**.
2. Platform **iOS**, primary language **English (U.S.)**.
3. Bundle ID: **com.globalhead.rsvideodiary**. If it isn't in the list,
   step 1 hasn't registered it yet: build once with automatic signing, or
   add it under Certificates, Identifiers & Profiles → Identifiers.
4. SKU: `rsvideodiary`.
5. Name: at most **30 characters**. "Ridiculously Simple Video Diary" has 31,
   so it doesn't fit. The name can be changed until the first release.

## 3. Create the Xcode Cloud workflow

1. In Xcode: **Product → Xcode Cloud → Create Workflow…**, choose the
   **Runner** app.
2. Let Xcode Cloud reach the GitHub repository `globalhead/rs-videodiary`
   when it asks.
3. **Start condition:** branch changes on `main`.
4. **Environment:** Xcode **Latest Release**. Uploads need the newest SDK,
   which only Xcode Cloud has; the Mac's Xcode 16.3 is only for step 1.
5. **Actions:** Archive, platform iOS, deployment preparation
   **TestFlight (Internal Testing Only)**.
6. **Post-actions:** TestFlight Internal Testing, with a group that
   includes you.

## 4. Install it

1. Push to `main` (or start the workflow by hand). The pre-push hook bumps
   the version and stops the first push on purpose; push again.
2. When the build is done, it appears in App Store Connect → TestFlight.
   Internal testers need no review.
3. Open the TestFlight app on the iPhone and install **Video Diary**.

## If something goes wrong

- **The build fails in `ci_post_clone.sh`:** the Flutter download or
  `flutter pub get` failed. Start the build again; Xcode Cloud's network
  sometimes drops.
- **"No profiles for com.globalhead.rsvideodiary":** the bundle ID isn't
  registered (step 2.3), or the app record doesn't exist yet.
- **Swift errors only in Xcode Cloud, not on the Mac:** Xcode Cloud uses a
  newer Swift. Paste the error to Claude.
