#!/usr/bin/env bash
# Compiles the noosa leaves oracle (issue #26) against the original's sources and runs it from the
# repository root:
#   bash tools/oracle/run-noosa-leaves.sh > tests/fixtures/noosa_leaves.txt
# The noosa classes (TextureFilm, MovieClip, Tilemap, NinePatch, SkinnedBlock, BitmapText,
# RenderedText, the tweeners, Emitter, PixelParticle) come from ../spd-reference unchanged.
# tools/oracle/stubs-noosa-leaves supplies the fields of noosa's Game they read (frame time,
# timeTotal, the platform), tools/oracle/stubs-fonts the controller calls PlatformSupport makes, and
# tools/fonts/BakePlatform.java the original's getFont on libGDX 1.14.2 FreeType with a GL that does
# nothing (nothing is drawn: the oracle reads the vertices the classes build). libGDX and its
# desktop natives come from Maven Central into tools/oracle/lib.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$here/../.."
ref="$root/../spd-reference"
lib="${ORACLE_LIB:-$here/lib}"
# each oracle compiles into its own folder: agents run oracles side by side
out="${TEMP:-/tmp}/rd-oracle-noosa-leaves"
maven=https://repo1.maven.org/maven2/com/badlogicgames/gdx
jars=(
  "gdx/1.14.2/gdx-1.14.2.jar"
  "gdx-jnigen-loader/2.5.2/gdx-jnigen-loader-2.5.2.jar"
  "gdx-freetype/1.14.2/gdx-freetype-1.14.2.jar"
  "gdx-platform/1.14.2/gdx-platform-1.14.2-natives-desktop.jar"
  "gdx-freetype-platform/1.14.2/gdx-freetype-platform-1.14.2-natives-desktop.jar"
)
cp=()
for j in "${jars[@]}"; do
  f="$lib/$(basename "$j")"
  [ -f "$f" ] || curl -sSfL --create-dirs -o "$f" "$maven/$j"
  cp+=("$f")
done
src="$here/NoosaLeavesOracle.java"
# the stub Game first, so it wins over stubs-fonts' smaller one
srcpath=("$here/stubs-noosa-leaves" "$root/tools/fonts" "$here" "$here/stubs-fonts" "$ref/SPD-classes/src/main/java")
# java on Windows (Git Bash) takes Windows paths joined with ';'
sep=":"
if command -v cygpath >/dev/null; then
  sep=";"
  out="$(cygpath -w "$out")"
  src="$(cygpath -w "$src")"
  ref="$(cygpath -w "$ref")"
  for i in "${!cp[@]}"; do cp[i]="$(cygpath -w "${cp[i]}")"; done
  for i in "${!srcpath[@]}"; do srcpath[i]="$(cygpath -w "${srcpath[i]}")"; done
fi
join() { local IFS="$sep"; echo "$*"; }
rm -rf "$out"
mkdir -p "$out"
javac -nowarn -encoding UTF-8 -d "$out" -cp "$(join "${cp[@]}")" -sourcepath "$(join "${srcpath[@]}")" \
  -Xmaxerrs 20 "$src" 2>&1 | { grep -v "^Note:" >&2 || true; }
[ -f "$out/NoosaLeavesOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}
cd "$root"
java -Dspd.ref="$ref" -Dfile.encoding=UTF-8 -Dstdout.encoding=UTF-8 -cp "$out$sep$(join "${cp[@]}")" NoosaLeavesOracle "$@"
