#!/usr/bin/env bash
# Prints what the original's mob and NPC sprites outside the sewers do, for
# tests/spec/sprites_rest.spec.luau:
#   bash tools/oracle/run-sprites-rest.sh > tests/fixtures/sprites_rest.txt
# Runs tools/oracle/SpritesRestOracle.java against the whole original compiled headless by
# run-levelgen.sh (its JDK 17, jars and compiled classes in tools/oracle/levelgen/.cache and
# tools/oracle/lib); the first run builds them through run-levelgen.sh. The original's assets are on
# the classpath, where libGDX's headless internal files find the PNGs. The recording view stubs of
# stubs-sprites-rest (MagicMissile, Beam, Lightning, Splash, Sample) are compiled into the oracle's
# directory, which comes first on the class path, so they stand in for the original's.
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

stubs="$here/stubs-sprites-rest"
fx="$stubs/com/shatteredpixel/shatteredpixeldungeon/effects"
out="$cache/sprites-rest-oracle"
rm -rf "$out"
mkdir -p "$out"
"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" -cp "$cp" \
  "$(win "$stubs/oracle/Rec.java")" "$(win "$fx/MagicMissile.java")" "$(win "$fx/Beam.java")" \
  "$(win "$fx/Lightning.java")" "$(win "$fx/Splash.java")" \
  "$(win "$stubs/com/watabou/noosa/audio/Sample.java")" "$(win "$here/SpritesRestOracle.java")" \
  2>&1 | grep -v '^Note:' | grep -v 'internal proprietary API' | grep -v 'sun.misc.Unsafe' | grep -v '^\s*\^' \
  | grep -v 'warning' >&2 || true
[ -f "$out/SpritesRestOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}
exec "$jdk/bin/java" -Xmx256m -Dfile.encoding=UTF-8 -Dstdout.encoding=UTF-8 \
  -cp "$(win "$out")$sep$cp$sep$(win "$ref/core/src/main/assets")" SpritesRestOracle
