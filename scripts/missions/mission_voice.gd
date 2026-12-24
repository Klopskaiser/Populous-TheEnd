class_name MissionVoice extends Node

## Voice output of the campaign missions (user spec 2026-12-20: "Sprachausgabe, erstmal
## Platzhalter ok"). A line is spoken from its recording when there is one:
##
##   assets/audio/voice/<mission id>/<line id>.ogg   (or .wav / .mp3, in this order)
##
## The placeholders are .mp3 files spoken by the Windows voices beforehand
## (tools/stimmen/LIESMICH.md); a real recording as .ogg or .wav next to one replaces it.
## A line without any file is not spoken, its text alone stands.
##
## Never the system's speech synthesis while the game runs (bug report 2026-12-23):
## Godot 4.7's Windows driver can block the main thread for good in tts_stop(), the game
## froze in the patrol's cutscene of mission I.3, and every line cost 0.2 s. The project
## setting audio/general/text_to_speech therefore stays off.
## speak() returns how long the line takes, so the caller can time the text box.

const VOICE_DIR: String = "audio/voice/"
const EXTENSIONS: Array[String] = [".ogg", ".wav", ".mp3"]
## Reading time of a line without a recording: a base plus a share per character.
const TEXT_BASE_SECONDS: float = 1.4
const TEXT_SECONDS_PER_CHAR: float = 0.062
const TEXT_MIN_SECONDS: float = 2.4

var _player: AudioStreamPlayer = null


func _ready() -> void:
	# Frozen cutscenes pause the tree; the voice goes on.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.name = "VoicePlayer"
	_player.bus = "SFX"
	add_child(_player)


## How long the text box of a line without a recording stays.
static func reading_time(text: String) -> float:
	return maxf(TEXT_MIN_SECONDS, TEXT_BASE_SECONDS + float(text.length()) * TEXT_SECONDS_PER_CHAR)


## asset path (relative to assets/) of the recording of a line, "" if there is none.
static func recording_path(mission_id: StringName, line_id: StringName) -> String:
	for ext in EXTENSIONS:
		var rel: String = "%s%s/%s%s" % [VOICE_DIR, mission_id, line_id, ext]
		if AssetLibrary.has_stream(rel):
			return rel
	return ""


## Speaks a line and returns its length in seconds (recording length, else the
## reading time of the text). A line still running is cut off.
func speak(mission_id: StringName, line_id: StringName, text: String) -> float:
	stop()
	var rel: String = recording_path(mission_id, line_id)
	if rel != "":
		var stream: AudioStream = AssetLibrary.stream(rel)
		if stream != null and _player != null:
			_player.stream = stream
			_player.play()
			var length: float = stream.get_length()
			return length + 0.3 if length > 0.0 else reading_time(text)
	return reading_time(text)


func stop() -> void:
	if _player != null and _player.playing:
		_player.stop()
