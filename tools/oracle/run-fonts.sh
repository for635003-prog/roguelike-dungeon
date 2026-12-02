#!/usr/bin/env bash
# The fonts oracle needs libGDX's FreeType and its desktop natives besides gdx, and the font tools'
# headless platform (tools/fonts/BakePlatform.java), so it runs through tools/fonts/run.sh:
#   bash tools/oracle/run-fonts.sh > tests/fixtures/fonts.txt
set -euo pipefail
exec bash "$(dirname "$0")/../fonts/run.sh" "${1:-FontsOracle}" "${@:2}"
