#!/usr/bin/env bash
# Builds helper/windows.c, what Uchii asks Windows itself for.
# usage: scripts/helper.sh <file.exe>
# The pinned Zig compiler is fetched the first time (55 MB) and builds for
# Windows from anywhere. Nothing is installed on the system.
set -euo pipefail
OUT=$(realpath -m "$1")
cd "$(dirname "$0")/.."
VERSION=0.17.1
SUM=3581863e3cbcfd0fce0efc682ce7e9e93da96668a977791d356a26d2a7e9b17a
NAME=zig-x86_64-linux-$VERSION
TOOLS=${UCHII_TOOLS:-$HOME/.local/share/uchii-tools}
if [[ ! -x $TOOLS/$NAME/zig ]]; then
  mkdir -p "$TOOLS"
  T=$(mktemp -d "$TOOLS/zig.XXXX"); trap 'rm -rf "$T"' EXIT
  curl -fsSL -o "$T/zig.tar.xz" "https://ziglang.org/download/$VERSION/$NAME.tar.xz"
  echo "$SUM  $T/zig.tar.xz" | sha256sum -c --quiet -
  tar -C "$T" -xJf "$T/zig.tar.xz"
  mv "$T/$NAME" "$TOOLS/$NAME"
fi
mkdir -p "$(dirname "$OUT")"
ZIG_GLOBAL_CACHE_DIR=$TOOLS/zig-cache ZIG_LOCAL_CACHE_DIR=$TOOLS/zig-cache \
  "$TOOLS/$NAME/zig" cc -target x86_64-windows-gnu -Os -s -Wall -Wextra -Werror -o "$OUT" helper/windows.c -lole32 -lpowrprof -luser32 -ladvapi32 -lshell32
rm -f "${OUT%.exe}.pdb"
