#!/usr/bin/env bash
# Removes Uchii. With --all the settings, saved art and saves of ROM games go too.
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
SAVES=$HOME/.local/share/uchii/saves
if [[ ${1:-} == --all ]]; then
  [[ -d $SAVES ]] && echo "The saves of your ROM games are removed too."
  rm -rf "$HOME/.local/share/uchii"
elif [[ -d $SAVES ]]; then
  echo "The saves of your ROM games are still in $SAVES"
fi
echo "Removed. If it is still in Steam: right-click Uchii there > Manage > Remove non-Steam game."
