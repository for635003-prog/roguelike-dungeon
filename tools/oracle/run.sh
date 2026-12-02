#!/usr/bin/env bash
# Compiles an oracle against the original's sources and runs it:
#   tools/oracle/run.sh RandomApiOracle > tests/fixtures/random_api.txt
# Original classes are taken from ../spd-reference as they are; tools/oracle/stubs supplies the
# few engine pieces they touch, and libGDX comes from Maven Central into tools/oracle/lib.
set -euo pipefail
name="${1:?usage: run.sh <OracleClass>}"
here="$(cd "$(dirname "$0")" && pwd)"
ref="$here/../../../spd-reference"
# each oracle compiles into its own folder: agents run oracles side by side
out="${TEMP:-/tmp}/rd-oracle-$name"
gdx="${ORACLE_LIB:-$here/lib}/gdx-1.14.2.jar"
[ -f "$gdx" ] || curl -sSfL --create-dirs -o "$gdx" \
  https://repo1.maven.org/maven2/com/badlogicgames/gdx/gdx/1.14.2/gdx-1.14.2.jar
mkdir -p "$out"
# java on Windows (Git Bash) takes Windows paths joined with ';'
sep=":"
if command -v cygpath >/dev/null; then
  sep=";"
  out="$(cygpath -w "$out")"
  gdx="$(cygpath -w "$gdx")"
  here="$(cygpath -w "$here")"
  ref="$(cygpath -w "$ref")"
fi
javac -nowarn -d "$out" -cp "$gdx" \
  -sourcepath "$here/stubs$sep$ref/SPD-classes/src/main/java" \
  "$here/$name.java" 2>&1 | grep -v "^Note:" >&2 || true
java -cp "$out$sep$gdx" "$name"
