#!/usr/bin/env bash
# Prints what the original's exotic scrolls and spells do on a test level under seeds, for
# tests/spec/scrolls_spells_effects.spec.luau:
#   bash tools/oracle/run-scrolls-spells-effects.sh > tests/fixtures/scrolls_spells_effects.txt
# Runs tools/oracle/ScrollsSpellsEffectsOracle.java against the whole original compiled headless by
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

out="$cache/scrolls-spells-effects-oracle"
rm -rf "$out"
mkdir -p "$out"
# ScrollOfEnchantment's two windows (stubs-enchant) are compiled on their own, under the nested classes'
# binary names, into the oracle's directory, which comes first on the class path
stubs="$here/stubs-enchant/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic"
"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" -cp "$cp" \
  "$(win "$stubs/ScrollOfEnchantment\$WndEnchantSelect.java")" "$(win "$stubs/ScrollOfEnchantment\$WndGlyphSelect.java")" \
  2>&1 | grep -v '^Note:' >&2 || true
[ -f "$out/com/shatteredpixel/shatteredpixeldungeon/items/scrolls/exotic/ScrollOfEnchantment\$WndGlyphSelect.class" ] || {
  echo "compiling the window stubs failed" >&2
  exit 1
}
# the view stub CellEmitter (stubs-wands) is compiled into the oracle's directory, which comes first
# on the class path, so it stands in for the original's
"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" -cp "$cp" "$(win "$here/ScrollsSpellsEffectsOracle.java")" \
  "$(win "$here/stubs-wands/com/shatteredpixel/shatteredpixeldungeon/effects/CellEmitter.java")" \
  2>&1 | grep -v '^Note:' | grep -v 'internal proprietary API' | grep -v 'sun.misc.Unsafe' | grep -v '^\s*\^' \
  | grep -v 'warning' >&2 || true
[ -f "$out/ScrollsSpellsEffectsOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}
exec "$jdk/bin/java" -Xmx384m -cp "$(win "$out")$sep$cp$sep$(win "$ref/core/src/main/assets")" ScrollsSpellsEffectsOracle
