class_name MissionVoice extends Node

## Voice output of the campaign missions (user spec 2026-12-20: "Sprachausgabe, erstmal
## Platzhalter ok"). A line is spoken from its recording when there is one:
##
##   assets/audio/voice/<mission id>/<line id>.ogg   (or .wav / .mp3)
##
## Without a recording the system's speech synthesis reads the text as a placeholder
## (a German voice if the system has one, otherwise nothing is spoken and the text
## alone stands). Recordings therefore replace the placeholder file by file.
## speak() returns how long the line takes, so the caller can time the text box.

const VOICE_DIR: String = "audio/voice/"
const EXTENSIONS: Array[String] = [".ogg", ".wav", ".mp3"]
## Reading time of a line without a recording: a base plus a share per character.
const TEXT_BASE_SECONDS: float = 1.4
const TEXT_SECONDS_PER_CHAR: float = 0.062
const TEXT_MIN_SECONDS: float = 2.4
## Pitch per speaker for the placeholder voice, so two speakers can be told apart.
const DEFAULT_PITCH: float = 1.0
const SPEAKER_PITCH: Dictionary = {
	"Wölfin": 0.85,
	"Erzählerin": 1.0,
	"Jäger": 1.15,
	"Jagdmeister": 0.75,
	"Dorfbewohner": 1.35,
}

## Which system voice a speaker gets, by a part of the voice's id (the German voices of
## Windows are Katja and Hedda, female, and Stefan, male); without a match the first one.
const SPEAKER_VOICE_HINT: Dictionary = {
	"Wölfin": "Katja",
	"Erzählerin": "Hedda",
	"Jäger": "Stefan",
	"Jagdmeister": "Stefan",
	"Dorfbewohner": "Stefan",
}

## The placeholder voice can be switched off (tests, a later options entry).
static var placeholder_enabled: bool = true

var _player: AudioStreamPlayer = null
var _tts_voices: PackedStringArray = PackedStringArray()
var _tts_checked: bool = false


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
func speak(mission_id: StringName, line_id: StringName, speaker: String, text: String) -> float:
	stop()
	var rel: String = recording_path(mission_id, line_id)
	if rel != "":
		var stream: AudioStream = AssetLibrary.stream(rel)
		if stream != null and _player != null:
			_player.stream = stream
			_player.play()
			var length: float = stream.get_length()
			return length + 0.3 if length > 0.0 else reading_time(text)
	_speak_placeholder(speaker, text)
	return reading_time(text)


func stop() -> void:
	if _player != null and _player.playing:
		_player.stop()
	if not _tts_voices.is_empty():
		DisplayServer.tts_stop()


## The system voice as a stand-in. Silent in headless runs, without the project
## setting audio/general/text_to_speech, or when the system has no German voice.
func _speak_placeholder(speaker: String, text: String) -> void:
	if not placeholder_enabled or DisplayServer.get_name() == "headless":
		return
	if not _tts_checked:
		_tts_checked = true
		if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
			_tts_voices = DisplayServer.tts_get_voices_for_language("de")
	if _tts_voices.is_empty():
		return
	var voice_id: String = _tts_voices[0]
	var hint: String = String(SPEAKER_VOICE_HINT.get(speaker, ""))
	if hint != "":
		for id in _tts_voices:
			if id.contains(hint):
				voice_id = id
				break
	var master: float = db_to_linear(AudioServer.get_bus_volume_db(0))
	DisplayServer.tts_speak(text, voice_id, clampi(int(round(master * 80.0)), 0, 100),
		float(SPEAKER_PITCH.get(speaker, DEFAULT_PITCH)), 1.05)
