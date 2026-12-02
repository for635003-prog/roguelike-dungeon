#!/usr/bin/env bash
# Compiles one of the font tools against the original's sources and libGDX 1.14.2 with its FreeType,
# and runs it from the repository root:
#   bash tools/fonts/run.sh FontBaker                                  (writes src/shared/Assets/Fonts)
#   bash tools/fonts/run.sh FontsOracle > tests/fixtures/fonts.txt     (tools/oracle/FontsOracle.java)
# The class is looked up in tools/fonts, then tools/oracle. Original classes come from
# ../spd-reference as they are; tools/oracle/stubs-fonts and tools/oracle/stubs supply the engine
# pieces they touch. libGDX and its desktop natives come from Maven Central into tools/oracle/lib.
set -euo pipefail
name="${1:?usage: run.sh <Class> [args]}"
shift
here="$(cd "$(dirname "$0")" && pwd)"
root="$here/../.."
ref="$root/../spd-reference"
lib="$root/tools/oracle/lib"
out="${TEMP:-/tmp}/rd-fonts"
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
src="$here/$name.java"
[ -f "$src" ] || src="$root/tools/oracle/$name.java"
mkdir -p "$out"
srcpath=("$here" "$root/tools/oracle" "$root/tools/oracle/stubs-fonts" "$root/tools/oracle/stubs" "$ref/SPD-classes/src/main/java")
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
javac -nowarn -encoding UTF-8 -d "$out" -cp "$(join "${cp[@]}")" -sourcepath "$(join "${srcpath[@]}")" \
  -Xmaxerrs 20 "$src" 2>&1 | { grep -v "^Note:" >&2 || true; }
cd "$root"
java -Dspd.ref="$ref" -Dfile.encoding=UTF-8 -Dstdout.encoding=UTF-8 -cp "$out$sep$(join "${cp[@]}")" "$name" "$@"
