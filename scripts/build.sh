#!/usr/bin/env bash
# Builds Uchii into dist/. usage: scripts/build.sh [linux|windows|all]
set -euo pipefail
cd "$(dirname "$0")/.."
WHAT=${1:-linux}
VERSION=$(sed -n 's/^config\/version="\(.*\)"/\1/p' app/project.godot)
scripts/addons.sh
rm -rf build && mkdir -p build/linux build/windows dist
import() { scripts/godot.sh --headless --path app --import > build/import.log 2>&1; }
# The first import with a new add-on crashes Godot 4.8; the next one is fine.
import || import || { cat build/import.log; exit 1; }

export_for() { # <preset> <file>
  # A release build of Godot hides mistakes in scripts, and crashes on some of
  # them. This one says where they are and goes on, at the same speed.
  # Godot can fail and still exit with 0, so look for the file.
  scripts/godot.sh --headless --path app --export-debug "$1" "../$2" > build/export.log 2>&1 || true
  [[ -s $2 ]] || { cat build/export.log; echo "The $1 export failed." >&2; exit 1; }
}

licences() { # <folder>
  mkdir -p "$1/licences"
  cp LICENSE "$1/licences/Uchii-GPL-3.0.txt"
  cp app/fonts/OFL.txt "$1/licences/Nunito-OFL.txt"
  cp app/icons/LICENSE "$1/licences/Phosphor-MIT.txt"
  cp packaging/Godot-MIT.txt packaging/Godot-COPYRIGHT.txt packaging/EIRTeam-MIT.txt packaging/FFmpeg-notice.txt packaging/FFmpeg-libraries-notice.txt packaging/LGPL-3.0.txt packaging/ES-DE-MIT.txt packaging/libretro-database-notice.txt packaging/libretro-shaders-notice.txt packaging/CC-BY-SA-4.0.txt "$1/licences/"
}

if [[ $WHAT == linux || $WHAT == all ]]; then
  export_for Linux build/linux/uchii
  D=build/uchii-$VERSION; mkdir -p "$D"
  cp build/linux/*.so* "$D/"
  cp build/linux/uchii packaging/install.sh packaging/uninstall.sh packaging/icon.png app/icon.svg "$D/"
  licences "$D"
  tar -C build -czf "dist/uchii-$VERSION-linux-x86_64.tar.gz" "uchii-$VERSION"
  echo "dist/uchii-$VERSION-linux-x86_64.tar.gz"
fi
if [[ $WHAT == windows || $WHAT == all ]]; then
  export_for Windows build/windows/uchii.exe
  scripts/helper.sh build/windows/uchii-helper.exe
  licences build/windows
  cp packaging/mingw-w64-COPYING.txt build/windows/licences/
  (cd build/windows && python3 -m zipfile -c "../../dist/uchii-$VERSION-windows-x86_64.zip" uchii.exe uchii-helper.exe *.dll licences)
  echo "dist/uchii-$VERSION-windows-x86_64.zip"
fi
