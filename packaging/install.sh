#!/usr/bin/env bash
# Installs Uchii for this user and adds it to Steam. No root needed.
# Run it again to update. usage: ./install.sh [--no-steam]
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
APP=$HOME/.local/lib/uchii
ENTRY=$HOME/.local/share/applications/uchii.desktop

mkdir -p "$APP" "$(dirname "$ENTRY")"
# Written beside and renamed, so updating a running copy is safe.
for lib in "$HERE"/*.so*; do
  install -m 644 "$lib" "$APP/lib.new" && mv -f "$APP/lib.new" "$APP/$(basename "$lib")"
done
# Versions up to 0.2.0 came with this one.
rm -f "$APP/libgdffmpeg.linux.template_release.x86_64.so"
install -m 755 "$HERE/uchii" "$APP/uchii.new" && mv -f "$APP/uchii.new" "$APP/uchii"
install -m 644 "$HERE/icon.svg" "$HERE/icon.png" "$APP/"
install -m 755 "$HERE/uninstall.sh" "$APP/uninstall.sh"
cp -r "$HERE/licences" "$APP/"
cat > "$ENTRY" <<EOF
[Desktop Entry]
Type=Application
Name=Uchii
Comment=A cosy home for your games
Exec="$APP/uchii"
Icon=$APP/icon.png
Categories=Game;
Terminal=false
EOF
chmod +x "$ENTRY"
echo "Installed in $APP"

[[ ${1:-} == --no-steam ]] && exit 0
# The cover, banner and logo for the shortcut. Steam shows them once restarted.
dress() { "$APP/uchii" --headless -- --steam-art > /dev/null 2>&1 || true; }
if grep -aqsi "lib/uchii/uchii" "$HOME"/.local/share/Steam/userdata/*/config/shortcuts.vdf; then
  dress
  echo "Already in your Steam library."
elif command -v steamos-add-to-steam > /dev/null && pgrep -x steam > /dev/null; then
  steamos-add-to-steam "$ENTRY"
  for _ in $(seq 20); do
    grep -aqsi "lib/uchii/uchii" "$HOME"/.local/share/Steam/userdata/*/config/shortcuts.vdf && break
    sleep 0.5
  done
  dress
  echo "Asked Steam to add it. Look for Uchii in your library, under Non-Steam."
else
  echo "To add it to Steam: open Steam in Desktop Mode, then"
  echo "Games > Add a Non-Steam Game to My Library, tick Uchii, Add Selected Programs."
fi
