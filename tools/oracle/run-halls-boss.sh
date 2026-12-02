#!/usr/bin/env bash
# Runs HallsBossOracle (Yog-Dzewa, its fists and the last floors) against the original built headless by
# run-levelgen.sh (the whole of ../spd-reference compiled unchanged on Temurin 17, in
# tools/oracle/levelgen/.cache or $ORACLE_CACHE), from the repository root:
#   bash tools/oracle/run-halls-boss.sh > tests/fixtures/halls_boss.txt
# tools/oracle/stubs-traps (CellEmitter and Wound, which fail with no scene, and MissileSprite and
# MagicMissile, which land at once) is compiled into the oracle's own directory, which comes first
# on the class path, with tools/oracle/stubs-halls's Beam (Yog-Dzewa's rays, with no texture);
# everything else is the original's.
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

out="$cache/halls-boss-oracle"
assets="$ref/core/src/main/assets"
stubs="$here/stubs-traps/com/shatteredpixel/shatteredpixeldungeon"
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
  "$(win "$stubs/effects/CellEmitter.java")" "$(win "$stubs/effects/Wound.java")" \
  "$(win "$stubs/effects/MagicMissile.java")" "$(win "$stubs/sprites/MissileSprite.java")" \
  "$(win "$here/stubs-halls/com/shatteredpixel/shatteredpixeldungeon/effects/Beam.java")" \
  "$(win "$here/HallsBossOracle.java")" \
  2>&1 | { grep -v '^Note:' || true; } >&2
# --add-opens: as the traps oracle, in case a record shuffles with java.util.Collections
exec "$jdk/bin/java" -Xmx256m -Dfile.encoding=UTF-8 -Dstdout.encoding=UTF-8   --add-opens java.base/java.util=ALL-UNNAMED \
  -cp "$(join "$out" "$original" "$assets" "${cp[@]}")" HallsBossOracle
