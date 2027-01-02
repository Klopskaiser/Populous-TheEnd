class_name MatchConfig extends RefCounted

## Configuration of the next match, built by the main menu and consumed by
## Main._ready(). Held in GameState.match_config; when absent (direct scene
## start, e.g. headless checks) Main falls back to the start mission.

## MENU_BATTLE (user spec 2026-12-12): the silent endless battle behind the main menu
## (MenuBattle); appended last so the saved mode numbers of the others stay.
## MISSION (user spec 2026-12-20): a campaign mission (MissionCatalog, MissionDirector);
## appended last for the same reason.
enum Mode { SKIRMISH, START_MISSION, DEBUG_BATTLE, STRESS_TEST, SURVIVAL, VEHICLE_BATTLE, MENU_BATTLE,
	MISSION }

## One setting for all skirmish opponents. Existing saves use the original pace.
enum Difficulty { EASY, MEDIUM, HARD }
const DIFFICULTY_LABELS: Array[String] = ["Leicht", "Mittel", "Schwer"]
var difficulty: Difficulty = Difficulty.HARD

const MIN_AI: int = 1
const MAX_AI: int = 3

var mode: Mode = Mode.SKIRMISH
## Number of AI opponents (SKIRMISH only; clamped to MIN_AI..MAX_AI).
var ai_count: int = 1
## SURVIVAL only: endless survival — the waves never stop and keep growing
## (user spec 2026-11-16); the match ends only with the player's defeat.
var endless: bool = false
## SURVIVAL only: the scenario (user spec 2026-11-19) — VARIANT_BASE (the base against the waves),
## VARIANT_LARGE (the same on the large island: twice the growth, twice the pause) or VARIANT_GOLEMS
## (two golems, nothing else, endless waves from every side).
const VARIANT_BASE: StringName = &"base"
const VARIANT_LARGE: StringName = &"large"
const VARIANT_GOLEMS: StringName = &"golems"
var variant: StringName = VARIANT_BASE
## Map selection (MapGenerator.map_ids()).
var map_id: String = MapGenerator.DEFAULT_MAP
## SKIRMISH only (2026-11-22): the personality per AI slot — an AIPersonality id
## (&"aggressive", &"economic", &"defensive") or PERSONALITY_RANDOM. Missing slots
## are random; Main resolves them (AIPersonality.resolve_ids).
const PERSONALITY_RANDOM: StringName = &"random"
var ai_personalities: Array[StringName] = []
## The shaman choice per TRIBE (phase 10n, 2026-12-11; index = tribe id, 0 = the
## player) — a ShamanKind id or ShamanKind.RANDOM. Only the skirmish menu fills it;
## missing entries are random, in every mode (user spec 2026-12-12). Main resolves them.
var shaman_choices: Array[StringName] = []
## VEHICLE_BATTLE only (user spec 2026-12-12): which vehicle the player's five
## technician-crewed vehicles are — one of VEHICLE_KINDS.
const VEHICLE_CATAPULT: StringName = &"catapult"
const VEHICLE_FIRE_RAM: StringName = &"fire_ram"
const VEHICLE_FLAK: StringName = &"flak"
const VEHICLE_KINDS: Array[StringName] = [VEHICLE_CATAPULT, VEHICLE_FIRE_RAM, VEHICLE_FLAK]
var vehicle_kind: StringName = VEHICLE_CATAPULT
## Fog of war (user spec 2026-12-20, FogOfWar): on in every skirmish (no menu switch) and
## meant for the campaign; off in survival, the start mission and the sandboxes.
var fog_of_war: bool = false
## MISSION only (user spec 2026-12-20): the mission to play, a MissionCatalog id.
var mission_id: StringName = &""
## Neutral animals in a skirmish (user spec 2026-12-21, plans/10p stage 5): on by default,
## a switch in the skirmish menu, `-- skirmish=N no_animals` in the direct start; saves from
## before carry none. Missions take their animals from their world (WorldLook.animal_density)
## regardless.
var animals: bool = false
## A small herd wanders in when hunting thinned the animals out (AnimalManager.immigrate;
## user spec 2026-12-21): off by default, never in a skirmish (Main._setup_animals
## ignores it there), kept for campaign missions that want it.
var animal_immigration: bool = false
## Weather (user spec 2026-12-22, Weather): Weather.OFF (default: sunny, no effect),
## Weather.CHANGEABLE or one of Weather.IDS. Skirmish menu switch, `-- weather=storm` in the
## direct start; missions take it from the MissionCatalog. Every other mode stays sunny.
var weather: StringName = Weather.OFF


static func skirmish(p_ai_count: int, p_map_id: String = MapGenerator.DEFAULT_MAP,
		p_personalities: Array[StringName] = [],
		p_shamans: Array[StringName] = []) -> MatchConfig:
	var config: MatchConfig = MatchConfig.new()
	config.mode = Mode.SKIRMISH
	config.ai_count = clampi(p_ai_count, MIN_AI, MAX_AI)
	config.map_id = p_map_id if p_map_id in MapGenerator.map_ids() else MapGenerator.DEFAULT_MAP
	config.ai_personalities = p_personalities.duplicate()
	config.shaman_choices = p_shamans.duplicate()
	config.fog_of_war = true
	config.animals = true
	return config


