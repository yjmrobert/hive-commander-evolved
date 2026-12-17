#!/bin/bash
# Usage: profile.sh <factorio dir> <mod dir> <save.zip> [ticks]
# Runs a save without graphics and prints where the mod's script time goes.
set -eu
F=$(realpath "$1"); MOD=$2; SAVE=$(realpath "$3"); N=${4:-600}; T=$(realpath "$(dirname "$0")")
W=$(mktemp -d "${TMPDIR:-/tmp}/hmprof.XXXX"); [ -n "${KEEP:-}" ] && echo "$W" || trap 'rm -rf "$W"' EXIT
mkdir "$W/mods"; cp -r "$MOD" "$W/mods/hive-commander-evolved"
{ echo "PROFILE_TICKS=$N"; cat "$T/profile.lua" "$MOD/control.lua"; } > "$W/mods/hive-commander-evolved/control.lua"
printf '[path]\nread-data=%s/data\nwrite-data=%s\n' "$F" "$W" > "$W/config.ini"
"$F/bin/x64/factorio" -c "$W/config.ini" --mod-directory "$W/mods" --benchmark "$SAVE" --benchmark-ticks "$N" --benchmark-runs 1 > "$W/out" 2>&1 || true
grep -E 'avg:|rror' "$W/out" | cut -c1-200
grep -o '\[hm-prof\].*' "$W/out" | sed -E 's/\[hm-prof\] //; s/Duration: //; s/ms$//' | awk '{print $3, $2, $1}' | sort -rn | head -${TOP:-25} | awk -v n="$N" '{printf "%9.3f ms/tick %10.1f ms total  %-9s %s\n", $1/n, $1, $2, $3}'
