#!/usr/bin/env bash
# Baut den Bolzenwerfer (mit Drehturm, bolzenwerfer_turm_bauen.py), importiert ihn und schreibt
# die Pruefbilder aus Blender (bilder_bolzenwerfer_turm/) und dem Spiel-Renderer (bilder_bolzenwerfer/).
#   bash tools/fahrzeuge/bauen_und_zeigen.sh [nur-bauen]
# Mit Bash-Timeout von mindestens 400000 ms aufrufen.
set -u
HIER="$(cd "$(dirname "$0")" && pwd -W)"
PROJEKT="$(cd "$HIER/../.." && pwd -W)"
BLENDER="$(cygpath -u "$LOCALAPPDATA")/Microsoft/WindowsApps/BlenderFoundation.Blender_ppwjx1n5r4v9t/blender-launcher.exe"
GODOT="${GODOT:-/c/Users/johannes.wutzke/Downloads/Godot_v4.7-stable_win64.exe/Godot_v4.7-stable_win64_console.exe}"
LOG="$HIER/bau_protokoll_bolzenwerfer_turm.txt"
rm -f "$LOG"
"$BLENDER" --background --factory-startup --python "$HIER/bolzenwerfer_turm_bauen.py" -- "$HIER/bilder_bolzenwerfer_turm"
for sek in $(seq 1 180); do
  if [ -f "$LOG" ] && grep -q -e "^fertig" -e "Traceback" "$LOG"; then break; fi
  sleep 2
done
if [ ! -f "$LOG" ]; then echo "BLENDER STARTET NICHT: kein Protokoll. Nicht erneut starten, melden."; exit 2; fi
grep -e "gesamt" -e "Riemen:" -e "Kurbeltrieb" -e "Vertrag" -e "Freigang" -e "Abstand" -e "geschrieben" -e "^fertig" "$LOG"
if grep -q "Traceback" "$LOG"; then cat "$LOG"; exit 1; fi
if ! grep -q "^fertig" "$LOG"; then echo "BLENDER HAENGT: kein 'fertig'. Nicht erneut starten, melden."; exit 2; fi
[ "${1:-}" = "nur-bauen" ] && exit 0
"$GODOT" --path "$PROJEKT" --headless --import 2>&1 | grep -i -e "error" -e "crossbow" | head -20
"$GODOT" --path "$PROJEKT" -s res://tests/diag_flak_model.gd -- "$HIER/bilder_bolzenwerfer" 2>&1 | grep -v -e "^$" -e "^Godot Engine" -e "^Vulkan"
