#!/usr/bin/env bash
# Runs tools/oracle/FloatStringOracle.java (Float.toString and Double.toString, issue #74's package)
# on the JDK 17 that run-levelgen.sh downloads into tools/oracle/levelgen/.cache (or $ORACLE_CACHE),
# from the repository root:
#   bash tools/oracle/run-float-string.sh > tests/fixtures/float_string.txt
# It needs nothing of the original: only that JDK, which every other oracle runs on.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
cache="${ORACLE_CACHE:-$here/levelgen/.cache}"
jdk="$cache/jdk-17.0.20.1+1"

if [ ! -x "$jdk/bin/javac" ] && [ ! -x "$jdk/bin/javac.exe" ]; then
  bash "$here/run-levelgen.sh" --seed 1 --floors 1 >/dev/null
fi

win() { printf '%s' "$1"; }
if command -v cygpath >/dev/null; then
  win() { cygpath -m "$1"; }
fi

# each oracle compiles into its own folder: agents run oracles side by side
out="${TEMP:-/tmp}/rd-oracle-float-string"
rm -rf "$out"
mkdir -p "$out"
"$jdk/bin/javac" -nowarn -encoding UTF-8 -d "$(win "$out")" "$(win "$here/FloatStringOracle.java")" \
  2>&1 | { grep -v '^Note:' || true; } >&2
[ -f "$out/FloatStringOracle.class" ] || {
  echo "compiling the oracle failed" >&2
  exit 1
}
exec "$jdk/bin/java" -Xmx128m -cp "$(win "$out")" FloatStringOracle
