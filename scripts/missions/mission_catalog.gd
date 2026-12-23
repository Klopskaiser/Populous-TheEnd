class_name MissionCatalog extends RefCounted

## The campaign missions (user spec 2026-12-20, docs/kampagne): one entry per mission —
## which world it plays on, how many tribes it needs, who of them has a shaman, and the
## script that drives it (MissionScript). MatchConfig.mission() and Main read it; the
## main menu lists it.
##
## A mission world is its own map (MapGenerator.mission_map_ids()), not a skirmish map.

const WOLF_1: StringName = &"wolf_1"
const WOLF_2: StringName = &"wolf_2"

## `shamans`: index = tribe id, an empty name = that tribe has no shaman in the mission.
## `weather` (optional, 2026-12-23): the weather it starts in, one of Weather.IDS; without
## it the mission is sunny. The script changes it with MissionDirector.set_weather.
const MISSIONS: Dictionary = {
	WOLF_1: {
		"campaign": "Die Werwölfin",
		"number": 1,
		"title": "Gejagt",
		"world": "Dornwildnis",
		"map": WorldDornwildnis.MAP_ID,
		"tribes": 2,
		"shamans": [ShamanKind.WEREWOLF, &""],
		"brief": "Jäger der Harpie treiben die Wölfin aus ihrem Bau. Sie hat keine Zauber, "
			+ "keinen Stamm und weiß nicht, was sie ist.",
	},
	WOLF_2: {
		"campaign": "Die Werwölfin",
		"number": 2,
		"title": "Funkenflug",
		"world": "Spanwelt",
		"map": WorldSpanwelt.MAP_ID,
		"tribes": 2,
		"shamans": [ShamanKind.WEREWOLF, &""],
		"brief": "Der erste Sprung wirft die Wölfin mitten in ein Lager der Harpie. Sie soll über "
			+ "dem großen Feuer enden, doch die Flammen wecken etwas in ihr.",
	},
}


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in MISSIONS:
		out.append(id)
	return out


static func has(id: StringName) -> bool:
	return MISSIONS.has(id)


static func _entry(id: StringName) -> Dictionary:
	return MISSIONS.get(id, MISSIONS[WOLF_1])


static func title(id: StringName) -> String:
	return String(_entry(id)["title"])


## "Die Werwölfin · Mission 1"
static func heading(id: StringName) -> String:
	var e: Dictionary = _entry(id)
	return "%s · Mission %d" % [e["campaign"], int(e["number"])]


static func world_name(id: StringName) -> String:
	return String(_entry(id)["world"])


static func brief(id: StringName) -> String:
	return String(_entry(id)["brief"])


static func map_id(id: StringName) -> String:
	return String(_entry(id)["map"])


static func tribe_count(id: StringName) -> int:
	return int(_entry(id)["tribes"])


## The weather the mission starts in (Weather.OFF = sunny).
static func weather(id: StringName) -> StringName:
	return StringName(_entry(id).get("weather", Weather.OFF))


## Shaman choice per tribe for MatchConfig.shaman_choices (tribes without a shaman get
## ShamanKind.RANDOM there; has_shaman() keeps Main from ever resolving it).
static func shamans(id: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for kind in _entry(id)["shamans"]:
		out.append(kind if kind != &"" else ShamanKind.RANDOM)
	return out


static func has_shaman(id: StringName, tribe_id: int) -> bool:
	var list: Array = _entry(id)["shamans"]
	return tribe_id >= 0 and tribe_id < list.size() and list[tribe_id] != &""


## The shaman kind of `tribe_id` in the mission (&"" = none).
static func shaman_kind(id: StringName, tribe_id: int) -> StringName:
	var list: Array = _entry(id)["shamans"]
	if tribe_id >= 0 and tribe_id < list.size():
		return list[tribe_id]
	return &""


## The script that drives the mission.
static func create(id: StringName) -> MissionScript:
	match id:
		WOLF_1:
			return MissionWolf1.new()
		WOLF_2:
			return MissionWolf2.new()
	return MissionWolf1.new()
