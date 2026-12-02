#!/usr/bin/env bash
# Runs tools/oracle/BadgesOracle.java (issue #154) against the original that run-levelgen.sh builds
# headless from ../spd-reference, unchanged, on the JDK 17 it downloads, and prints what Badges'
# validators, Catalog and Bestiary do, for tests/spec/badges.spec.luau:
#   bash tools/oracle/run-badges.sh > tests/fixtures/badges.txt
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
out="${TEMP:-/tmp}/rd-oracle-badges"
rm -rf "$out"
mkdir -p "$out"
"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" -cp "$(join "${cp[@]}")" \
  "$(win "$here/BadgesOracle.java")" 2>&1 | grep -v '^Note:' >&2 || true
[ -f "$out/BadgesOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}
# GLog echoes every line to stdout as "[GAME] ..."; the oracle prints them itself
"$jdk/bin/java" -cp "$(join "$out" "${cp[@]}")" BadgesOracle | grep -v '^\[GAME\] '
