#!/usr/bin/env bash
# Prints what the original's tilemaps (tiles/), its fog of war and the custom tiles make of the
# original's own floors 1-5, for tests/spec/tiles.spec.luau:
#   bash tools/oracle/run-tiles.sh > tests/fixtures/tiles.txt
# Runs tools/oracle/TilesOracle.java against the whole original compiled headless by
# run-levelgen.sh (its JDK 17, jars and compiled classes in tools/oracle/levelgen/.cache and
# tools/oracle/lib, or ORACLE_CACHE and ORACLE_LIB); the first run builds them through
# run-levelgen.sh. The floors are read from the levelgen fixtures named below.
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

# its own folder under the cache: other oracles compile into theirs
out="$cache/tiles-oracle"
rm -rf "$out"
mkdir -p "$out"
"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" -cp "$cp" "$(win "$here/TilesOracle.java")" \
  2>&1 | grep -v '^Note:' | grep -v 'internal proprietary API' | grep -v 'sun.misc.Unsafe' | grep -v '^\s*\^' \
  | grep -v 'warning' >&2 || true
[ -f "$out/TilesOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}
fixtures=()
for s in 1 2 3 8 13; do
  fixtures+=("$(win "$root/tests/fixtures/levels/seed-$s.json")")
done
exec "$jdk/bin/java" -Xmx512m -cp "$(win "$out")$sep$cp$sep$(win "$ref/core/src/main/assets")" TilesOracle "${fixtures[@]}"
