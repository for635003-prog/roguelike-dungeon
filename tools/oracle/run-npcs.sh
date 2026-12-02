#!/usr/bin/env bash
# Runs tools/oracle/NpcsOracle.java against the original built headless (the build of
# run-levelgen.sh: ../spd-reference compiled unchanged on JDK 17, libGDX's headless backend) and
# prints what the NPCs (shopkeepers, the imp, wandmaker and blacksmith with their quests, the mirror
# and prismatic images) do, for tests/spec/npcs.spec.luau:
#   bash tools/oracle/run-npcs.sh > tests/fixtures/npcs.txt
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
out="$cache/npcs-oracle"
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
"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" -cp "$cp" "$(win "$here/NpcsOracle.java")" \
  2>&1 | grep -v '^Note:' >&2 || true
[ -f "$out/NpcsOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}
exec "$jdk/bin/java" -Xmx384m -cp "$(win "$out")$sep$cp$sep$(win "$assets")" NpcsOracle
