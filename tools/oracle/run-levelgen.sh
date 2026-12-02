#!/usr/bin/env bash
# Builds the original (core, SPD-classes, services from ../spd-reference, unchanged) on libGDX's
# headless backend and prints what a seed's floors hold; tools/oracle/levelgen/README.md has the
# format:
#   bash tools/oracle/run-levelgen.sh --seed 1 > tests/fixtures/levels/seed-1.json
#   bash tools/oracle/run-levelgen.sh --rooms --seed 1 > tests/fixtures/levels/rooms-seed-1.json
# Jars go to tools/oracle/lib, the JDK and the compiled original to tools/oracle/levelgen/.cache;
# both are gitignored. LEVELGEN_REBUILD=1 compiles the original again.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
ref="$here/../../../spd-reference"
lib="${ORACLE_LIB:-$here/lib}"
cache="${ORACLE_CACHE:-$here/levelgen/.cache}"
mkdir -p "$lib" "$cache"

# JDK 17: the build the original's desktop release bundles (desktop/build.gradle), so HashMap order
# is JDK 17's (docs/PORTING.md section 9)
jdk="$cache/jdk-17.0.20.1+1"
if [ ! -x "$jdk/bin/java" ] && [ ! -x "$jdk/bin/java.exe" ]; then
  url="https://github.com/adoptium/temurin17-binaries/releases/download/jdk-17.0.20.1%2B1"
  case "$(uname -s)" in
    MINGW* | MSYS* | CYGWIN*)
      curl -sSfL -o "$cache/jdk17.zip" "$url/OpenJDK17U-jdk_x64_windows_hotspot_17.0.20.1_1.zip"
      (cd "$cache" && unzip -q jdk17.zip && rm jdk17.zip)
      ;;
    Linux)
      curl -sSfL "$url/OpenJDK17U-jdk_x64_linux_hotspot_17.0.20.1_1.tar.gz" | tar -xz -C "$cache"
      ;;
    *)
      echo "no JDK 17 download for $(uname -s); unpack Temurin 17.0.20.1+1 into $jdk" >&2
      exit 1
      ;;
  esac
fi

# the dependencies core and SPD-classes declare (their build.gradle files), plus the headless
# backend and the desktop natives it loads
maven=https://repo1.maven.org/maven2
jars="
com/badlogicgames/gdx/gdx/1.14.2/gdx-1.14.2.jar
com/badlogicgames/gdx/gdx-jnigen-loader/2.5.2/gdx-jnigen-loader-2.5.2.jar
com/badlogicgames/gdx/gdx-backend-headless/1.14.2/gdx-backend-headless-1.14.2.jar
com/badlogicgames/gdx/gdx-platform/1.14.2/gdx-platform-1.14.2-natives-desktop.jar
com/badlogicgames/gdx/gdx-freetype/1.14.2/gdx-freetype-1.14.2.jar
com/badlogicgames/gdx-controllers/gdx-controllers-core/2.2.4/gdx-controllers-core-2.2.4.jar
org/json/json/20170516/json-20170516.jar
"
cp=()
for j in $jars; do
  f="$lib/${j##*/}"
  [ -f "$f" ] || curl -sSfL --create-dirs -o "$f" "$maven/$j"
  cp+=("$f")
done

original="$cache/original"
# LEVELGEN_OUT names the directory the oracle's own classes go to, so two worktrees sharing one
# ORACLE_CACHE can run it at the same time
oracle="$cache/${LEVELGEN_OUT:-oracle}"
assets="$ref/core/src/main/assets"
source="$ref/core/src/main/java"
sep=":"
win() { printf '%s' "$1"; }
if command -v cygpath >/dev/null; then
  sep=";"
  win() { cygpath -m "$1"; }
fi
join() {
  local out="" p
  for p in "$@"; do out="$out${out:+$sep}$(win "$p")"; done
  printf '%s' "$out"
}
javac="$jdk/bin/javac"
java="$jdk/bin/java"

if [ ! -f "$original/.built" ] || [ "${LEVELGEN_REBUILD:-}" = 1 ]; then
  rm -rf "$original"
  mkdir -p "$original"
  list="$cache/sources.txt"
  find "$ref/SPD-classes/src/main/java" "$ref/core/src/main/java" "$ref/services/src/main/java" \
    -name '*.java' | sort >"$list"
  if command -v cygpath >/dev/null; then
    cygpath -m -f "$list" >"$list.win"
    mv "$list.win" "$list"
  fi
  # -g keeps local variable names for the rooms mode's breakpoint; --release 11 is the original's
  # appJavaCompatibility
  "$javac" -nowarn -g -encoding UTF-8 --release 11 -d "$(win "$original")" \
    -cp "$(join "${cp[@]}")" "@$(win "$list")" 2>&1 | grep -v '^Note:' >&2 || true
  [ -f "$original/com/shatteredpixel/shatteredpixeldungeon/Dungeon.class" ] || {
    echo "compiling the original failed" >&2
    exit 1
  }
  touch "$original/.built"
fi

rm -rf "$oracle"
mkdir -p "$oracle"
"$javac" -nowarn -encoding UTF-8 -d "$(win "$oracle")" -cp "$(join "$original" "${cp[@]}")" \
  "$(win "$here/levelgen/LevelGenRng.java")" "$(win "$here/levelgen/LevelGenJson.java")" \
  "$(win "$here/levelgen/LevelGenOracle.java")" "$(win "$here/levelgen/LevelGenRooms.java")" \
  2>&1 | grep -v '^Note:' >&2 || true
[ -f "$oracle/LevelGenOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}

main=LevelGenOracle
for a in "$@"; do
  [ "$a" = "--rooms" ] && main=LevelGenRooms
done
exec "$java" --add-opens java.base/java.util=ALL-UNNAMED -Dlevelgen.source="$(win "$source")" \
  -cp "$(join "$oracle" "$original" "$assets" "${cp[@]}")" "$main" "$@"
