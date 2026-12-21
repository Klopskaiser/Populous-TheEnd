#!/usr/bin/env bash
# Baut die Dampfpanzer (dampfpanzer_bauen.py), importiert sie und schreibt die Pruefbilder aus
# Blender und dem Spiel-Renderer nach bilder_dampfpanzer/.
#   bash tools/fahrzeuge/dampfpanzer_bauen.sh [bolzen|kanone|alle] [nur-bauen]
# Mit Bash-Timeout von mindestens 500000 ms aufrufen.
set -u
HIER="$(cd "$(dirname "$0")" && pwd -W)"
PROJEKT="$(cd "$HIER/../.." && pwd -W)"
BLENDER="$(cygpath -u "$LOCALAPPDATA")/Microsoft/WindowsApps/BlenderFoundation.Blender_ppwjx1n5r4v9t/blender-launcher.exe"
GODOT="${GODOT:-/c/Users/johannes.wutzke/Downloads/Godot_v4.7-stable_win64.exe/Godot_v4.7-stable_win64_console.exe}"
LOG="$HIER/bau_protokoll_dampfpanzer.txt"
WAHL="${1:-alle}"
rm -f "$LOG"
"$BLENDER" --background --factory-startup --python "$HIER/dampfpanzer_bauen.py" -- "$WAHL"
for sek in $(seq 1 240); do
  if [ -f "$LOG" ] && grep -q -e "^fertig" -e "Traceback" "$LOG"; then break; fi
  sleep 2
done
if [ ! -f "$LOG" ]; then echo "BLENDER STARTET NICHT: kein Protokoll. Nicht erneut starten, melden."; exit 2; fi
grep -e "^bolzen" -e "^kanone" -e "gesamt" -e "Rad " -e "Riemen" -e "Freigang" -e "Ruecklauf" -e "Kugelmagazin" -e "Abstand" -e "Hoehenrichtung" -e "Vertrag" -e "geschrieben" -e "^fertig" "$LOG"
if grep -q "Traceback" "$LOG"; then cat "$LOG"; exit 1; fi
if ! grep -q "^fertig" "$LOG"; then echo "BLENDER HAENGT: kein 'fertig'. Nicht erneut starten, melden."; exit 2; fi
[ "${2:-}" = "nur-bauen" ] && exit 0
"$GODOT" --path "$PROJEKT" --headless --import 2>&1 | grep -i -e "error" -e "steam_tank" | head -20
"$GODOT" --path "$PROJEKT" -s res://tests/diag_steam_tank_models.gd -- "$HIER/bilder_dampfpanzer" 2>&1 | grep -v -e "^$" -e "^Godot Engine" -e "^Vulkan"
