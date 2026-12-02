#!/usr/bin/env bash
# Runs the same checks as CI, from the repository root: scripts/check.sh
set -euo pipefail
export PATH="$HOME/.rokit/bin:$PATH"
stylua --check src tests
selene src tests
lune run tests/run
mkdir -p types
# Pinned to the luau-lsp release in rokit.toml; delete the cached file when that pin moves.
[ -f types/globalTypes.d.luau ] || curl -sSfL -o types/globalTypes.d.luau https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.70.1/scripts/globalTypes.d.luau
rojo sourcemap default.project.json -o sourcemap.json >/dev/null
luau-lsp analyze --definitions=types/globalTypes.d.luau --sourcemap=sourcemap.json --platform=roblox src
rojo build -o "${TEMP:-/tmp}/roguelike-dungeon.rbxl" >/dev/null
echo "all checks passed"
