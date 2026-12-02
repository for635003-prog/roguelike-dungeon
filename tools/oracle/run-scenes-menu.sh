#!/usr/bin/env bash
# Prints what the original's menu scenes do (every scenes/ class but GameScene, CellSelector and
# InterlevelScene), each laid out under several screens, and what their buttons do, for
# tests/spec/scenes_menu.spec.luau:
#   bash tools/oracle/run-scenes-menu.sh > tests/fixtures/scenes_menu.txt
# Runs tools/oracle/MenuScenesOracle.java and MenuScenesCases.java (with UiCoreOracle.java's tree
# dump and taps) against the whole original compiled unchanged and headless by run-levelgen.sh (its
# JDK 17, jars and compiled classes in ORACLE_CACHE and ORACLE_LIB); the first run builds them
# through run-levelgen.sh. Text is measured by the original's getFont on libGDX's FreeType through
# tools/fonts/BakePlatform.java, whose desktop natives jar is fetched from Maven Central into
# ORACLE_LIB when missing. The original's assets are on the classpath, where libGDX's headless
# internal files find the PNGs. The preferences and files of an earlier run are removed first.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$here/../.."
ref="$root/../spd-reference"
lib="${ORACLE_LIB:-$here/lib}"
cache="${ORACLE_CACHE:-$here/levelgen/.cache}"
original="$cache/original"

if [ ! -f "$original/.built" ]; then
  bash "$here/run-levelgen.sh" --seed 1 --floors 1 >/dev/null
fi

ft="gdx-freetype-platform-1.14.2-natives-desktop.jar"
[ -f "$lib/$ft" ] || curl -sSfL --create-dirs -o "$lib/$ft" \
  "https://repo1.maven.org/maven2/com/badlogicgames/gdx/gdx-freetype-platform/1.14.2/$ft"

jdk="$cache/jdk-17.0.20.1+1"
sep=":"
win() { printf '%s' "$1"; }
if command -v cygpath >/dev/null; then
  sep=";"
  win() { cygpath -m "$1"; }
fi
cp="$(win "$original")"
for j in gdx-1.14.2.jar gdx-jnigen-loader-2.5.2.jar gdx-backend-headless-1.14.2.jar \
  gdx-platform-1.14.2-natives-desktop.jar gdx-freetype-1.14.2.jar "$ft" gdx-controllers-core-2.2.4.jar \
  json-20170516.jar; do
  cp="$cp$sep$(win "$lib/$j")"
done

out="$cache/scenes-menu-oracle"
rm -rf "$out"
mkdir -p "$out"
"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" -cp "$cp" \
  "$(win "$root/tools/fonts/BakePlatform.java")" "$(win "$here/UiCoreOracle.java")" \
  "$(win "$here/UiCoreCases.java")" "$(win "$here/UiSharedCases.java")" \
  "$(win "$here/MenuScenesOracle.java")" "$(win "$here/MenuScenesCases.java")" \
  2>&1 | grep -v '^Note:' | grep -v 'internal proprietary API' | grep -v 'sun.misc.Unsafe' | grep -v '^\s*\^' \
  | grep -v 'warning' >&2 || true
[ -f "$out/MenuScenesOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}
rm -rf "$HOME/AppData/Local/Temp/rd-105/prefs" "$HOME/AppData/Local/Temp/rd-105/files"
cd "$root"
exec "$jdk/bin/java" -Xmx384m -Dspd.ref="$(win "$ref")" -Dfile.encoding=UTF-8 -Dstdout.encoding=UTF-8 \
  -cp "$(win "$out")$sep$cp$sep$(win "$ref/core/src/main/assets")" MenuScenesOracle
