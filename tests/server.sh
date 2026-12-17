#!/bin/bash
# Usage: server.sh <factorio dir> <mod dir> [folder with more mods]
# Starts a private headless server on localhost, saves with a live hive, restarts from the save.
set -eu
F=$(realpath "$1"); MOD=$2; EXTRA=${3:-}
W=$(mktemp -d "${TMPDIR:-/tmp}/hmsrv.XXXX"); trap 'rm -rf "$W"' EXIT
mkdir "$W/mods"; cp -r "$MOD" "$W/mods/hive-commander-evolved"
[ -n "$EXTRA" ] && for z in "$EXTRA"/*.zip; do ln -s "$(realpath "$z")" "$W/mods/"; done && cp "$EXTRA/mod-settings.dat" "$W/mods/" || true
T=$(realpath "$(dirname "$0")")
cat "$T/pcall.lua" "$MOD/control.lua" "$T/server_hook.lua" > "$W/mods/hive-commander-evolved/control.lua"
printf '[path]\nread-data=%s/data\nwrite-data=%s\n' "$F" "$W" > "$W/config.ini"
echo '{"name":"hmtest","description":"local test","visibility":{"public":false,"lan":false},"require_user_verification":false,"auto_pause":false,"autosave_interval":0}' > "$W/s.json"
B=(nice "$F/bin/x64/factorio" -c "$W/config.ini" --mod-directory "$W/mods")
"${B[@]}" --create "$W/a.zip" > "$W/create.log" 2>&1 || { grep -A12 rror "$W/create.log" | cut -c1-300; exit 1; }
echo "mods loaded: $(grep -c "Loading mod .*(data.lua)" "$W/create.log")"
for n in 1 2; do
  timeout 60 "${B[@]}" --start-server "$W/a.zip" --bind 127.0.0.1 --port 34999 --server-settings "$W/s.json" > "$W/$n.log" 2>&1 < <(sleep 55) &
  P=$!; for i in $(seq 50); do sleep 1; grep -q 'hm-srv. done' "$W/$n.log" && break; grep -q 'non-recoverable' "$W/$n.log" && break; done
  pkill -INT -P $P 2>/dev/null || true; wait $P || true
  echo "-- run $n"; grep -E 'hm-srv|rror|SWALLOWED|non-recover|^\s+__' "$W/$n.log" | cut -c1-260 | sort | uniq -c | head -20
done
