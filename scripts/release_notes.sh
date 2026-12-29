#!/usr/bin/env bash
# Prints what CHANGELOG.md says about one version, and fails if that is
# nothing or if the app has another version. usage: release_notes.sh 1.2.3
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=${1:?usage: scripts/release_notes.sh 1.2.3|Unreleased}
NOTES=$(awk -v v="$VERSION" '/^## /{on = ($2 == v); next} on' CHANGELOG.md | sed -e '/./,$!d')
grep -q '^- ' <<< "$NOTES" || { echo "CHANGELOG.md has no notes for $VERSION." >&2; exit 1; }
if [[ $VERSION != Unreleased ]] && ! grep -qxF "config/version=\"$VERSION\"" app/project.godot; then
  echo "app/project.godot does not have version $VERSION." >&2; exit 1
fi
echo "$NOTES"
