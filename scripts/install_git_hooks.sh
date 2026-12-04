#!/bin/sh
# Point this clone at the repo's tracked git hooks.
# Git does not run this on clone — run it once on each machine:
#   ./scripts/install_git_hooks.sh
set -eu

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOOKS_DIR="scripts/git-hooks"

if [ ! -d "$REPO_ROOT/.git" ]; then
  echo "install_git_hooks: not a git repo root: $REPO_ROOT" >&2
  exit 1
fi

if [ ! -f "$REPO_ROOT/$HOOKS_DIR/pre-push" ]; then
  echo "install_git_hooks: missing $REPO_ROOT/$HOOKS_DIR/pre-push" >&2
  exit 1
fi

chmod +x "$REPO_ROOT/$HOOKS_DIR/pre-push"
chmod +x "$REPO_ROOT/scripts/bump_version.sh"

# Relative to the work tree root — Git resolves this for the local clone only.
git -C "$REPO_ROOT" config core.hooksPath "$HOOKS_DIR"

echo "install_git_hooks: set core.hooksPath=$HOOKS_DIR"
echo "On branch push, if pubspec still matches that branch's previous remote tip,"
echo "the hook bumps, commits, aborts, and asks you to push again."
