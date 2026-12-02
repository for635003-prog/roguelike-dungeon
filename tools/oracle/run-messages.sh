#!/usr/bin/env bash
# Compiles tools/oracle/MessagesOracle.java against the original's Messages, Languages and Assets
# (taken from ../spd-reference as they are) and runs it on the original's own text bundles:
#   tools/oracle/run-messages.sh text > tests/fixtures/messages_text.txt
# Modes: text, get, format, case, decimal, assets, languages (one fixture each, named
# messages_<mode>.txt), and props <file>, which prints a .properties file as libGDX reads it:
#   tools/oracle/run-messages.sh props tests/fixtures/messages_edge.properties > tests/fixtures/messages_edge.txt
# tools/oracle/stubs-messages supplies SPDSettings, ShatteredPixelDungeon and empty shells of the
# classes the get mode looks text up through; libGDX comes from Maven Central into
# tools/oracle/lib, as run.sh does it.
set -euo pipefail
mode="${1:?usage: run-messages.sh <text|get|format|case|decimal|assets|languages|props FILE>}"
file="${2:-}"
here="$(cd "$(dirname "$0")" && pwd)"
ref="$here/../../../spd-reference"
out="${TEMP:-/tmp}/rd-oracle-messages"
gdx="${ORACLE_LIB:-$here/lib}/gdx-1.14.2.jar"
[ -f "$gdx" ] || curl -sSfL --create-dirs -o "$gdx" \
  https://repo1.maven.org/maven2/com/badlogicgames/gdx/gdx/1.14.2/gdx-1.14.2.jar
mkdir -p "$out"
assets="$ref/core/src/main/assets"
core="$ref/core/src/main/java"
stubs="$here/stubs-messages"
# java on Windows (Git Bash) takes Windows paths joined with ';'
sep=":"
if command -v cygpath >/dev/null; then
  sep=";"
  out="$(cygpath -w "$out")"
  gdx="$(cygpath -w "$gdx")"
  here="$(cygpath -w "$here")"
  assets="$(cygpath -w "$assets")"
  core="$(cygpath -w "$core")"
  stubs="$(cygpath -w "$stubs")"
  [ -z "$file" ] || file="$(cygpath -w "$file")"
fi
# the stubs come first on the source path, so their shells stand in for the real classes; a
# failed compile stops here rather than running an older build
javac -nowarn -encoding UTF-8 -d "$out" -cp "$gdx" \
  -sourcepath "$stubs$sep$core" \
  "$here/MessagesOracle.java" 2>&1 | { grep -v "^Note:" >&2 || true; }
java -cp "$out$sep$gdx" MessagesOracle "$mode" "$assets" ${file:+"$file"}
