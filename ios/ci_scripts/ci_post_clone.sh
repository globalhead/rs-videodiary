#!/bin/sh
# Xcode Cloud runs this after cloning the repository, before it resolves Swift
# packages and archives. It installs Flutter and generates the files Xcode
# needs that aren't in Git (Generated.xcconfig, the plugin registrant and the
# Flutter Swift package).
#
# Xcode Cloud looks for this folder next to Runner.xcworkspace.
# Adapted from the RS Budget app; this app uses Swift Package Manager, so
# there is no CocoaPods step.
set -eux

# Keep in step with the Flutter used for local builds (flutter --version).
FLUTTER_VERSION="${FLUTTER_VERSION:-3.47.8}"
FLUTTER_BASE_URL="https://storage.googleapis.com/flutter_infra_release/releases/stable/macos"
FLUTTER_DIR="$HOME/flutter"

# Xcode Cloud's network can drop parallel requests.
export GIT_HTTP_MAX_REQUESTS=1

REPO_ROOT="${CI_PRIMARY_REPOSITORY_PATH:-$(cd "$(dirname "$0")/../.." && pwd)}"
cd "$REPO_ROOT"

if [ ! -x "$FLUTTER_DIR/bin/flutter" ]; then
  if [ "$(uname -m)" = "arm64" ]; then
    archive="flutter_macos_arm64_${FLUTTER_VERSION}-stable.zip"
  else
    archive="flutter_macos_${FLUTTER_VERSION}-stable.zip"
  fi
  curl -fL --retry 5 --retry-delay 5 --retry-all-errors \
    -o "/tmp/$archive" "$FLUTTER_BASE_URL/$archive"
  unzip -qq "/tmp/$archive" -d "$(dirname "$FLUTTER_DIR")"
  rm -f "/tmp/$archive"
fi
export PATH="$FLUTTER_DIR/bin:$PATH"

flutter --version
flutter precache --ios
flutter pub get

# Xcode Cloud counts builds itself; use its number so every upload is new.
# The app reads it through FLUTTER_BUILD_NUMBER.
if [ -n "${CI_BUILD_NUMBER:-}" ]; then
  flutter build ios --release --no-codesign --config-only \
    --build-number="$CI_BUILD_NUMBER"
else
  flutter build ios --release --no-codesign --config-only
fi

test -f ios/Flutter/Generated.xcconfig
echo "[ci_post_clone] Done."
