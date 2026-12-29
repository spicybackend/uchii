#!/usr/bin/env bash
# Removes Uchii. Settings and saved art go too, with --all.
set -euo pipefail
# The pictures Uchii gave its Steam shortcut, unless they were changed since.
NOTES=$HOME/.local/share/uchii/steam_art.txt
if [[ -r $NOTES ]]; then
  while read -r sum path; do
    [[ -f $path && $(sha256sum < "$path") == "$sum "* ]] && rm -f "$path"
  done < "$NOTES"
  rm -f "$NOTES"
fi
rm -rf "$HOME/.local/lib/uchii" "$HOME/.local/share/applications/uchii.desktop"
[[ ${1:-} == --all ]] && rm -rf "$HOME/.local/share/uchii"
echo "Removed. If it is still in Steam: right-click Uchii there > Manage > Remove non-Steam game."
