#!/bin/bash
# Rohbilder (einstellung_*.gd) -> fertiger Clip im Look des alten Intros.
#   look_bauen.sh <ordner mit roh_*.png und lage.json> <ziel.mp4> [kbit] [ton.wav]
O="$1"; ZIEL="$2"; KBIT="${3:-3100}"; TON="$4"; FPS=24
T="$(cd "$(dirname "$0")" && pwd -W)"
B="$LOCALAPPDATA/Microsoft/WindowsApps/blender-launcher.exe"
blender() {   # der Starter kehrt sofort zurueck: auf die Zeile im Protokoll warten
	local log="$1"; shift
	rm -f "$log"
	"$B" --background --factory-startup --python "$T/video.py" -- "$@" > /dev/null 2>&1
	for i in $(seq 1800); do grep -q "^fertig\|^ABBRUCH" "$log" 2>/dev/null && break; sleep 1; done
	cat "$log"; grep -q "^fertig" "$log"
}
rm -f "$O"/klein_*.png "$O"/alt_*.png "$O"/fertig_*.png "$O/alt.mpg"
python "$T/look.py" klein "$O" || exit 1
N=$(ls "$O"/klein_*.png | wc -l)
blender "$O/video_packen.txt" packen "$O" "klein_*.png" "$O/alt.mpg" $FPS alt "$KBIT" || exit 1
blender "$O/video_lesen.txt" lesen "$O/alt.mpg" "$O/alt_" $FPS "$N" || exit 1
python "$T/look.py" gross "$O" || exit 1
blender "$O/video_packen.txt" packen "$O" "fertig_*.png" "$ZIEL" $FPS gut $TON || exit 1
ls -la "$ZIEL" "$O/alt.mpg"
