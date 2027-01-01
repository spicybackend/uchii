#!/usr/bin/env bash
# Runs the pinned Godot, fetching it the first time (about 1.4 GB with the
# export templates). Nothing is installed on the system.
set -euo pipefail
# Its COPYRIGHT.txt goes into packaging/Godot-COPYRIGHT.txt.
VERSION=4.8
TOOLS=${UCHII_TOOLS:-$HOME/.local/share/uchii-tools}
BIN=$TOOLS/Godot_v$VERSION-stable_linux.x86_64
TEMPLATES=$TOOLS/editor_data/export_templates/$VERSION.stable
FROM=https://github.com/godotengine/godot/releases/download/$VERSION-stable

fetch() { # <file>
  echo "Fetching $1" >&2
  curl -fL --progress-bar -o "$TOOLS/$1" "$FROM/$1"
  (cd "$TOOLS" && grep " $1\$" SHA512-SUMS.txt | sha512sum -c --quiet -)
}
mkdir -p "$TOOLS"
if [[ ! -x $BIN || ! -d $TEMPLATES ]]; then
  curl -fsSL -o "$TOOLS/SHA512-SUMS.txt" "$FROM/SHA512-SUMS.txt"
fi
if [[ ! -x $BIN ]]; then
  fetch "Godot_v$VERSION-stable_linux.x86_64.zip"
  (cd "$TOOLS" && python3 -m zipfile -e "Godot_v$VERSION-stable_linux.x86_64.zip" . && chmod +x "$BIN")
fi
touch "$TOOLS/._sc_" # keeps Godot's own settings in this folder
if [[ ! -d $TEMPLATES ]]; then
  fetch "Godot_v$VERSION-stable_export_templates.tpz"
  mkdir -p "$TEMPLATES.part"
  python3 - "$TOOLS/Godot_v$VERSION-stable_export_templates.tpz" "$TEMPLATES.part" <<'PY'
import sys, zipfile, os
z = zipfile.ZipFile(sys.argv[1])
for n in z.namelist():
    b = os.path.basename(n)
    if b in ("version.txt", "linux_release.x86_64", "linux_debug.x86_64", "windows_release_x86_64.exe", "windows_debug_x86_64.exe"):
        open(os.path.join(sys.argv[2], b), "wb").write(z.read(n))
        os.chmod(os.path.join(sys.argv[2], b), 0o755)
PY
  mv "$TEMPLATES.part" "$TEMPLATES"
  rm -f "$TOOLS"/*.tpz "$TOOLS"/*.zip
fi
exec "$BIN" "$@"
