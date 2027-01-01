#!/usr/bin/env bash
# Installs Uchii for this user and adds it to Steam. No root needed.
# Run it again to update. usage: ./install.sh [--no-steam]
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
APP=$HOME/.local/lib/uchii
ENTRY=$HOME/.local/share/applications/uchii.desktop

# All of it is copied beside what is there, and only then renamed. So updating a
# running copy is safe, and on a full drive the old one stays as it was.
NEW=$APP/new
rm -rf "$NEW" "$APP/lib.new" "$APP/uchii.new"
trap 'rm -rf "$NEW"' EXIT
trap 'echo "Uchii was not installed. Is the drive full?" >&2' ERR
mkdir -p "$NEW" "$(dirname "$ENTRY")"
install -m 644 "$HERE"/*.so* "$HERE/icon.svg" "$HERE/icon.png" "$NEW/"
install -m 755 "$HERE/uchii" "$HERE/uninstall.sh" "$NEW/"
cp -r "$HERE/licences" "$NEW/"
cat > "$NEW/uchii.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Uchii
Comment=A cosy home for your games
Exec="$APP/uchii"
Icon=$APP/icon.png
Categories=Game;
Terminal=false
EOF
chmod +x "$NEW/uchii.desktop"
mv -f "$NEW/uchii.desktop" "$ENTRY"
rm -rf "$APP/licences"
mv -f "$NEW"/* "$APP/"
# Versions up to 0.2.0 came with this one.
rm -f "$APP/libgdffmpeg.linux.template_release.x86_64.so"
trap - ERR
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
