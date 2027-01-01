#!/usr/bin/env bash
# Fetches the pinned video add-on (FFmpeg for Godot) into app/addons.
set -euo pipefail
cd "$(dirname "$0")/.."
# Another version can have other libraries inside, and needs their notices:
# packaging/FFmpeg-libraries-notice.txt, and FFmpeg-notice.txt.
NAME=eirteam-ffmpeg-84ea333.zip
SUM=4bfa0e6220e92a0a229ff77701195a89fbb22dc56b8766ae40467a1a31e5fe6f
FROM=https://github.com/EIRTeam/EIRTeam.FFmpeg/releases/download/autobuild-2026-10-07-13-22/$NAME
[[ -f app/addons/ffmpeg/$SUM ]] && exit 0
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
curl -fsSL -o "$T/$NAME" "$FROM"
echo "$SUM  $T/$NAME" | sha256sum -c --quiet -
python3 -m zipfile -e "$T/$NAME" "$T/x"
rm -rf app/addons/ffmpeg && mkdir -p app/addons
cp -r "$T/x/addons/ffmpeg" app/addons/
rm -rf app/addons/ffmpeg/{android,macos,win64/*.a}
touch "app/addons/ffmpeg/$SUM"
