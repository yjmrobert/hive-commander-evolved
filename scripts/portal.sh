#!/bin/bash
# Usage: portal.sh check | portal.sh upload <zip> | portal.sh describe <markdown file>
# check only asks the mod portal whether the key works. upload publishes a new version.
# describe replaces the long description on the mod's portal page with the file's text.
# Needs FACTORIO_API_KEY from https://factorio.com/profile with the "ModPortal: Upload Mods" usage,
# and for describe also the "ModPortal: Edit Mods" usage.
set -euo pipefail
MOD=hive-commander-evolved; P=https://mods.factorio.com/api
fail() { echo "::error::$*"; exit 1; }
[ -n "${FACTORIO_API_KEY:-}" ] || fail "The FACTORIO_API_KEY secret is not set in the repository settings."
if [ "$1" = describe ]; then
  [ -s "$2" ] || fail "$2 is missing or empty"
  R=$(curl -sS -H @- --form-string "mod=$MOD" --form-string "description=$(cat "$2")" "$P/v2/mods/edit_details" <<< "Authorization: Bearer $FACTORIO_API_KEY")
  [ "$(jq -r '.success // empty' <<< "$R" 2>/dev/null)" = true ] || fail "The mod portal did not take the description: $(jq -r '"\(.error): \(.message)"' <<< "$R" 2>/dev/null || echo "$R" | head -c 300). The key needs the \"ModPortal: Edit Mods\" usage."
  echo "Updated the portal page of $MOD from $2"; exit 0
fi
if [ "$1" = upload ]; then
  ZIP=$2; V=$(basename "$ZIP" .zip); V=${V##*_}; SHA=$(sha1sum "$ZIP" | cut -d' ' -f1)
  # The portal never replaces a version, so a rerun skips one that is already there.
  if curl -fsS --retry 3 "$P/mods/$MOD" | jq -e --arg v "$V" 'any(.releases[]; .version == $v)' > /dev/null; then
    echo "$V is already on the mod portal, nothing to upload"; exit 0
  fi
fi
# The header goes through stdin so the key never shows up in a process list.
R=$(curl -sS -H @- --form-string "mod=$MOD" "$P/v2/mods/releases/init_upload" <<< "Authorization: Bearer $FACTORIO_API_KEY")
URL=$(jq -r '.upload_url // empty' <<< "$R") || fail "Unexpected answer from the mod portal"
[ -n "$URL" ] || fail "The mod portal refused: $(jq -r '"\(.error): \(.message)"' <<< "$R")"
[ "$1" = check ] && { echo "The mod portal accepts the key for $MOD"; exit 0; }
R=$(curl -sS -F "file=@$ZIP;type=application/zip" "$URL")
[ "$(jq -r '.success // empty' <<< "$R")" = true ] || fail "Upload failed: $(jq -r '"\(.error): \(.message)"' <<< "$R")"
echo "Uploaded $MOD $V (sha1 $SHA)"
