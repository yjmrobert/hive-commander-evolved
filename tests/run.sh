#!/bin/bash
# Usage: run.sh <factorio dir> <mod dir or zip> <role> [scenario]
# Runs one scenario headless with its own write folder; never touches a live server.
set -eu
F=$1; MOD=$2; ROLE=$3; SC=${4:-placement}
W=$(mktemp -d "${TMPDIR:-/tmp}/hmtest.XXXX"); [ -n "${KEEP:-}" ] && echo "work folder $W" || trap 'rm -rf "$W"' EXIT
mkdir "$W/mods"
if [ -d "$MOD" ]; then cp -r "$MOD" "$W/mods/hive-commander-evolved"; else unzip -q "$MOD" -d "$W/mods"; fi
# Test-only hook so a scenario can reach what a player does through buttons.
C=$(echo "$W"/mods/hive-commander-evolved*/control.lua); T=$(dirname "$0")
cat "$T/pcall.lua" "$C" "$T/hook.lua" > "$W/control.lua"; mv "$W/control.lua" "$C"
ln -s "$(realpath "$(dirname "$0")")/hm-tests" "$W/mods/hm-tests"
printf '[path]\nread-data=%s/data\nwrite-data=%s\n' "$(realpath "$F")" "$W" > "$W/config.ini"
set +e
nice "$F/bin/x64/factorio" -c "$W/config.ini" --mod-directory "$W/mods" --test-scenario "hm-tests/$SC" --test-arg "$ROLE" --test-ticks "${TICKS:-6000}" > "$W/out" 2>&1
rc=$?
grep -E 'hm-test|Error|error|rror while|hive-commander-evolved.*lua|^\s+__|stack traceback' "$W/out" | cut -c1-400 | head -${LINES_MAX:-300}
echo "exit=$rc"; exit $rc
