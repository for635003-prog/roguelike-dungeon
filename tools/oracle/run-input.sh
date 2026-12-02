#!/usr/bin/env bash
# Runs an input script through the original's input package (issue #27) and prints what each
# listener and area is told:
#   bash tools/oracle/run-input.sh tests/fixtures/input_script.txt > tests/fixtures/input.txt
# The original is the one run-levelgen.sh builds (core, SPD-classes and services from
# ../spd-reference, unchanged, on JDK 17 and libGDX's headless backend); a first run builds it by
# making floor 1 of seed 0 and throwing that away. InputOracle.java is compiled against it.
set -euo pipefail
script="${1:?usage: run-input.sh <script>}"
here="$(cd "$(dirname "$0")" && pwd)"
cache="${ORACLE_CACHE:-$here/levelgen/.cache}"
lib="${ORACLE_LIB:-$here/lib}"
[ -f "$cache/original/.built" ] || bash "$here/run-levelgen.sh" --seed 0 --floors 1 >/dev/null

jdk="$cache/jdk-17.0.20.1+1"
out="${TEMP:-/tmp}/rd-oracle-input"
rm -rf "$out"
mkdir -p "$out"
sep=":"
win() { printf '%s' "$1"; }
if command -v cygpath >/dev/null; then
  sep=";"
  win() { cygpath -m "$1"; }
fi
cp="$(win "$cache/original")"
for j in "$lib"/*.jar; do cp="$cp$sep$(win "$j")"; done

"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" -cp "$cp" "$(win "$here/InputOracle.java")" \
  2>&1 | grep -v '^Note:' >&2 || true
[ -f "$out/InputOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}
exec "$jdk/bin/java" -cp "$(win "$out")$sep$cp" InputOracle "$(win "$script")"
