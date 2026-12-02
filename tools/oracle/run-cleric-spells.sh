#!/usr/bin/env bash
# Prints what the original's Cleric's spells give for fixed inputs and seeds,
# for tests/spec/cleric_spells.spec.luau:
#   bash tools/oracle/run-cleric-spells.sh > tests/fixtures/cleric_spells.txt
# Runs tools/oracle/ClericSpellsOracle.java against the whole original compiled headless by
# run-levelgen.sh (its JDK 17, jars and compiled classes in tools/oracle/levelgen/.cache and
# tools/oracle/lib); the first run builds them through run-levelgen.sh.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
ref="$here/../../../spd-reference"
lib="${ORACLE_LIB:-$here/lib}"
cache="${ORACLE_CACHE:-$here/levelgen/.cache}"
original="$cache/original"

if [ ! -f "$original/.built" ]; then
  bash "$here/run-levelgen.sh" --seed 1 --floors 1 >/dev/null
fi

jdk="$cache/jdk-17.0.20.1+1"
sep=":"
win() { printf '%s' "$1"; }
if command -v cygpath >/dev/null; then
  sep=";"
  win() { cygpath -m "$1"; }
fi
cp="$(win "$original")"
for j in gdx-1.14.2.jar gdx-jnigen-loader-2.5.2.jar gdx-backend-headless-1.14.2.jar \
  gdx-platform-1.14.2-natives-desktop.jar gdx-freetype-1.14.2.jar gdx-controllers-core-2.2.4.jar \
  json-20170516.jar; do
  cp="$cp$sep$(win "$lib/$j")"
done

out="$cache/cleric-spells-oracle"
rm -rf "$out"
mkdir -p "$out"
# the view stubs CellEmitter (stubs-wands) and AttackIndicator (stubs-cleric) are compiled into the
# oracle's directory, which comes first on the class path, so they stand in for the original's
"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" -cp "$cp" "$(win "$here/ClericSpellsOracle.java")" \
  "$(win "$here/stubs-wands/com/shatteredpixel/shatteredpixeldungeon/effects/CellEmitter.java")" \
  "$(win "$here/stubs-cleric/com/shatteredpixel/shatteredpixeldungeon/ui/AttackIndicator.java")" \
  2>&1 | grep -v '^Note:' | grep -v 'internal proprietary API' | grep -v 'sun.misc.Unsafe' | grep -v '^\s*\^' \
  | grep -v 'warning' >&2 || true
[ -f "$out/ClericSpellsOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}
exec "$jdk/bin/java" -cp "$(win "$out")$sep$cp$sep$(win "$ref/core/src/main/assets")" ClericSpellsOracle