## A campaign mission (user spec 2026-12-20): its own world, the shaman of its campaign,
## fog of war. An unknown id falls back to the first mission of the catalog.
static func mission(p_id: StringName) -> MatchConfig:
	var config: MatchConfig = MatchConfig.new()
	config.mode = Mode.MISSION
	config.mission_id = p_id if MissionCatalog.has(p_id) else MissionCatalog.ids()[0]
	config.map_id = MissionCatalog.map_id(config.mission_id)
	config.shaman_choices = MissionCatalog.shamans(config.mission_id)
	config.fog_of_war = true
	config.weather = MissionCatalog.weather(config.mission_id)
	return config


## The personality choice of AI slot `index` (0-based), PERSONALITY_RANDOM if unset.
func personality_choice(index: int) -> StringName:
	if index >= 0 and index < ai_personalities.size():
		return ai_personalities[index]
	return PERSONALITY_RANDOM


## The shaman choice of tribe `tribe_id` (0 = the player), ShamanKind.RANDOM if unset.
func shaman_choice(tribe_id: int) -> StringName:
	if tribe_id >= 0 and tribe_id < shaman_choices.size():
		return shaman_choices[tribe_id]
	return ShamanKind.RANDOM


## Whether tribe `tribe_id` has a shaman in this mode (2026-12-12): in survival
## only the player (tribe 0), and nobody in the golem survival or the vehicle
## scenarios; everywhere else every tribe. Main draws a shaman kind exactly for
## these tribes.
func has_shaman(tribe_id: int) -> bool:
	if mode == Mode.VEHICLE_BATTLE:
		return false
	if mode == Mode.SURVIVAL:
		return tribe_id == 0 and variant != VARIANT_GOLEMS
	if mode == Mode.MISSION:
		return MissionCatalog.has_shaman(mission_id, tribe_id)
	return true


static func start_mission() -> MatchConfig:
	var config: MatchConfig = MatchConfig.new()
	config.mode = Mode.START_MISSION
	return config


static func debug_battle() -> MatchConfig:
	var config: MatchConfig = MatchConfig.new()
	config.mode = Mode.DEBUG_BATTLE
	return config


## Stress-test sandbox (phase 8.2 follow-up): four full armies (units +
## catapults + spell-slinging shamans) clash in the island centre.
static func stress_test() -> MatchConfig:
	var config: MatchConfig = MatchConfig.new()
	config.mode = Mode.STRESS_TEST
	return config


## Survival ("Überleben"): a small player base against Balance.SURVIVAL_WAVE_COUNT
## waves of a second tribe that owns no building, no shaman and no AI — the
## waves are driven by SurvivalMode.
static func survival() -> MatchConfig:
	var config: MatchConfig = MatchConfig.new()
	config.mode = Mode.SURVIVAL
	return config


## Endless survival ("Endlos-Überleben", 2026-11-16): the same base and waves,
## but past wave SURVIVAL_WAVE_COUNT it goes on, every wave bigger than the last.
static func survival_endless() -> MatchConfig:
	var config: MatchConfig = survival()
	config.endless = true
	return config


## Survival on the large island (user spec 2026-11-19): the 20 waves with twice the growth per wave
## and twice the pause between them (Balance.SURVIVAL_LARGE_*).
static func survival_large() -> MatchConfig:
	var config: MatchConfig = survival()
	config.variant = VARIANT_LARGE
	config.map_id = MapGenerator.ISLAND_LARGE
	return config


## Golem survival (user spec 2026-11-19): two golems grown to their first sit size, no base; endless
## waves in small groups from every side; lost only when both golems are dead (Balance.GOLEM_SURVIVAL_*).
static func survival_golems() -> MatchConfig:
	var config: MatchConfig = survival()
	config.variant = VARIANT_GOLEMS
	config.endless = true
	return config


## Vehicle scenario (user spec 2026-12-12): the player's army of
## Balance.VEHICLE_SCENARIO_ARMY fighters and Balance.VEHICLE_SCENARIO_VEHICLES
## technician-crewed vehicles of one kind (VEHICLE_KINDS) against an attacking
## army of Balance.VEHICLE_SCENARIO_ENEMIES. A sandbox like the debug battle: no
## bases, no shamans, no win tracking. An unknown kind falls back to the catapult.
static func vehicle_battle(p_kind: StringName) -> MatchConfig:
	var config: MatchConfig = MatchConfig.new()
	config.mode = Mode.VEHICLE_BATTLE
	config.vehicle_kind = p_kind if p_kind in VEHICLE_KINDS else VEHICLE_CATAPULT
	return config


