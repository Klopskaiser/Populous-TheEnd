#!/usr/bin/env bash
# Baut den Bolzenwerfer mit Drehturm NUR in Blender (Spielmodell + Blender-Pruefbilder in
# bilder_bolzenwerfer_turm/), ohne Import und Spiel-Renderer; vollstaendig: bauen_und_zeigen.sh.
#   bash tools/fahrzeuge/turm_bauen.sh
# Mit Bash-Timeout von mindestens 400000 ms aufrufen.
set -u
HIER="$(cd "$(dirname "$0")" && pwd -W)"
BLENDER="$(cygpath -u "$LOCALAPPDATA")/Microsoft/WindowsApps/BlenderFoundation.Blender_ppwjx1n5r4v9t/blender-launcher.exe"
LOG="$HIER/bau_protokoll_bolzenwerfer_turm.txt"
rm -f "$LOG"
"$BLENDER" --background --factory-startup --python "$HIER/bolzenwerfer_turm_bauen.py" -- "$HIER/bilder_bolzenwerfer_turm"
for sek in $(seq 1 180); do
  if [ -f "$LOG" ] && grep -q -e "^fertig" -e "Traceback" "$LOG"; then break; fi
  sleep 2
done
if [ ! -f "$LOG" ]; then echo "BLENDER STARTET NICHT: kein Protokoll. Nicht erneut starten, melden."; exit 2; fi
grep -e "gesamt" -e "Riemen:" -e "Kurbeltrieb" -e "Wurfarme" -e "Turm:" -e "Vertrag" -e "Freigang" -e "Abstand" -e "Pleuelauge" -e "geschrieben" -e "^fertig" "$LOG"
if grep -q "Traceback" "$LOG"; then cat "$LOG"; exit 1; fi
if ! grep -q "^fertig" "$LOG"; then echo "BLENDER HAENGT: kein 'fertig'. Nicht erneut starten, melden."; exit 2; fi
