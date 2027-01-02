#!/usr/bin/env bash
# Removes Uchii. --all also removes its settings and art, and leaves every save
# and every older copy of one. --saves removes those: they cannot be got back,
# so they only go when asked for.
set -euo pipefail
ALL=false SAVES=false
for a in "$@"; do
  case $a in
    --all) ALL=true ;;
    --saves) SAVES=true ;;
    *) echo "Usage: uninstall.sh [--all] [--saves]" >&2; exit 1 ;;
  esac
done
# As Godot does it: one that is not a full path does not count.
BASE=${XDG_DATA_HOME:-}
[[ $BASE == /* ]] || BASE=$HOME/.local/share
DATA=$BASE/uchii
# Saves and states, the ones from before another took their place, and whole
# memory cards from before a change.
KEPT=(saves earlier earlier_cards)

# The player keeps all of it somewhere else. Nothing is removed through a link.
if [[ -L $DATA ]] && { $ALL || $SAVES; }; then
  echo "$DATA leads to $(readlink -f "$DATA"), which was left as it is."
  ALL=false SAVES=false
fi

# The folder of an emulator has links to the saves. If one could not be made,
# the saves are in there themselves, beside its settings.
saves_in() { # <folder of an emulator> <what find does with them>
  (cd "$1" && shift && find . -type f \( -ipath '*/savedata/*' -o -ipath '*/ppsspp_state/*' -o -ipath '*/GC/*' -o -ipath '*/Wii/*' \
    -o -ipath '*/nand/*' -o -ipath '*/sdmc/*' -o -ipath '*/mlc01/*' -o -ipath '*/dc/*' -o -ipath '*/saves/*' -o -ipath '*/states/*' \
    -o -ipath '*/statesaves/*' -o -ipath '*/sstates/*' -o -ipath '*/memcards/*' -o -iname '*.srm' -o -iname '*.sav' -o -iname '*.dsv' \
    -o -iname '*.ps2' -o -iname '*.p2s' -o -iname '*.state' -o -iname '*.state.auto' \) "$@")
}
has_saves() { [[ -n $(saves_in "$1" -print -quit) ]]; }

# The pictures Uchii gave its Steam shortcut, unless they were changed since.
NOTES=$DATA/steam_art.txt
if [[ -r $NOTES ]]; then
  while read -r sum path; do
    [[ -f $path && $(sha256sum < "$path") == "$sum "* ]] && rm -f "$path"
  done < "$NOTES"
  [[ -L $DATA ]] || rm -f "$NOTES"
fi
# What opens Uchii when Game Mode starts, if that was turned on.
UNITS=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
rm -f "$UNITS/uchii-game-mode.service" "$UNITS/graphical-session.target.wants/uchii-game-mode.service"
rm -rf "$HOME/.local/lib/uchii" "$HOME/.local/share/applications/uchii.desktop"

if $SAVES; then
  for name in "${KEPT[@]}"; do
    # One that leads to another drive: what is there is not ours to remove.
    [[ -L $DATA/$name ]] && echo "$DATA/$name led to $(readlink -f "$DATA/$name"), which was left as it is."
    rm -rf "${DATA:?}/$name"
  done
fi
# Each folder of an emulator, but not through a link to somewhere else.
EMULATORS=()
if [[ ! -L $DATA/emulators ]]; then
  for dir in "$DATA"/emulators/*; do
    [[ -d $dir && ! -L $dir ]] && EMULATORS+=("$dir")
  done
fi
for dir in "${EMULATORS[@]}"; do
  if $ALL && { $SAVES || ! has_saves "$dir"; }; then
    rm -rf "$dir"
  elif $SAVES; then
    saves_in "$dir" -delete
  fi
done
if $ALL && [[ -d $DATA ]]; then
  find "$DATA/" -mindepth 1 -maxdepth 1 ! -name saves ! -name earlier ! -name earlier_cards ! -name emulators -exec rm -rf {} +
  if [[ -L $DATA/emulators ]]; then
    rm -f "$DATA/emulators"
  elif [[ -d $DATA/emulators ]]; then
    find "$DATA/emulators" -mindepth 1 -maxdepth 1 ! -type d -exec rm -f {} +
  fi
  rmdir "$DATA/emulators" "$DATA" 2> /dev/null || true
fi

echo "Uchii is removed."
LEFT=()
for name in "${KEPT[@]}"; do
  [[ -e $DATA/$name ]] && LEFT+=("$DATA/$name")
done
for dir in "${EMULATORS[@]}"; do
  [[ -d $dir ]] && has_saves "$dir" && LEFT+=("$dir")
done
if [[ ${#LEFT[@]} -gt 0 ]]; then
  echo "Still here are the saves of your emulated games and older copies of them, in:"
  printf '  %s\n' "${LEFT[@]}"
fi
$ALL || { [[ -d $DATA ]] && echo "Your settings and art are still in $DATA"; } || true
echo "If it is still in Steam: right-click Uchii there > Manage > Remove non-Steam game."
