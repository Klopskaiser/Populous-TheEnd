extends Node

## Central game-state autoload. Autoload "GameState".
##
## Holds access points to the terrain data model and the tribes (created by
## Main at startup), drives the tribe ticks (mana economy) and — once Main
## enables tracking — the win/lose condition (phase 7).

## A tribe with no units and no usable spawn-capable building left is
## defeated. Fired once per tribe.
signal tribe_defeated(tribe_id: int)
## The match is decided: the player lost (winner_id != PLAYER_TRIBE) or is the
## last tribe standing (winner_id == PLAYER_TRIBE). Fired once.
signal match_ended(winner_id: int)
## winner_id of a drawn match (golem overdrive: the world broke apart). -1 stays "everyone gone".
const DRAW: int = -2

var terrain_data: TerrainData = null
var terrain: Node3D = null   # the Terrain node (set by Main on startup)
var nav_grid: NavGrid = null

## Id of the active map (phase 7i); drives minimap mask/label. Set by Main.
var map_id: String = MapGenerator.DEFAULT_MAP

## Player (index 0, blue) and AIs — identical Tribe instances.
var tribes: Array[Tribe] = []

## Fixed seed for the skirmish island (kept here so all systems agree on it).
const ISLAND_SEED: int = 1337

## Tribe id of the human player.
const PLAYER_TRIBE: int = 0

## Seconds between defeat checks (they also cover pure damage events, e.g. a
## tornado disabling the last hut without destroying it).
const DEFEAT_CHECK_INTERVAL: float = 1.0

## Configuration of the next/current match, set by the main menu and consumed
## by Main._ready(). null = direct scene start (Main falls back to the
## start mission).
var match_config: MatchConfig = null

## Win-condition tracking (enabled by Main once the bases are populated;
## stays off for the debug battle sandbox).
var match_over: bool = false
var _win_tracking: bool = false
var _defeated: Dictionary[int, bool] = {}
var _defeat_timer: float = 0.0
## Tribes the defeat check leaves alone (survival mode: the wave tribe owns no
## unit between two waves and must not drop out — and end the match — for it).
## Empty in every other mode, so skirmish and the start mission are untouched.
var _defeat_exempt: Dictionary[int, bool] = {}

## Game time of the running match in seconds (2026-11-23: save game metadata and
## end screen). Counts while the tree runs (this autoload pauses with it) and the
## match is not decided; Main resets it at every match start, a loaded game sets it.
var match_time: float = 0.0

## A save game waiting to be restored (SaveGame body, see GameSnapshot): set by the
## load buttons right before the main scene is (re)loaded, consumed once by
## Main._ready (take_pending_load). Empty = start a fresh match from match_config.
var pending_load: Dictionary = {}


func _ready() -> void:
	# First autoload: apply persisted keyboard overrides to the InputMap once,
	# before any scene (menu or match) processes input.
	InputSettings.apply_overrides()


func _process(delta: float) -> void:
	if not tribes.is_empty() and not match_over:
		match_time += delta
	for tribe in tribes:
		# An eliminated tribe (10d) is dead weight: no mana income, no spell
		# charges. Without this it would keep charging spells forever.
		if tribe.eliminated:
			continue
		tribe.tick(delta, false)
	if _win_tracking and not match_over:
		_defeat_timer -= delta
		if _defeat_timer <= 0.0:
			_defeat_timer = DEFEAT_CHECK_INTERVAL
			check_defeats()


func get_tribe(id: int) -> Tribe:
	if id >= 0 and id < tribes.size():
		return tribes[id]
	return null


## Starts win/lose tracking for the current tribes. Call AFTER the bases are
## populated (a tribe without units/buildings would be "defeated" instantly).
func start_win_tracking() -> void:
	match_over = false
	_defeated.clear()
	_defeat_timer = DEFEAT_CHECK_INTERVAL
	_win_tracking = true


## Disables tracking (scene rebuild, debug-battle sandbox).
func stop_win_tracking() -> void:
	_win_tracking = false
	match_over = false
	_defeated.clear()
	_defeat_exempt.clear()