## The main menu's background (user spec 2026-12-12): two armies keep sending warriors,
## firewarriors, preachers and the three ground vehicles into an endless fight while
## their shamans cast; silent, no win tracking, never saved. Driven by MenuBattle.
static func menu_battle() -> MatchConfig:
	var config: MatchConfig = MatchConfig.new()
	config.mode = Mode.MENU_BATTLE
	return config


## German name of a vehicle kind (menu, mode label).
static func vehicle_label(kind: StringName) -> String:
	match kind:
		VEHICLE_FIRE_RAM:
			return "Feuerramme"
		VEHICLE_FLAK:
			return "Bolzenwerfer Ausf. A"
	return "Katapult"


## Plain-data copy for the save game (GameSnapshot).
func to_dict() -> Dictionary:
	return {
		"mode": int(mode),
		"ai_count": ai_count,
		"difficulty": int(difficulty),
		"endless": endless,
		"variant": String(variant),
		"map_id": map_id,
		"ai_personalities": ai_personalities.map(func(p: StringName) -> String: return String(p)),
		"shaman_choices": shaman_choices.map(func(s: StringName) -> String: return String(s)),
		"fog_of_war": fog_of_war,
		"mission_id": String(mission_id),
		"animals": animals,
		"animal_immigration": animal_immigration,
		"weather": String(weather),
	}


static func from_dict(data: Dictionary) -> MatchConfig:
	var config: MatchConfig = MatchConfig.new()
	config.mode = int(data.get("mode", Mode.SKIRMISH)) as Mode
	config.ai_count = int(data.get("ai_count", MIN_AI))
	var saved_difficulty: int = int(data.get("difficulty", Difficulty.HARD))
	if saved_difficulty in Difficulty.values():
		config.difficulty = saved_difficulty as Difficulty
	config.endless = bool(data.get("endless", false))
	config.variant = StringName(String(data.get("variant", String(VARIANT_BASE))))
	config.map_id = String(data.get("map_id", MapGenerator.DEFAULT_MAP))
	config.ai_personalities.clear()
	for p in data.get("ai_personalities", []):
		config.ai_personalities.append(StringName(String(p)))
	config.shaman_choices.clear()
	for s in data.get("shaman_choices", []):
		config.shaman_choices.append(StringName(String(s)))
	# Saves from before 2026-12-20 carry no flag: a skirmish has fog since then.
	config.fog_of_war = bool(data.get("fog_of_war", config.mode == Mode.SKIRMISH))
	config.mission_id = StringName(String(data.get("mission_id", "")))
	config.animals = bool(data.get("animals", false))
	config.animal_immigration = bool(data.get("animal_immigration", false))
	# Saves from before 2026-12-23 carry none and stay sunny.
	var saved_weather: StringName = StringName(String(data.get("weather", "")))
	config.weather = saved_weather if Weather.is_choice(saved_weather) else Weather.OFF
	return config


## The weather this mode plays in: only skirmish and missions have any.
func effective_weather() -> StringName:
	return weather if mode == Mode.SKIRMISH or mode == Mode.MISSION else Weather.OFF


## Can a match of this mode be saved? The sandboxes (debug battle, stress test)
## run on scripted drivers in Main that the save game does not cover; neither does it
## cover the script state of a mission yet (2026-12-20).
func can_save() -> bool:
	return mode == Mode.SKIRMISH or mode == Mode.SURVIVAL or mode == Mode.START_MISSION


## German name of the mode for save-game slots.
func mode_label() -> String:
	match mode:
		Mode.SKIRMISH:
			return "Skirmish (%d KI)" % clampi(ai_count, MIN_AI, MAX_AI)
		Mode.START_MISSION:
			return "Startmission"
		Mode.SURVIVAL:
			if variant == VARIANT_GOLEMS:
				return "Golemin-Überleben"
			if variant == VARIANT_LARGE:
				return "Überleben (große Karte)"
			return "Endlos-Überleben" if endless else "Überleben"
		Mode.DEBUG_BATTLE:
			return "Debugschlacht"
		Mode.STRESS_TEST:
			return "Stresstest"
		Mode.VEHICLE_BATTLE:
			return "Fahrzeugszenario (%s)" % vehicle_label(vehicle_kind)
		Mode.MENU_BATTLE:
			return "Menühintergrund"
		Mode.MISSION:
			return "Mission: %s" % MissionCatalog.title(mission_id)
	return "Partie"


## Number of tribes the match needs (player + AIs). START_MISSION, DEBUG_BATTLE
## and SURVIVAL always run with two tribes (blue vs. red), like before; the
## stress test always fields four armies.
func tribe_count() -> int:
	if mode == Mode.SKIRMISH:
		return 1 + clampi(ai_count, MIN_AI, MAX_AI)
	if mode == Mode.STRESS_TEST:
		return 4
	if mode == Mode.MISSION:
		return MissionCatalog.tribe_count(mission_id)
	return 2
