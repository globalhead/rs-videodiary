# From GitHub to TestFlight

There are two ways to get a build into TestFlight. Both need the app in App
Store Connect (step 1 below).

- **From any computer** (Windows too): GitHub builds the app on one of its
  Macs (`.github/workflows/ios.yml`) and uploads it. This is the way in use.
- **Xcode Cloud**, like the other RS apps: needs a Mac once, to create the
  workflow in Xcode (see the end of this page).

The signing team (`55HNZ75M7Y`), the bundle identifier
(`com.globalhead.rsvideodiary`), the app icon and the encryption answer are
already in the project.

## 1. Make the app in Apple's web pages

1. **developer.apple.com → Account → Certificates, Identifiers & Profiles →
   Identifiers → +**. Choose **App IDs**, then **App**. Description
   `RS Video Diary`, **Explicit** Bundle ID `com.globalhead.rsvideodiary`.
   Tick no capabilities. **Continue → Register**.
2. **appstoreconnect.apple.com → Apps → + → New App.** Platform **iOS**,
   primary language **English (U.S.)**, the bundle ID from above, SKU
   `rsvideodiary`, user access **Full Access**. The name can be at most 30
   characters ("Ridiculously Simple Video Diary" has 31). It can be changed
   until the first release.

## 2. Give GitHub an upload key

1. **App Store Connect → Users and Access → Integrations → App Store Connect
   API → Team Keys → +** (the first time, the Account Holder has to click
   **Request Access** once).
2. Name `GitHub uploads`, access **Admin**. Admin is needed: only then may
   the key use Apple's cloud signing, so no certificates have to be made by
   hand.
3. **Download** the key (`AuthKey_XXXXXXXXXX.p8`). Apple lets you download it
   only once. Note the **Key ID** next to it and the **Issuer ID** above the
   list.
4. **GitHub → globalhead/rs-videodiary → Settings → Secrets and variables →
   Actions → New repository secret**, three times:
   - `ASC_KEY_ID`: the Key ID.
   - `ASC_ISSUER_ID`: the Issuer ID.
   - `ASC_KEY_P8`: open the `.p8` file in Notepad and paste all of it,
     including the `-----BEGIN PRIVATE KEY-----` and `-----END PRIVATE
     KEY-----` lines.

Never paste the key into a chat. Keep the `.p8` file somewhere safe, or
delete it once the secret is saved; a new key can be made at any time.

## 3. Build and upload

Every push to `main` builds the app and uploads it. To start one by hand:
**GitHub → Actions → iOS → Run workflow** on `main`. Pushes to other
branches only build, which checks that the Swift code compiles.

A build takes about 15 minutes. After the upload, Apple processes it for
another 5 to 30 minutes; you get an email when it's ready.

## 4. Install it with TestFlight

1. **App Store Connect → the app → TestFlight → Internal Testing → +**: make
   a group, for example `Me`, and add yourself.
2. Install **TestFlight** from the App Store on the iPhone and sign in with
   the same Apple Account. The invitation shows up there; tap **Install**.

Internal testers need no review. New builds land in the same group.

## If something goes wrong

- **"Sign and upload" fails with a cloud signing permission error:** the key
  isn't Admin. Make a new Admin key and replace the three secrets.
- **"No suitable application records were found":** the app record from
  step 1.2 is missing, or its bundle ID differs.
- **"The bundle version must be higher":** a build with that number exists
  already. Run the workflow again; the run number grows.
- **The upload step was skipped:** the secrets aren't set, or the run wasn't
  on `main`.

## Xcode Cloud

TestFlight builds come from Xcode Cloud, which builds every push to
`main`. GitHub's iOS workflow only compiles; started by hand it still
uploads, as a fallback, with build numbers from 10001 up.

Set up on 8 December 2026. TestFlight builds 2 to 31 came from GitHub;
Xcode Cloud's build 1 was too low to upload, and its builds count from 100.

Setting it up (once, on a Mac):

1. `git pull`, `./scripts/install_git_hooks.sh`, `flutter pub get`,
   `open ios/Runner.xcworkspace`.
2. **Product → Xcode Cloud → Create Workflow…** for **Runner**. Start
   condition: changes on `main`. Environment: Xcode **Latest Release**.
   Action: Archive for iOS, **TestFlight (Internal Testing Only)**.
   Post-action: TestFlight Internal Testing with your group. Let Xcode
   connect to GitHub and grant access to `rs-videodiary`.
3. Builds already on TestFlight came from GitHub and reached the 30s, and
   Xcode Cloud starts counting at 1. In App Store Connect, **Xcode Cloud →
   Settings → Build Number**, set the next build number to **100**.
