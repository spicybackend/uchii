#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/godot.sh --headless --path app --import > /dev/null 2>&1 || true
scripts/godot.sh --headless --path app --script res://tests/run_tests.gd
