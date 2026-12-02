#!/usr/bin/env bash
# Runs tools/oracle/ArmorOracle.java against the original built headless (the build of
# run-levelgen.sh: ../spd-reference compiled unchanged on JDK 17, libGDX's headless backend) and
# prints what the armor, glyphs, curses, keys, bags and journal pages give, for
# tests/spec/armor.spec.luau, glyphs.spec.luau and armor_misc.spec.luau:
#   bash tools/oracle/run-armor.sh > tests/fixtures/armor.txt
# The first run builds the original through run-levelgen.sh (one floor of seed 1, thrown away).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
cache="${ORACLE_CACHE:-$here/levelgen/.cache}"
if [ ! -f "$cache/original/.built" ]; then
  bash "$here/run-levelgen.sh" --seed 1 --floors 1 >/dev/null
fi
jdk="$cache/jdk-17.0.20.1+1"
lib="${ORACLE_LIB:-$here/lib}"
assets="$here/../../../spd-reference/core/src/main/assets"
out="$cache/armor-oracle"
sep=":"
win() { printf '%s' "$1"; }
if command -v cygpath >/dev/null; then
  sep=";"
  win() { cygpath -m "$1"; }
fi
cp="$(win "$cache/original")"
for j in "$lib"/*.jar; do cp="$cp$sep$(win "$j")"; done
rm -rf "$out"
mkdir -p "$out"
"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" -cp "$cp" "$(win "$here/ArmorOracle.java")" \
  2>&1 | grep -v '^Note:' >&2 || true
[ -f "$out/ArmorOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}
exec "$jdk/bin/java" -cp "$(win "$out")$sep$cp$sep$(win "$assets")" ArmorOracle
