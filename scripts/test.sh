#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/godot.sh --headless --path app --import > /dev/null 2>&1 || true
# The tests write settings: never those of the Uchii installed here.
XDG_DATA_HOME=$(mktemp -d); export XDG_DATA_HOME
trap 'rm -rf "$XDG_DATA_HOME"' EXIT
scripts/godot.sh --headless --path app --script res://tests/run_tests.gd
