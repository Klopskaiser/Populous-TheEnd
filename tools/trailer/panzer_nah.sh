#!/usr/bin/env bash
# Nahfassungen der Dampfpanzer und des Bolzenwerfers bauen (panzer_nah.py), rund 1 min je Lauf.
#   bash tools/trailer/panzer_nah.sh <arbeitsordner, Laufwerkspfad> [bolzen|kanone|turm|alle]      alle = beide Panzer
set -u
HIER="$(cd "$(dirname "$0")" && pwd -W)"
BLENDER="$(cygpath -u "$LOCALAPPDATA")/Microsoft/WindowsApps/BlenderFoundation.Blender_ppwjx1n5r4v9t/blender-launcher.exe"
A="${1:?}"; W="${2:-alle}"; mkdir -p "$A"; rm -f "$A"/bau_protokoll_*.txt
"$BLENDER" --background --factory-startup --python "$HIER/panzer_nah.py" -- "$A" "$W"
for sek in $(seq 1 200); do
  cat "$A"/bau_protokoll_*.txt 2>/dev/null | grep -q -e "^fertig" -e Traceback && break
  sleep 2
done
cat "$A"/bau_protokoll_*.txt | grep -v Knoten
