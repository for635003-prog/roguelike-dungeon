#!/usr/bin/env bash
# Runs CursorOracle (noosa's Cursor, issue #148) against the original run-levelgen.sh builds (core,
# SPD-classes and services from ../spd-reference, unchanged, on JDK 17 and libGDX's headless
# backend), with the original's assets on the class path for the cursor images:
#   bash tools/oracle/run-cursor.sh > tests/fixtures/cursor.txt
# A first run builds the original by making floor 1 of seed 0 and throwing that away.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
ref="$here/../../../spd-reference"
cache="${ORACLE_CACHE:-$here/levelgen/.cache}"
lib="${ORACLE_LIB:-$here/lib}"
[ -f "$cache/original/.built" ] || bash "$here/run-levelgen.sh" --seed 0 --floors 1 >/dev/null

jdk="$cache/jdk-17.0.20.1+1"
out="$cache/cursor-oracle-148"
rm -rf "$out"
mkdir -p "$out"
sep=":"
win() { printf '%s' "$1"; }
if command -v cygpath >/dev/null; then
  sep=";"
  win() { cygpath -m "$1"; }
fi
cp="$(win "$cache/original")$sep$(win "$ref/core/src/main/assets")"
for j in "$lib"/*.jar; do cp="$cp$sep$(win "$j")"; done

"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" -cp "$cp" "$(win "$here/CursorOracle.java")" \
  2>&1 | grep -v '^Note:' >&2 || true
[ -f "$out/CursorOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}
exec "$jdk/bin/java" -Xmx256m -cp "$(win "$out")$sep$cp" CursorOracle
