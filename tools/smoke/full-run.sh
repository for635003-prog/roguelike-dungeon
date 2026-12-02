#!/usr/bin/env bash
# The long whole-game smoke run (issue #153): every hero class on several seeds, floor 1 to the
# Amulet, each run in its own Lune process with a wall-clock limit (a runaway loop in the game
# cannot be stopped from inside Lune). From the repository root:
#   bash tools/smoke/full-run.sh [OUT_DIR] [JOBS]
# Classes and seeds can be narrowed: SMOKE_CLASSES="MAGE ROGUE" SMOKE_SEEDS="SMOKE-1" bash ...
# Each run's log goes to OUT_DIR/<class>-<seed>.log; a table of results is printed at the end and
# the script fails when any run has a finding or did not finish.
set -uo pipefail
export PATH="$HOME/.rokit/bin:$PATH"
OUT="${1:-${TEMP:-/tmp}/rd-smoke}"
JOBS="${2:-2}"
CLASSES="${SMOKE_CLASSES:-WARRIOR MAGE ROGUE HUNTRESS DUELIST CLERIC}"
SEEDS="${SMOKE_SEEDS:-SMOKE-1 SMOKE-2 SMOKE-3}"
LIMIT="${SMOKE_LIMIT:-1500}"
mkdir -p "$OUT"

runs=()
for c in $CLASSES; do
	for s in $SEEDS; do
		runs+=("$c $s")
	done
done

one() {
	local c="$1" s="$2"
	timeout "$LIMIT" lune run tools/smoke/run_one "$c" "$s" >"$OUT/$c-$s.log" 2>&1
	local code=$?
	if [ "$code" -eq 124 ]; then
		echo "@@RESULT $c $s TIMEOUT after ${LIMIT}s (last floor: $(grep -o 'floor [0-9]*' "$OUT/$c-$s.log" | tail -1))" >>"$OUT/$c-$s.log"
	fi
}

running=0
for r in "${runs[@]}"; do
	one $r &
	running=$((running + 1))
	if [ "$running" -ge "$JOBS" ]; then
		wait -n
		running=$((running - 1))
	fi
done
wait

failed=0
for r in "${runs[@]}"; do
	set -- $r
	line=$(grep '^@@RESULT' "$OUT/$1-$2.log" | tail -1)
	if [ -z "$line" ]; then
		line="@@RESULT $1 $2 CRASHED: $(tail -3 "$OUT/$1-$2.log" | tr '\n' ' ')"
	fi
	echo "$line"
	case "$line" in
	*"findings=0"*) ;;
	*) failed=1 ;;
	esac
done
grep -h '^@@FINDING' "$OUT"/*.log | sort | uniq -c | sort -rn | head -40
exit $failed
