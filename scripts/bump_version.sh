#!/bin/sh
# Bump pubspec.yaml patch + build: X.Y.Z+B -> X.Y.(Z+1)+(B+1)
# Example: 2.4.0+50 -> 2.4.1+51
# Does not commit. The pre-push hook calls this and commits when needed;
# you can also run it by hand.
set -eu

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PUBSPEC="$REPO_ROOT/pubspec.yaml"

if [ ! -f "$PUBSPEC" ]; then
  echo "bump_version: pubspec.yaml not found at $PUBSPEC" >&2
  exit 1
fi

# First "version:" line that looks like Flutter's X.Y.Z+build form.
current="$(grep -E '^version:[[:space:]]*[0-9]+\.[0-9]+\.[0-9]+\+[0-9]+' "$PUBSPEC" | head -n 1 | sed -E 's/^version:[[:space:]]*//')"

if [ -z "$current" ]; then
  echo "bump_version: could not parse version: X.Y.Z+B from $PUBSPEC" >&2
  exit 1
fi

major="${current%%.*}"
rest="${current#*.}"
minor="${rest%%.*}"
rest2="${rest#*.}"
patch="${rest2%%+*}"
build="${rest2#*+}"

new_patch=$((patch + 1))
new_build=$((build + 1))
new_version="${major}.${minor}.${new_patch}+${new_build}"

# Replace only the first matching version line (macOS / BSD sed).
tmp="$(mktemp)"
awk -v new_ver="$new_version" '
  BEGIN { done = 0 }
  /^version:[[:space:]]*[0-9]+\.[0-9]+\.[0-9]+\+[0-9]+/ && !done {
    print "version: " new_ver
    done = 1
    next
  }
  { print }
' "$PUBSPEC" > "$tmp"
mv "$tmp" "$PUBSPEC"

echo "bump_version: $current -> $new_version"
