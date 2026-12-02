#!/usr/bin/env bash
# Compiles an oracle of the utilities package (issue #3) against the original's sources and runs it:
#   tools/oracle/run-utils.sh UtilsOracle > tests/fixtures/utils.txt
#   tools/oracle/run-utils.sh UtilsMechanicsOracle > tests/fixtures/utils_mechanics.txt
# Like run.sh, but the core classes it needs (mechanics/*, utils/DungeonSeed) are compiled from
# ../spd-reference unchanged, and tools/oracle/stubs-utils supplies the engine and game pieces
# they touch: noosa Game, a Dungeon holding a fixed Level, Actor.findChar, and
# ShatteredPixelDungeon counting reported exceptions.
set -euo pipefail
name="${1:?usage: run-utils.sh <OracleClass>}"
here="$(cd "$(dirname "$0")" && pwd)"
ref="$here/../../../spd-reference"
core="$ref/core/src/main/java/com/shatteredpixel/shatteredpixeldungeon"
out="${TEMP:-/tmp}/rd-oracle-utils"
gdx="${ORACLE_LIB:-$here/lib}/gdx-1.14.2.jar"
[ -f "$gdx" ] || curl -sSfL --create-dirs -o "$gdx" \
  https://repo1.maven.org/maven2/com/badlogicgames/gdx/gdx/1.14.2/gdx-1.14.2.jar
mkdir -p "$out"
sources=(
  "$here/$name.java"
  "$core/mechanics/Ballistica.java"
  "$core/mechanics/ConeAOE.java"
  "$core/mechanics/ShadowCaster.java"
  "$core/utils/DungeonSeed.java"
)
# java on Windows (Git Bash) takes Windows paths joined with ';'
sep=":"
if command -v cygpath >/dev/null; then
  sep=";"
  out="$(cygpath -w "$out")"
  gdx="$(cygpath -w "$gdx")"
  here="$(cygpath -w "$here")"
  ref="$(cygpath -w "$ref")"
  for i in "${!sources[@]}"; do sources[$i]="$(cygpath -w "${sources[$i]}")"; done
fi
# UtilsOracle has non-ASCII literals; without -encoding, JDK 17 and older read them in the
# platform charset (windows-1251 on a Russian Windows) and print other inputs
javac -nowarn -encoding UTF-8 -d "$out" -cp "$gdx" \
  -sourcepath "$here/stubs-utils$sep$ref/SPD-classes/src/main/java" \
  "${sources[@]}" 2>&1 | grep -v "^Note:" >&2 || true
java -cp "$out$sep$gdx" "$name"
