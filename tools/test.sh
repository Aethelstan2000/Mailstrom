#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
LUA=${LUA:-lua5.1}
LUAC=${LUAC:-luac5.1}
"$LUAC" -p Mailstrom.lua src/*.lua tests/*.lua
python3 tools/materials.py --check
"$LUA" tests/run.lua
"$LUA" tests/client.lua
