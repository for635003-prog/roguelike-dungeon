#!/usr/bin/env bash
# Runs PrisonMobsOracle (the prison mobs, Tengu and the elementals) against the original built
# headless by
# run-levelgen.sh (the whole of ../spd-reference compiled unchanged on Temurin 17, in
# tools/oracle/levelgen/.cache or $ORACLE_CACHE), from the repository root:
#   bash tools/oracle/run-prison-mobs.sh | grep -v '^\[GAME\]' > tests/fixtures/prison_mobs.txt
# The first run builds the original through run-levelgen.sh (it downloads the JDK and the jars).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
ref="$here/../../../spd-reference"
lib="${ORACLE_LIB:-$here/lib}"
cache="${ORACLE_CACHE:-$here/levelgen/.cache}"
original="$cache/original"
jdk="$cache/jdk-17.0.20.1+1"

if [ ! -f "$original/.built" ]; then
  bash "$here/run-levelgen.sh" --seed 1 --floors 1 >/dev/null
fi

jars="gdx-1.14.2.jar gdx-jnigen-loader-2.5.2.jar gdx-backend-headless-1.14.2.jar
gdx-platform-1.14.2-natives-desktop.jar gdx-freetype-1.14.2.jar gdx-controllers-core-2.2.4.jar
json-20170516.jar"
cp=()
for j in $jars; do cp+=("$lib/$j"); done

out="$cache/prison-mobs-oracle"
assets="$ref/core/src/main/assets"
sep=":"
win() { printf '%s' "$1"; }
if command -v cygpath >/dev/null; then
  sep=";"
  win() { cygpath -m "$1"; }
fi
join() {
  local s="" p
  for p in "$@"; do s="$s${s:+$sep}$(win "$p")"; done
  printf '%s' "$s"
}

rm -rf "$out"
mkdir -p "$out"
# the filter never fails, so with pipefail the pipeline fails exactly when javac does
"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" -cp "$(join "$original" "${cp[@]}")" \
  "$(win "$here/PrisonMobsOracle.java")" 2>&1 | { grep -v '^Note:' || true; } >&2
exec "$jdk/bin/java" -Xmx256m -Dfile.encoding=UTF-8 -Dstdout.encoding=UTF-8 \
  -cp "$(join "$out" "$original" "$assets" "${cp[@]}")" PrisonMobsOracle
