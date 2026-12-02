#!/usr/bin/env bash
# Compiles BundleOracle against the original's Bundle.java and org.json 20170516 and runs it, from
# the repository root (it reads the port's files in tests/fixtures):
#   lune run tools/oracle/bundle_port
#   tools/oracle/run-bundle.sh > tests/fixtures/bundle.txt
# Original classes are taken from ../spd-reference as they are; tools/oracle/stubs-bundle supplies
# noosa's Game; libGDX and org.json come from Maven Central into tools/oracle/lib.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
ref="$here/../../../spd-reference"
out="${TEMP:-/tmp}/rd-oracle-bundle"
gdx="${ORACLE_LIB:-$here/lib}/gdx-1.14.2.jar"
json="${ORACLE_LIB:-$here/lib}/json-20170516.jar"
[ -f "$gdx" ] || curl -sSfL --create-dirs -o "$gdx" \
  https://repo1.maven.org/maven2/com/badlogicgames/gdx/gdx/1.14.2/gdx-1.14.2.jar
[ -f "$json" ] || curl -sSfL --create-dirs -o "$json" \
  https://repo1.maven.org/maven2/org/json/json/20170516/json-20170516.jar
rm -rf "$out"
mkdir -p "$out"
# java on Windows (Git Bash) takes Windows paths joined with ';'
sep=":"
if command -v cygpath >/dev/null; then
  sep=";"
  out="$(cygpath -w "$out")"
  gdx="$(cygpath -w "$gdx")"
  json="$(cygpath -w "$json")"
  here="$(cygpath -w "$here")"
  ref="$(cygpath -w "$ref")"
fi
# the filter never fails, so with pipefail the pipeline fails exactly when javac does
javac -nowarn -encoding UTF-8 -d "$out" -cp "$gdx$sep$json" \
  -sourcepath "$here/stubs-bundle$sep$ref/SPD-classes/src/main/java" \
  "$here/BundleOracle.java" 2>&1 | { grep -v "^Note:" || true; } >&2
java -Dfile.encoding=UTF-8 -Dstdout.encoding=UTF-8 -cp "$out$sep$gdx$sep$json" BundleOracle
