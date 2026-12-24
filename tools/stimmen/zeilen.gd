extends SceneTree

## Schreibt alle gesprochenen Zeilen der Missionen als JSON für stimmen_erzeugen.ps1
## (LIESMICH.md). Aufruf: godot --headless --path . -s res://tools/stimmen/zeilen.gd -- <datei>

## Which Windows voice a speaker gets (part of its name) and at what pitch; everybody else
## speaks with DEFAULT_VOICE at pitch 1.
const DEFAULT_VOICE: String = "Stefan"
const SPEAKER_VOICE: Dictionary = {"Wölfin": "Katja", "Erzählerin": "Hedda"}
const SPEAKER_PITCH: Dictionary = {
	"Wölfin": 0.85,
	"Jäger": 1.15,
	"Jagdmeister": 0.75,
	"Dorfbewohner": 1.35,
	"Sammler": 1.35,
	"Holzfäller": 1.2,
}


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Zieldatei fehlt")
		quit(1)
		return
	var out: Array[Dictionary] = []
	for id: StringName in MissionCatalog.MISSIONS:
		var lines: Dictionary = MissionCatalog.create(id).lines()
		for line_id: StringName in lines:
			var speaker: String = String(lines[line_id].get("speaker", ""))
			out.append({"mission": String(id), "line": String(line_id),
				"text": String(lines[line_id].get("text", "")),
				"voice": SPEAKER_VOICE.get(speaker, DEFAULT_VOICE),
				"pitch": SPEAKER_PITCH.get(speaker, 1.0)})
	var file: FileAccess = FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(out, "  "))
	file.close()
	print("%d Zeilen" % out.size())
	quit()
