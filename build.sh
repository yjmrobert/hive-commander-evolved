#!/bin/bash
# Packs the mod into dist/hive-commander-evolved_<version>.zip
set -eu
cd "$(dirname "$0")"
V=$(python3 -c 'import json;print(json.load(open("hive-commander-evolved/info.json"))["version"])')
N=hive-commander-evolved_$V; T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p dist; cp -r hive-commander-evolved "$T/$N"; rm -f "dist/$N.zip"
(cd "$T" && python3 -m zipfile -c "$N.zip" "$N"); mv "$T/$N.zip" dist/; ls -l "dist/$N.zip"