## Shields a tribe from the defeat check (or lifts the shield again). A shielded
## tribe is never eliminated and counts as a survivor, however few units it has.
## Used by SurvivalMode for the wave tribe: shielded while waves are still to
## come, released with the last wave — from then on the ordinary rule ("no
## living unit left") decides the match. Cleared by stop_win_tracking()/reset().
func set_defeat_exempt(tribe_id: int, exempt: bool) -> void:
	if exempt:
		_defeat_exempt[tribe_id] = true
	else:
		_defeat_exempt.erase(tribe_id)


func is_defeat_exempt(tribe_id: int) -> bool:
	return _defeat_exempt.has(tribe_id)


## Checks every tribe once and fires tribe_defeated/match_ended. Public so
## tests (and events) can force a check without waiting for the throttle.
func check_defeats() -> void:
	if not _win_tracking or match_over:
		return
	for tribe in tribes:
		if _defeated.get(tribe.id, false) or _defeat_exempt.has(tribe.id):
			continue
		if is_tribe_defeated(tribe):
			_defeated[tribe.id] = true
			# Exactly once, on the transition: raze whatever is left and lock the
			# tribe out of every action (phase 10d).
			tribe.eliminate()
			tribe_defeated.emit(tribe.id)
	_evaluate_match_end()


## Defeated = no living unit left. Buildings cannot save a tribe any more
## (phase 10d): since 7i a hut only produces WITH crew, and crew members are
## units themselves — so with zero units every hut is idle forever. Training
## buildings need a living brave to walk in, damaged/unfinished buildings need
## workers, and the reincarnation circle only respawns a shaman while followers
## live (it destroys itself otherwise). A tribe at zero units can never recover.
static func is_tribe_defeated(tribe: Tribe) -> bool:
	if tribe.eliminated:
		return true
	for unit in tribe.units:
		# Vehicles are devices, not followers: a tribe left with nothing but an
		# empty catapult has nobody to man it and is out (2026-09-06).
		if is_instance_valid(unit) and unit.state != Unit.State.DEAD \
				and unit.counts_population:
			return false
	return true


## Ends the match when the player fell or only one tribe is left standing.
func _evaluate_match_end() -> void:
	if _defeated.get(PLAYER_TRIBE, false):
		match_over = true
		match_ended.emit(_last_survivor())
		return
	var survivors: Array[int] = []
	for tribe in tribes:
		if not _defeated.get(tribe.id, false):
			survivors.append(tribe.id)
	if survivors.size() == 1:
		match_over = true
		match_ended.emit(survivors[0])


## Golem overdrive (2026-12-10): the world broke apart — nobody wins. match_ended fires with DRAW
## (once, like any other end; also in sandboxes without win tracking, the world is gone either way).
func declare_draw() -> void:
	if match_over:
		return
	match_over = true
	match_ended.emit(DRAW)


## A scripted end (campaign missions, 2026-12-20): the mission's own goal is reached or
## lost — match_ended fires with `tribe_id` as the winner (once, like any other end).
func declare_winner(tribe_id: int) -> void:
	if match_over:
		return
	match_over = true
	match_ended.emit(tribe_id)


## Any surviving tribe id (for the defeat case; -1 when everyone is gone).
func _last_survivor() -> int:
	for tribe in tribes:
		if not _defeated.get(tribe.id, false):
			return tribe.id
	return -1


## Hands the waiting save game over exactly once (Main._ready).
func take_pending_load() -> Dictionary:
	var data: Dictionary = pending_load
	pending_load = {}
	return data


## Save-game view of the win tracking: which tribes are out and which are shielded.
func save_tracking() -> Dictionary:
	return {
		"match_time": match_time,
		"defeated": _defeated.keys(),
		"exempt": _defeat_exempt.keys(),
	}


## Restores save_tracking() — after start_win_tracking() and after the scenario
## nodes (SurvivalMode) set their own shields, so the saved state wins.
func load_tracking(data: Dictionary) -> void:
	match_time = float(data.get("match_time", 0.0))
	_defeated.clear()
	for id in data.get("defeated", []):
		_defeated[int(id)] = true
	_defeat_exempt.clear()
	for id in data.get("exempt", []):
		_defeat_exempt[int(id)] = true


func reset() -> void:
	match_time = 0.0
	terrain_data = null
	terrain = null
	nav_grid = null
	tribes = []
	match_over = false
	_win_tracking = false
	_defeated.clear()
	_defeat_exempt.clear()
