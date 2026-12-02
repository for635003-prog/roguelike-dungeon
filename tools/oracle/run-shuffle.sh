#!/usr/bin/env bash
# Runs tools/oracle/ShuffleOracle.java (issue #74) against the original that run-levelgen.sh builds
# headless from ../spd-reference, unchanged, on the JDK 17 it downloads:
#   bash tools/oracle/run-shuffle.sh > tests/fixtures/shuffle.txt
# When that build is not there yet, run-levelgen.sh is run once for seed 1 to make it.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
lib="${ORACLE_LIB:-$here/lib}"
cache="${ORACLE_CACHE:-$here/levelgen/.cache}"
original="$cache/original"
assets="$here/../../../spd-reference/core/src/main/assets"
jdk="$cache/jdk-17.0.20.1+1"

if [ ! -f "$original/.built" ]; then
  bash "$here/run-levelgen.sh" --seed 1 --floors 1 >/dev/null
fi

sep=":"
win() { printf '%s' "$1"; }
if command -v cygpath >/dev/null; then
  sep=";"
  win() { cygpath -m "$1"; }
fi
join() {
  local out="" p
  for p in "$@"; do out="$out${out:+$sep}$(win "$p")"; done
  printf '%s' "$out"
}
cp=("$original" "$assets")
for j in "$lib"/*.jar; do cp+=("$j"); done

# each oracle compiles into its own folder: agents run oracles side by side
out="${TEMP:-/tmp}/rd-oracle-shuffle"
rm -rf "$out"
mkdir -p "$out"
"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" -cp "$(join "${cp[@]}")" \
  "$(win "$here/ShuffleOracle.java")" 2>&1 | grep -v '^Note:' >&2 || true
[ -f "$out/ShuffleOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}
# --add-opens: the oracle sets java.util.Collections' static generator by reflection
exec "$jdk/bin/java" -Xmx256m --add-opens java.base/java.util=ALL-UNNAMED \
  -cp "$(join "$out" "${cp[@]}")" ShuffleOracle
