#!/usr/bin/env bash
# Prints what the original's sprite classes do, for tests/spec/sprites.spec.luau:
#   bash tools/oracle/run-sprites.sh > tests/fixtures/sprites.txt
# Runs tools/oracle/SpritesOracle.java against the whole original compiled headless by
# run-levelgen.sh (its JDK 17, jars and compiled classes in tools/oracle/levelgen/.cache and
# tools/oracle/lib); the first run builds them through run-levelgen.sh. The original's assets are on
# the classpath, where libGDX's headless internal files find the PNGs.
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

out="$cache/sprites-oracle"
rm -rf "$out"
mkdir -p "$out"
"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" -cp "$cp" "$(win "$here/SpritesOracle.java")" \
  2>&1 | grep -v '^Note:' | grep -v 'internal proprietary API' | grep -v 'sun.misc.Unsafe' | grep -v '^\s*\^' \
  | grep -v 'warning' >&2 || true
[ -f "$out/SpritesOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}
exec "$jdk/bin/java" -Xmx256m -Dfile.encoding=UTF-8 -Dstdout.encoding=UTF-8 \
  -cp "$(win "$out")$sep$cp$sep$(win "$ref/core/src/main/assets")" SpritesOracle
