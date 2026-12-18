#!/bin/bash
# Usage: ci.sh <factorio dir> <mod zip>
# Checks every image and sound, then runs every role. Fails on a failed check, a Lua error the mod hid, or a crash.
set -u
F=$1; Z=$2; T=$(dirname "$0"); bad=0; O=$(mktemp); trap 'rm -f "$O"' EXIT
export TICKS=${TICKS:-20000} LINES_MAX=100000
python3 "$T/assets.py" "$F" "$Z" || bad=1
for r in ignored rejected mined hive; do
  "$T/run.sh" "$F" "$Z" "$r" > "$O"; rc=$?
  p=$(grep -c PASS "$O"); f=$(grep -c FAIL "$O"); h=$(grep -c SWALLOWED "$O")
  echo "$r: exit $rc, $p passed, $f failed, $h hidden errors"
  if [ $rc -ne 0 ] || [ "$p" -eq 0 ] || [ "$f" -ne 0 ] || [ "$h" -ne 0 ]; then bad=1; echo "::error::$r checks failed"; grep -E 'FAIL|SWALLOWED|rror|traceback|^\s+__' "$O" | head -40; grep -E 'DEBUG|before mining|mine_entity|hm-build|hm-anchor' "$O" | head -60; fi
done
exit $bad
