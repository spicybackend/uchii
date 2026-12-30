#!/usr/bin/env bash
# Removes Uchii. --all also removes its settings and art, --saves the saves of
# ROM games. Those cannot be got back, so they only go when asked for.
set -euo pipefail
ALL=false SAVES=false
for a in "$@"; do
  case $a in
    --all) ALL=true ;;
    --saves) SAVES=true ;;
    *) echo "Usage: uninstall.sh [--all] [--saves]" >&2; exit 1 ;;
  esac
done
DATA=$HOME/.local/share/uchii
# The pictures Uchii gave its Steam shortcut, unless they were changed since.
NOTES=$DATA/steam_art.txt
if [[ -r $NOTES ]]; then
  while read -r sum path; do
    [[ -f $path && $(sha256sum < "$path") == "$sum "* ]] && rm -f "$path"
  done < "$NOTES"
  rm -f "$NOTES"
fi
# What opens Uchii when Game Mode starts, if that was turned on.
UNITS=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
rm -f "$UNITS/uchii-game-mode.service" "$UNITS/graphical-session.target.wants/uchii-game-mode.service"
rm -rf "$HOME/.local/lib/uchii" "$HOME/.local/share/applications/uchii.desktop"
$SAVES && rm -rf "$DATA/saves" "$DATA/earlier"
if $ALL && [[ -d $DATA ]]; then
  find "$DATA" -mindepth 1 -maxdepth 1 ! -name saves ! -name earlier -exec rm -rf {} +
  rmdir --ignore-fail-on-non-empty "$DATA"
fi
[[ -d $DATA/saves ]] && echo "The saves of your ROM games are still in $DATA/saves"
echo "Removed. If it is still in Steam: right-click Uchii there > Manage > Remove non-Steam game."
