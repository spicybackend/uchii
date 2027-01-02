#!/usr/bin/env bash
# usage: scripts/test.sh            all tests, in groups side by side
#        scripts/test.sh romm send  only app/tests/romm_tests.gd and send_tests.gd
set -euo pipefail
cd "$(dirname "$0")/.."
timeout -k 10 300 scripts/godot.sh --headless --path app --import > /dev/null 2>&1 || [[ $? -lt 124 ]] || { echo "FAIL Godot did not finish reading the project" >&2; exit 1; }
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
if [[ $# -gt 0 ]]; then
  RUNS=("$*")
else
  # One more than run_tests.gd names, for all the others.
  mapfile -t RUNS < <(seq 0 "$(sed -n '/^const GROUPS/,/^]/p' app/tests/run_tests.gd | grep -c '^	\[')")
fi
PIDS=()
for i in "${!RUNS[@]}"; do
  mkdir "$T/$i"
  # The tests write settings: never those of the Uchii installed here.
  XDG_DATA_HOME="$T/$i" UCHII_TESTS="${RUNS[$i]}" timeout -k 10 900 scripts/godot.sh --headless --path app --script res://tests/run_tests.gd > "$T/$i.log" 2>&1 &
  PIDS+=($!)
done
CODE=0
for i in "${!RUNS[@]}"; do
  wait "${PIDS[$i]}" || CODE=1
  grep -v "^[0-9]* checks, " "$T/$i.log" || true
  # One that ended early never says how many.
  grep -q "^[0-9]* checks, " "$T/$i.log" || { echo "FAIL the tests \"${RUNS[$i]}\" did not get to their end" >&2; CODE=1; }
done
# A mistake in a script ends only the test it happens in. What came after it
# never ran, and nothing counts as failed.
if grep -q "SCRIPT ERROR" "$T"/*.log; then
  echo "A script error ended a test early, see SCRIPT ERROR above." >&2
  CODE=1
fi
cat "$T"/*.log | awk '/^[0-9]+ checks, /{n += $1; f += $3} END {printf "%d checks, %d failed\n", n, f}'
exit "$CODE"
