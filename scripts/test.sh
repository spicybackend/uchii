#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/godot.sh --headless --path app --import > /dev/null 2>&1 || true
# The tests write settings: never those of the Uchii installed here.
XDG_DATA_HOME=$(mktemp -d); export XDG_DATA_HOME
SAID=$(mktemp)
trap 'rm -rf "$XDG_DATA_HOME" "$SAID"' EXIT
CODE=0
scripts/godot.sh --headless --path app --script res://tests/run_tests.gd 2>&1 | tee "$SAID" || CODE=$?
# A mistake in a script ends only the test it happens in. What came after it
# never ran, and nothing counts as failed.
if grep -q "SCRIPT ERROR" "$SAID"; then
  echo "A script error ended a test early, see SCRIPT ERROR above." >&2
  [[ $CODE != 0 ]] || CODE=1
fi
exit "$CODE"
