#!/usr/bin/env bash
# Makes a release: sets the version, gives the notes under "Unreleased" in
# CHANGELOG.md that version, commits and tags. Pushing the tag publishes it.
# usage: scripts/release.sh patch|minor|major|1.2.3 [--dry-run]
set -euo pipefail
cd "$(dirname "$0")/.."
fail() { echo "$1" >&2; exit 1; }
WANT=${1:-}; DRY=${2:-}
[[ -z $DRY || $DRY == --dry-run ]] || fail "Unknown: $DRY"
NOW=$(sed -n 's/^config\/version="\(.*\)"/\1/p' app/project.godot)
IFS=. read -r MAJOR MINOR PATCH <<< "$NOW"
case $WANT in
  major) NEW=$((MAJOR + 1)).0.0 ;;
  minor) NEW=$MAJOR.$((MINOR + 1)).0 ;;
  patch) NEW=$MAJOR.$MINOR.$((PATCH + 1)) ;;
  *) [[ $WANT =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "usage: scripts/release.sh patch|minor|major|1.2.3 [--dry-run]"; NEW=$WANT ;;
esac
[[ $(printf '%s\n' "$NOW" "$NEW" | sort -V | tail -n 1) == "$NEW" ]] || fail "$NEW is older than $NOW."
git rev-parse -q --verify "refs/tags/v$NEW" > /dev/null && fail "v$NEW is already released."
NOTES=$(scripts/release_notes.sh Unreleased)
echo "Uchii $NOW -> $NEW"; echo; echo "$NOTES"; echo
[[ $DRY == --dry-run ]] && exit 0
[[ $(git branch --show-current) == main ]] || fail "Releases are made on main."
[[ -z $(git status --porcelain) ]] || fail "Commit or put away your changes first."
scripts/test.sh

sed -i "s/^config\/version=.*/config\/version=\"$NEW\"/" app/project.godot
sed -i "s/^## Unreleased$/## Unreleased\n\n## $NEW - $(date +%F)/" CHANGELOG.md
scripts/release_notes.sh "$NEW" > /dev/null
git commit -qam "Release $NEW"
git tag -a "v$NEW" -m "Uchii $NEW"
echo "Tagged v$NEW. Publish it with:"
echo "  git push --atomic origin main v$NEW"
