#!/usr/bin/env bash
# Baut ein Modul aus modelle/ auf einer eigenen Werkbank (nichts im Projekt wird angefasst)
# und wartet, bis Blender fertig ist. Mehrere Aufrufe duerfen nebeneinander laufen:
# hoechstens drei Blender gleichzeitig, der Rest wartet.
#
#   bash tools/gebaeude/werkbank_bauen.sh <modul> [<was>]
#
#   <modul>  Datei modelle/<modul>.py; mit "kern" laeuft nur der Kern ohne Module
#   <was>    ein Auftrag des Moduls; ohne Angabe alle Auftraege des Moduls
#
# Ausgang: werkbank/<modul>/bau_protokoll.txt, texturen/, modelle/buildings/*.glb,
#          bilder/<auftrag>_{vorn,hinten,spiel,seite_rot,zoom_sued,zoom_nord}.png
# Das Protokoll wird am Ende ausgegeben. Rueckgabe 0 = "fertig" steht im Protokoll.
# Mit Bash-Timeout von mindestens 300000 ms aufrufen.
set -u
HIER="$(cd "$(dirname "$0")" && pwd -W)"
MODUL="${1:?Modulname fehlt}"
WAS="${2:-$MODUL}"
BANK="$HIER/werkbank/$MODUL"
SPERRE="$HIER/werkbank/.sperre"
BLENDER="$(cygpath -u "$LOCALAPPDATA")/Microsoft/WindowsApps/BlenderFoundation.Blender_ppwjx1n5r4v9t/blender-launcher.exe"
PLAETZE=3
mkdir -p "$BANK/bilder" "$SPERRE"

# Platz holen (mkdir ist atomar); Plaetze, die aelter als 6 Minuten sind, gelten als verwaist
platz=""
for versuch in $(seq 1 240); do
  for i in $(seq 1 $PLAETZE); do
    p="$SPERRE/platz_$i"
    if [ -d "$p" ] && [ -n "$(find "$p" -maxdepth 0 -mmin +6 2>/dev/null)" ]; then rmdir "$p" 2>/dev/null; fi
    if mkdir "$p" 2>/dev/null; then platz="$p"; break 2; fi
  done
  sleep 2
done
if [ -z "$platz" ]; then echo "KEIN PLATZ: seit 8 Minuten sind alle Blender-Plaetze belegt. Nicht erneut starten, melden."; exit 3; fi
trap 'rmdir "$platz" 2>/dev/null' EXIT

LOG="$BANK/bau_protokoll.txt"
rm -f "$LOG"
if [ "$MODUL" = "kern" ]; then
  [ "$WAS" = "kern" ] && WAS="alle"
  "$BLENDER" --background --factory-startup --python "$HIER/gebaeude_bauen.py" -- "$WAS" "$BANK/bilder" "$BANK" "-"
else
  "$BLENDER" --background --factory-startup --python "$HIER/gebaeude_bauen.py" -- "$WAS" "$BANK/bilder" "$BANK" "$MODUL"
fi

# Der Store-Starter kehrt sofort zurueck: auf das Protokoll warten
for sek in $(seq 1 120); do
  if [ -f "$LOG" ] && grep -q -e "^fertig" -e "Traceback" "$LOG"; then break; fi
  sleep 2
done
if [ ! -f "$LOG" ]; then
  echo "BLENDER HAENGT ODER STARTET NICHT: nach 4 Minuten gibt es kein Protokoll. Nicht erneut starten, melden."
  exit 2
fi
cat "$LOG"
if grep -q "^fertig" "$LOG"; then exit 0; fi
if grep -q "Traceback" "$LOG"; then echo "FEHLER: siehe Traceback oben."; exit 1; fi
echo "BLENDER HAENGT: nach 4 Minuten kein 'fertig'. Nicht erneut starten, melden."
exit 2
