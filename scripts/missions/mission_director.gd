class_name MissionDirector extends Node

## Runs a campaign mission (user spec 2026-12-20): world access for the mission's script,
## the goal list, the spoken lines and the small cutscenes (start, end, rarely in
## between). The script (MissionScript) says WHAT happens; this node knows HOW.
##
## Like SurvivalMode it gets every reference handed in and asks no autoload, so the
## tests build it without a scene: tick() is the simulation step, advance() the step of
## lines and cutscenes (real time, also while a frozen cutscene pauses the tree).
##
## Cutscenes are a list of steps, played one after the other:
##   {"cam": Vector3, "boom": float, "time": float}  glide the view there; a boom below
##                                                   8 m (down to CameraRig.near_boom, 4)
##                                                   tilts it to a view from the side.
##                                                   Optional: "yaw" (radians) turns it
##                                                   (look_yaw), "arc" (metres) lifts it
##                                                   on the way between two close views,
##                                                   "track" (Callable -> Vector3) keeps
##                                                   the view on something that moves,
##                                                   also through the lines that follow
##   {"say": line id}                                show and speak a line, wait for it
##   {"wait": seconds}
##   {"call": Callable}                              do something (spawn, order, goal)
##   {"title": seconds}                              the mission's title card
##   {"flash": seconds}                              a white flash over the picture
##   {"ask": id, "question": String,                 a decision (ask): the world stands still
##    "answers": [{"id", "text", "steps"}, ...]}     until the player answers; "steps"
##                                                   (optional) play on after that answer
## Skipping (space, enter, escape) still runs every remaining "call", so the world is
## the same afterwards; it stops at a decision, which nobody can skip. While a cutscene runs the player gives no orders and the camera
## takes no input. `freeze` pauses the world for its length.

signal objectives_changed
signal line_shown(speaker: String, text: String, seconds: float)
signal line_cleared
signal cutscene_started
signal cutscene_ended
signal title_card(heading: String, title: String, sub: String, seconds: float)
signal flash(seconds: float)
## Point the player to a spell in the bar (it pulses), or stop doing so.
signal spell_hint(spell_id: StringName, on: bool)
## The bar under the goals: its text and how full it is (0 .. 1); below 0 it goes away.
signal bar_changed(text: String, share: float)
## A decision is up (texts of the two or three answers) / was made.
signal choice_asked(question: String, answers: Array[String])
signal choice_made(id: StringName, answer: StringName)
## The player may place another kind of building from now on (unlock_building).
signal building_unlocked(kind: StringName)

const PLAYER: int = 0
## Pause between two lines, seconds.
const LINE_GAP: float = 0.35
## The glide back to the shaman after a cutscene, seconds.
const RETURN_TIME: float = 0.9
## Ring search for building plots and unit spots, cells.
const PLACE_SEARCH: int = 14
## Marker beam over a goal on the map.
const MARKER_HEIGHT: float = 16.0
const MARKER_RADIUS: float = 0.45
const MARKER_COLOR: Color = Color(1.0, 0.82, 0.35, 0.55)
## The goal marker goes out once the shaman has come this close (user request
## 2026-12-21) and stays out until a goal elsewhere (MARKER_NEW_TARGET away) is marked.
const MARKER_REACH: float = 8.0
const MARKER_NEW_TARGET: float = 15.0
## Log seats stand this far from the middle of their campfire (metres).
const FIREPLACE_SEAT_DIST: float = 1.35
## What open_yaw keeps free of trees between a close view and what it shows (metres).
const OPEN_VIEW_LENGTH: float = 6.5
const OPEN_VIEW_SIDE: float = 2.2
## A fallen log lies only where its two ends differ by at most this much (metres).
const LOG_MAX_DROP: float = 0.9

var mission: MissionScript = null
var td: TerrainData = null
var nav: NavGrid = null
var tribes: Array[Tribe] = []
var unit_manager: UnitManager = null
var building_manager: BuildingManager = null
var commands: TribeCommands = null
var tree_manager: TreeManager = null
## GameState (the autoload in the game, an own instance in the tests).
var game_state: Node = null
## Optional, set by Main: missing in the tests. Camera rig and end screen are held
## untyped on purpose: their scripts ask the GameState autoload, which the headless
## test runner does not have, and this class is loaded by MatchConfig through the
## catalog. Used of the rig: input_locked, boom(), set_view(); of the end screen:
## victory_subtitle, defeat_subtitle.
var camera: Node3D = null
var fog: FogOfWar = null
var weather: Weather = null
var voice: MissionVoice = null
var end_screen: Control = null

var player: Tribe = null
var objectives: Array[MissionObjective] = []
## The bar under the goals (set_bar); below 0 there is none.
var bar_text: String = ""
var bar_share: float = -1.0
## Mission time in seconds (world time: stands still in a frozen cutscene).
var time: float = 0.0
## Every line shown so far, in order (the tests read it).
var spoken: Array[StringName] = []
## 0 = running, 1 = won, -1 = lost through the script (the shaman's death is the
## ordinary defeat rule of GameState).
var result: int = 0
var cutscenes_played: int = 0
## What the player decided so far: question id -> answer id. A won mission leaves it to the
## campaign (CampaignProgress.set_choices).
var choices: Dictionary = {}

var _lines: Dictionary = {}
var _line_queue: Array[StringName] = []
var _line_requested: Dictionary = {}
var _line_left: float = 0.0
var _line_active: bool = false

var _cut_active: bool = false
var _cut_freeze: bool = false
var _cut_return: bool = true
var _steps: Array = []
var _step_index: int = 0
var _step_time: float = 0.0
var _step_length: float = 0.0
var _cam_from: Vector3 = Vector3.ZERO
var _cam_from_boom: float = 0.0
var _cam_to: Vector3 = Vector3.ZERO
var _cam_to_boom: float = 0.0
var _cam_from_yaw: float = 0.0
var _cam_to_yaw: float = 0.0
var _cam_arc: float = 0.0
var _cam_moving: bool = false
var _cam_track: Callable = Callable()
var _saved_view: Vector3 = Vector3.ZERO
var _saved_boom: float = 45.0
var _saved_yaw: float = 0.0
var _pending_cutscenes: Array = []
## The "ask" step waiting for its answer, empty without one.
var _choice: Dictionary = {}

var _spawn_taken: Dictionary = {}
var _marker: MeshInstance3D = null
## Where the goal marker stands (Vector3.INF: none), also without a screen (tests).
var marker_pos: Vector3 = Vector3.INF
## She has been at the marked place: the marker stays out (see MARKER_REACH).
var marker_reached: bool = false
var _reached_at: Vector3 = Vector3.INF
## Props of the world (DecorProp), {"kind", "pos", "yaw"}: kept without a screen too (tests).
var props: Array[Dictionary] = []


func _ready() -> void:
	# Lines and cutscenes go on while a frozen cutscene pauses the tree.
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(p_mission: MissionScript, p_td: TerrainData, p_nav: NavGrid, p_tribes: Array[Tribe],
		p_unit_manager: UnitManager, p_building_manager: BuildingManager,
		p_commands: TribeCommands, p_game_state: Node,
		p_tree_manager: TreeManager = null) -> void:
	mission = p_mission
	td = p_td
	nav = p_nav
	tribes = p_tribes
	unit_manager = p_unit_manager
	building_manager = p_building_manager
	commands = p_commands
	game_state = p_game_state
	tree_manager = p_tree_manager
	player = tribes[PLAYER]
	mission.d = self
	_lines = mission.lines()


## Applies the mission's limits (shaman kinds, buildings, spells) and lets the script
## put its world on the map. Returns the camera's start cell.
func build() -> Vector2i:
	var id: StringName = mission.mission_id()
	for tribe in tribes:
		var kind: StringName = MissionCatalog.shaman_kind(id, tribe.id)
		if kind != &"":
			tribe.shaman_kind = kind
	# The tech tree opens over the journey: only what the mission names.
	player.mission_limits = true
	player.mission_buildings = mission.allowed_buildings()
	var allowed: Array[StringName] = mission.allowed_spells()
	var spells: Array[Spell] = []
	for spell in Spell.create_player_set():
		if spell.id in allowed:
			spells.append(spell)
	player.set_spells(spells)
	# Tribes without a shaman of their own are scenery driven by the script: they
	# never drop out of the match for having no unit left.
	if game_state != null:
		for tribe in tribes:
			if tribe.id != PLAYER:
				game_state.set_defeat_exempt(tribe.id, true)
	return mission.build_world()


func start() -> void:
	mission.start()


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	tick(delta)


func _process(delta: float) -> void:
	# The pause menu holds lines and cutscenes too; a frozen cutscene is our own pause.
	if get_tree().paused and not (_cut_active and (_cut_freeze or in_choice())):
		return
	advance(delta)


## One simulation step of the mission.
func tick(delta: float) -> void:
	if mission == null or is_over():
		return
	time += delta
	mission.tick(delta)
	_check_marker_reached()


## Whether the goal marker is up (set and not reached yet).
func marker_shown() -> bool:
	return marker_pos != Vector3.INF and not marker_reached


func _check_marker_reached() -> void:
	if not marker_shown() or shaman_distance(marker_pos) > MARKER_REACH:
		return
	marker_reached = true
	_reached_at = marker_pos
	if _marker != null:
		_marker.visible = false


func is_over() -> bool:
	return result != 0 or (game_state != null and game_state.match_over)


# --- World access for the script ------------------------------------------------------

func cell_pos(cell: Vector2i) -> Vector3:
	return nav.cell_to_world(cell)


## A finished building of `tribe_id` on the first free plot around `cell` (its
## top-left corner). `hp` > 0 gives it that much life instead of its own.
func place(scene: PackedScene, tribe_id: int, cell: Vector2i, hp: int = 0) -> Building:
	var probe: Building = scene.instantiate() as Building
	var fp: Vector2i = probe.footprint
	probe.free()
	for radius in range(0, PLACE_SEARCH):
		for c in ring_cells(cell, radius):
			if not commands.can_place_at(c, fp):
				continue
			var b: Building = building_manager.place_start(scene, tribes[tribe_id], c)
			if b != null and hp > 0:
				b.max_health = hp
				b.health = hp
			return b
	push_warning("Mission: kein Bauplatz bei %s" % cell)
	return null


## A unit of `tribe_id` on the first free walkable cell around `cell`.
func spawn(scene: PackedScene, tribe_id: int, cell: Vector2i) -> Unit:
	for radius in range(0, PLACE_SEARCH):
		for c in ring_cells(cell, radius):
			if _spawn_taken.has(c) or not nav.is_cell_walkable(c) \
					or not commands.can_place_at(c, Vector2i.ONE):
				continue
			_spawn_taken[c] = true
			return unit_manager.spawn_unit(scene, tribe_id, nav.cell_to_world(c))
	push_warning("Mission: kein Platz für eine Einheit bei %s" % cell)
	return null


func spawn_group(scene: PackedScene, tribe_id: int, cell: Vector2i, count: int) -> Array[Unit]:
	var out: Array[Unit] = []
	for i in range(count):
		var u: Unit = spawn(scene, tribe_id, cell)
		if u != null:
			out.append(u)
	return out


## One wild animal for the story at `pos`, a herd of its own (the AnimalManager of the
## match is there from start() on, not yet in build_world). Null without one.
func spawn_animal(kind: Animal.Kind, pos: Vector3) -> Animal:
	var m: Object = AnimalHarm.manager()
	return m.add_animal(kind, pos) if m != null else null


## The place `metres` along `path` (its end when it is shorter; Vector3.INF: no path).
static func along_path(path: PackedVector3Array, metres: float) -> Vector3:
	if path.is_empty():
		return Vector3.INF
	for i in range(1, path.size()):
		var leg: float = flat_distance(path[i - 1], path[i])
		if leg >= metres:
			return path[i - 1].lerp(path[i], metres / maxf(leg, 0.001))
		metres -= leg
	return path[path.size() - 1]


## Mans a watchtower at once (no walk-in). Returns the crew.
func man_tower(tower: Watchtower, scene: PackedScene, count: int) -> Array[Unit]:
	var out: Array[Unit] = []
	if tower == null:
		return out
	for i in range(count):
		var u: Unit = unit_manager.spawn_unit(scene, tower.tribe_id, tower.edge_spawn_position())
		if u != null and tower.admit_crew(u):
			out.append(u)
	return out


## A prop (DecorProp: campfire, log seat) on the first spot around `cell` that is
## walkable and has no building or unit within a cell. Look only: no collision. Returns
## where it stands (Vector3.INF: no room).
func place_prop(kind: StringName, cell: Vector2i, yaw: float = 0.0) -> Vector3:
	for radius in range(0, PLACE_SEARCH):
		for c in ring_cells(cell, radius):
			if not nav.is_cell_walkable(c) \
					or not commands.can_place_at(c - Vector2i.ONE, Vector2i(3, 3)):
				continue
			var pos: Vector3 = nav.cell_to_world(c)
			place_prop_at(kind, pos, yaw)
			return pos
	push_warning("Mission: kein Platz für %s bei %s" % [kind, cell])
	return Vector3.INF


## A prop right at `pos` (no search); the wild trees there make room. `tilt` turns it
## about its own length (local z, the fallen log lying on a slope). Returns its node
## (null without a screen).
func place_prop_at(kind: StringName, pos: Vector3, yaw: float = 0.0, tilt: float = 0.0) -> DecorProp:
	pos.y = td.get_height(pos.x, pos.z)
	props.append({"kind": kind, "pos": pos, "yaw": yaw, "tilt": tilt})
	if tree_manager != null:
		tree_manager.destroy_in_radius(pos, DecorProp.clear_radius(kind) + 0.6)
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		var prop: DecorProp = DecorProp.create(kind, pos, yaw,
			props.size() * 7919 + int(pos.x) * 31 + int(pos.z), tilt)
		add_child(prop)
		return prop
	return null


## Many small props of one kind (tree stumps), drawn together (DecorProp.field). Look
## only; nothing is noted in `props`.
func place_prop_field(kind: StringName, spots: Array[Vector3], salt: int) -> void:
	if spots.is_empty() or not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	for i in range(spots.size()):
		spots[i].y = td.get_height(spots[i].x, spots[i].z)
	var field: Node3D = DecorProp.field(kind, spots, salt)
	if field != null:
		add_child(field)


## Blocks `size` x `size` cells around `pos` for walking (a prop nobody walks through).
func block_ground(pos: Vector3, size: int) -> void:
	var c: Vector2i = nav.world_to_cell(pos)
	@warning_ignore("integer_division")
	nav.fill_solid_region(Rect2i(c - Vector2i.ONE * (size / 2), Vector2i(size, size)), true)


## Fallen logs in the woods (2026-12-21, look only): `count` logs, each next to a
## standing tree drawn by hash, on ground flat enough that it lies on both ends
## (the height difference along it at most LOG_MAX_DROP), kept `keep_clear` metres
## from every position in `avoid`. Deterministic (no RNG). Returns how many lie.
func place_fallen_logs(count: int, salt: int, avoid: Array[Vector3] = [],
		keep_clear: float = 12.0) -> int:
	if tree_manager == null or tree_manager.trees.is_empty():
		return 0
	var placed: int = 0
	var half: float = DecorProp.LOG_HALF_LENGTH
	for i in range(count * 12):
		if placed >= count:
			break
		var n: int = tree_manager.trees.size()
		var tree: TreeResource = tree_manager.trees[int(GroundDecor.hash01(i, 1, salt) * float(n)) % n]
		if not is_instance_valid(tree) or tree.blocked_cells() > 0:
			continue
		var a: float = GroundDecor.hash01(i, 2, salt) * TAU
		var pos: Vector3 = tree.position + Vector3(cos(a), 0.0, sin(a)) * 3.0
		var near: bool = false
		for p: Vector3 in avoid:
			if Vector2(p.x - pos.x, p.z - pos.z).length() < keep_clear:
				near = true
				break
		for prop: Dictionary in props:
			var q: Vector3 = prop.pos
			if Vector2(q.x - pos.x, q.z - pos.z).length() < 6.0:
				near = true
		if near:
			continue
		var yaw: float = GroundDecor.hash01(i, 3, salt) * TAU
		var dir: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))   # local +x after the yaw
		var a_end: Vector3 = pos + dir * half
		var b_end: Vector3 = pos - dir * half
		var ok: bool = true
		for e: Vector3 in [a_end, pos, b_end]:
			var c: Vector2i = nav.world_to_cell(e)
			if not nav.is_cell_walkable(c) or tree_manager.is_blocked_by_tree(c):
				ok = false
		if not ok:
			continue
		var drop: float = td.get_height(a_end.x, a_end.z) - td.get_height(b_end.x, b_end.z)
		if absf(drop) > LOG_MAX_DROP:
			continue
		place_prop_at(&"fallen_log", pos, yaw, atan2(drop, half * 2.0))
		placed += 1
	return placed


## A thicket of thorn bushes (TreeResource.TreeType.THORN, full grown) around `cell`:
## `count` bushes two cells apart in a rough clump, so their blocked cells close up.
## Cells that are not free ground are skipped. Returns how many stand. `type` MAGIC_THORN
## makes it a thicket only a fire ram opens.
func place_thorns(cell: Vector2i, count: int, salt: int,
		type: TreeResource.TreeType = TreeResource.TreeType.THORN) -> int:
	if tree_manager == null:
		return 0
	var placed: int = 0
	var ring: int = 0
	var k: int = 0
	while placed < count and ring < 6:
		for c in ring_cells(cell, ring):
			if placed >= count:
				break
			k += 1
			if c.x % 2 != 0 or c.y % 2 != 0 or GroundDecor.hash01(k, 1, salt) < 0.25:
				continue   # two apart, and a few gaps so the clump is ragged
			var free: bool = true
			for z in range(c.y - 1, c.y + 2):
				for x in range(c.x - 1, c.x + 2):
					var cc: Vector2i = Vector2i(x, z)
					if not nav.is_cell_free_ground(cc) and not tree_manager.is_blocked_by_tree(cc):
						free = false
			if not free or tree_manager.has_tree_at(c):
				continue
			tree_manager.destroy_in_radius(nav.cell_to_world(c), 1.0)
			tree_manager.spawn_tree(c, 2, type)
			placed += 1
		ring += 1
	return placed


## A campfire near `cell` with `seats` log seats around it, facing the fire. Returns
## where the fire burns (Vector3.INF: no room).
func place_fireplace(cell: Vector2i, seats: int = 2, turn: float = 0.0) -> Vector3:
	var fire: Vector3 = place_prop(&"campfire", cell)
	if fire == Vector3.INF:
		return fire
	for i in range(seats):
		var a: float = turn + TAU * float(i) / float(maxi(seats, 1))
		var at: Vector3 = fire + Vector3(cos(a), 0.0, sin(a)) * FIREPLACE_SEAT_DIST
		if nav.is_cell_walkable(nav.world_to_cell(at)):
			place_prop_at(&"log_seat", at, -a - PI * 0.5)
	return fire


## Takes `unit` off the map without killing it (it stays in its tribe): nobody sees or
## fights it until bring_back().
func take_out(unit: Unit) -> void:
	if is_alive(unit) and unit.in_world:
		unit.held_by_mission = true   # no orphan (UnitManager._sweep_orphans)
		unit_manager.remove_from_world(unit)


## Puts a unit taken out back on the map at `pos`; one that is on it moves there at once.
func bring_back(unit: Unit, pos: Vector3) -> void:
	if not is_alive(unit):
		return
	if unit.in_world:
		unit_manager.remove_from_world(unit)
	unit.held_by_mission = false
	unit.position = Vector3(pos.x, td.get_height(pos.x, pos.z), pos.z)
	unit_manager.register(unit)


## The player's shaman is busy off the map: she cannot be picked and casts nothing, her
## picture says `doing` and the seconds left (the script counts them: set_shaman_left).
func send_shaman_away(doing: String, seconds: float = -1.0) -> void:
	take_out(shaman())
	player.shaman_away_text = doing
	player.shaman_away_left = seconds


func set_shaman_left(seconds: float) -> void:
	player.shaman_away_left = maxf(seconds, 0.0)


func call_shaman_back(pos: Vector3) -> void:
	player.shaman_away_text = ""
	player.shaman_away_left = -1.0
	bring_back(shaman(), pos)


## The unit leaves the story (it hides, it jumps to another world): no corpse, no loss
## in the statistics.
func dismiss(unit: Unit) -> void:
	if not is_alive(unit):
		return
	if unit.in_world:
		unit_manager.remove_from_world(unit)
	if unit.tribe != null:
		unit.tribe.remove_unit(unit)
	unit.queue_free()


## Removes the wild trees within `radius` metres of `cell` (a clearing, a village).
func clear_trees(cell: Vector2i, radius: float) -> void:
	if tree_manager != null:
		tree_manager.destroy_in_radius(nav.cell_to_world(cell), radius)


static func ring_cells(center: Vector2i, radius: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if radius == 0:
		cells.append(center)
		return cells
	for dx in range(-radius, radius + 1):
		cells.append(center + Vector2i(dx, -radius))
		cells.append(center + Vector2i(dx, radius))
	for dz in range(-radius + 1, radius):
		cells.append(center + Vector2i(-radius, dz))
		cells.append(center + Vector2i(radius, dz))
	return cells


## Alive and not a goner: a unit thrown to its death counts as dead at once. Untyped on
## purpose (bug report 2026-12-22): scripts keep their units after they fell, and handing
## a freed one to a typed parameter aborts the call. living() then came back empty and
## the village guard counted as beaten after its first dead.
static func is_alive(u: Variant) -> bool:
	return is_instance_valid(u) and u.state != Unit.State.DEAD and not u.doomed


## Untyped like is_alive: a torn down building is freed.
static func stands(b: Variant) -> bool:
	return is_instance_valid(b) and b.health > 0 and not b._destroyed


## The living ones of `units`.
static func living(units: Array[Unit]) -> Array[Unit]:
	var out: Array[Unit] = []
	for u in units:
		if is_alive(u):
			out.append(u)
	return out


## The player's shaman while she lives, else null.
func shaman() -> Unit:
	return player.shaman if is_alive(player.shaman) else null


static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Metres from the shaman to `pos` on the map; INF without her.
func shaman_distance(pos: Vector3) -> float:
	var s: Unit = shaman()
	return flat_distance(s.position, pos) if s != null else INF


## The player learns the ground around `pos` and the buildings on it (fog of war).
func reveal(pos: Vector3, radius: float) -> void:
	if fog != null:
		fog.reveal_area(PLAYER, pos, radius)


## For `seconds` the player sees the disc of `radius` metres around `pos` (a cutscene
## showing a place nobody of his stands at).
func see(pos: Vector3, radius: float, seconds: float) -> void:
	if fog != null:
		fog.add_eye(PLAYER, pos, radius, seconds)


## The weather changes to `kind` over `seconds` (0 = at once), with its look and its effects.
func set_weather(kind: Weather.Kind, seconds: float = Balance.WEATHER_FADE_TIME) -> void:
	if weather != null:
		weather.set_weather(kind, seconds)


## The player learns to build `kind` in the middle of the mission (user spec 2026-12-23).
func unlock_building(kind: StringName) -> void:
	if kind in player.mission_buildings:
		return
	player.mission_buildings.append(kind)
	building_unlocked.emit(kind)


# --- Goals ------------------------------------------------------------------------------

func add_objective(id: StringName, text: String, optional: bool = false) -> MissionObjective:
	var existing: MissionObjective = objective(id)
	if existing != null:
		return existing
	var o: MissionObjective = MissionObjective.new(id, text, optional)
	objectives.append(o)
	objectives_changed.emit()
	return o


func objective(id: StringName) -> MissionObjective:
	for o in objectives:
		if o.id == id:
			return o
	return null


## Takes a goal off the list that the story has overtaken (neither reached nor failed).
func drop_objective(id: StringName) -> void:
	var o: MissionObjective = objective(id)
	if o != null:
		objectives.erase(o)
		objectives_changed.emit()


func objective_done(id: StringName) -> bool:
	var o: MissionObjective = objective(id)
	return o != null and o.state == MissionObjective.State.DONE


func complete(id: StringName) -> void:
	_settle(id, MissionObjective.State.DONE)


func fail(id: StringName) -> void:
	_settle(id, MissionObjective.State.FAILED)


func _settle(id: StringName, state: MissionObjective.State) -> void:
	var o: MissionObjective = objective(id)
	if o == null or o.state == state:
		return
	o.state = state
	objectives_changed.emit()


func set_progress(id: StringName, count: int, total: int) -> void:
	var o: MissionObjective = objective(id)
	if o == null or (o.count == count and o.total == total):
		return
	o.count = count
	o.total = total
	objectives_changed.emit()


## A bar under the goals (one at a time), e.g. how far an enemy has got.
func set_bar(text: String, share: float) -> void:
	bar_text = text
	bar_share = clampf(share, 0.0, 1.0)
	bar_changed.emit(bar_text, bar_share)


func clear_bar() -> void:
	bar_text = ""
	bar_share = -1.0
	bar_changed.emit(bar_text, bar_share)


## A beam of light over a goal on the map (one at a time).
func set_marker(pos: Vector3) -> void:
	if marker_reached and _reached_at != Vector3.INF \
			and flat_distance(pos, _reached_at) < MARKER_NEW_TARGET:
		marker_pos = pos   # the same goal (a guard moves a little): stays out
		return
	marker_reached = false
	_reached_at = Vector3.INF
	marker_pos = pos
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	if _marker == null:
		_marker = MeshInstance3D.new()
		_marker.name = "GoalMarker"
		var mesh: CylinderMesh = CylinderMesh.new()
		mesh.top_radius = MARKER_RADIUS
		mesh.bottom_radius = MARKER_RADIUS
		mesh.height = MARKER_HEIGHT
		mesh.radial_segments = 12
		_marker.mesh = mesh
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = MARKER_COLOR
		_marker.material_override = mat
		_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_marker)
	_marker.visible = true
	_marker.global_position = Vector3(pos.x, td.get_height(pos.x, pos.z) + MARKER_HEIGHT * 0.5, pos.z)


func clear_marker() -> void:
	marker_pos = Vector3.INF
	marker_reached = false
	_reached_at = Vector3.INF
	if _marker != null:
		_marker.visible = false


# --- The end ----------------------------------------------------------------------------

## The line under "Niederlage" when the shaman falls.
func set_defeat_text(text: String) -> void:
	if end_screen != null:
		end_screen.set("defeat_subtitle", text)


func win(subtitle: String) -> void:
	if is_over():
		return
	result = 1
	_line_queue.clear()   # nothing is said after the last word
	if end_screen != null:
		end_screen.set("victory_subtitle", subtitle)
	if game_state != null:
		game_state.declare_winner(PLAYER)


func lose(subtitle: String) -> void:
	if is_over():
		return
	result = -1
	_line_queue.clear()
	set_defeat_text(subtitle)
	if game_state != null:
		game_state.declare_winner(-1)


# --- Lines ------------------------------------------------------------------------------

## Queues a line (shown and spoken after the ones before it).
func say(line_id: StringName) -> void:
	if not _lines.has(line_id):
		push_warning("Mission: unbekannte Zeile %s" % line_id)
		return
	_line_requested[line_id] = true
	_line_queue.append(line_id)


## Queues a line unless it was asked for before. Returns whether it was queued.
func say_once(line_id: StringName) -> bool:
	if _line_requested.has(line_id):
		return false
	say(line_id)
	return true


func was_said(line_id: StringName) -> bool:
	return _line_requested.has(line_id)


## Lines still waiting are overtaken by the story: they are not said any more.
func drop_waiting_lines() -> void:
	_line_queue.clear()


## Shows and speaks a line now; returns how long it takes.
func _show_line(line_id: StringName) -> float:
	var entry: Dictionary = _lines.get(line_id, {})
	var speaker: String = String(entry.get("speaker", ""))
	var text: String = String(entry.get("text", ""))
	var seconds: float = MissionVoice.reading_time(text)
	if voice != null:
		seconds = voice.speak(mission.mission_id(), line_id, text)
	_line_requested[line_id] = true
	spoken.append(line_id)
	line_shown.emit(speaker, text, seconds)
	return seconds


# --- Cutscenes --------------------------------------------------------------------------

func in_cutscene() -> bool:
	return _cut_active


## The "yaw" of a cam step that looks from `from` towards `to`, turned by
## `turn_degrees` (positive: the camera swings to the left of that line of sight).
static func look_yaw(from: Vector3, to: Vector3, turn_degrees: float = 0.0) -> float:
	return wrapf(atan2(from.x - to.x, from.z - to.z) + deg_to_rad(turn_degrees), -PI, PI)


## The "yaw" next to `preferred` from which no tree hides `at` in a close view (2026-12-23,
## places the script does not know beforehand): nothing within OPEN_VIEW_SIDE metres of the
## line from there to the camera, OPEN_VIEW_LENGTH long. `preferred` when every way is grown over.
func open_yaw(at: Vector3, preferred: float) -> float:
	if tree_manager == null:
		return preferred
	var near: Array[Vector2] = []
	for tree in tree_manager.trees:
		if is_instance_valid(tree) \
				and flat_distance(tree.position, at) <= OPEN_VIEW_LENGTH + OPEN_VIEW_SIDE:
			near.append(Vector2(tree.position.x - at.x, tree.position.z - at.z))
	for turn: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.7, -1.7, 2.2, -2.2, 2.7, -2.7, PI]:
		var end: Vector2 = Vector2(sin(preferred + turn), cos(preferred + turn)) * OPEN_VIEW_LENGTH
		var open: bool = true
		for p in near:
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2.ZERO, end)) < OPEN_VIEW_SIDE:
				open = false
				break
		if open:
			return wrapf(preferred + turn, -PI, PI)
	return preferred


## Plays `steps` (see the class comment). `freeze` pauses the world meanwhile;
## `return_camera` glides the view back to the shaman at the end. A cutscene asked for
## while another runs follows it.
func play_cutscene(steps: Array, freeze: bool = false, return_camera: bool = true) -> void:
	if _cut_active:
		_pending_cutscenes.append([steps, freeze, return_camera])
		return
	_cut_active = true
	_cut_freeze = freeze
	_cut_return = return_camera
	_steps = steps.duplicate()
	if return_camera:
		_steps.append({"cam_return": true, "time": RETURN_TIME})
	_step_index = -1
	cutscenes_played += 1
	# A line still on screen gives way; what is queued follows the cutscene.
	if _line_active:
		_line_active = false
		line_cleared.emit()
	if camera != null:
		camera.set("input_locked", true)
		_saved_view = camera.position   # a child of Main, so the world position too
		_saved_boom = float(camera.call("boom"))
		_saved_yaw = camera.rotation.y
	if freeze and is_inside_tree():
		get_tree().paused = true
	cutscene_started.emit()
	_next_step()


## Ends the running cutscene at once; everything its remaining steps would have done
## to the world still happens.
## A decision still to come is not skipped: the cutscene goes on there, seen from the last
## view before it.
func skip_cutscene() -> void:
	if not _cut_active or in_choice():
		return
	var view: Dictionary = _steps[_step_index] if _step_index >= 0 else {}
	for i in range(_step_index + 1, _steps.size()):
		var step: Dictionary = _steps[i]
		if step.has("call"):
			(step["call"] as Callable).call()
			if not _cut_active:
				return   # the call ended the scene
		elif step.has("cam"):
			view = step
		elif step.has("ask"):
			if voice != null:
				voice.stop()
			_jump_to_view(view)
			_step_index = i - 1
			_next_step()
			return
	if voice != null:
		voice.stop()
	if camera != null and _cut_return:
		camera.rotation.y = _saved_yaw
		camera.call("set_view", _return_target(), _saved_boom)
	_finish_cutscene()


## Step of lines and cutscenes, in real time.
func advance(delta: float) -> void:
	if in_choice():
		return   # nothing goes on before the answer
	if _cut_active:
		_advance_cutscene(delta)
		return
	if not _pending_cutscenes.is_empty():
		var next: Array = _pending_cutscenes.pop_front()
		play_cutscene(next[0], next[1], next[2])
		return
	if _line_active:
		_line_left -= delta
		if _line_left <= 0.0:
			_line_active = false
			line_cleared.emit()
	if not _line_active and not _line_queue.is_empty():
		_line_left = _show_line(_line_queue.pop_front()) + LINE_GAP
		_line_active = true


func _advance_cutscene(delta: float) -> void:
	_step_time += delta
	if _cam_track.is_valid():
		_cam_to = _cam_track.call()
	if _cam_moving and camera != null:
		var t: float = clampf(_step_time / maxf(_step_length, 0.01), 0.0, 1.0)
		t = t * t * (3.0 - 2.0 * t)
		camera.rotation.y = lerp_angle(_cam_from_yaw, _cam_to_yaw, t)
		camera.call("set_view", _cam_from.lerp(_cam_to, t),
			lerpf(_cam_from_boom, _cam_to_boom, t) + _cam_arc * 4.0 * t * (1.0 - t))
	elif _cam_track.is_valid() and camera != null:
		camera.call("set_view", _cam_track.call(), float(camera.call("boom")))
	if _step_time >= _step_length:
		_next_step()


## Starts the next step that takes time; "call" steps run on the way.
func _next_step() -> void:
	_cam_moving = false
	while true:
		_step_index += 1
		if _step_index >= _steps.size():
			_finish_cutscene()
			return
		var step: Dictionary = _steps[_step_index]
		_step_time = 0.0
		if step.has("call"):
			(step["call"] as Callable).call()
			if not _cut_active:
				return   # the call ended the mission or skipped
			continue
		if step.has("ask"):
			_open_choice(step)
			return
		if step.has("say"):
			_step_length = _show_line(step["say"]) + LINE_GAP
			return
		if step.has("wait"):
			_step_length = float(step["wait"])
			return
		if step.has("title"):
			var id: StringName = mission.mission_id()
			_step_length = float(step["title"])
			title_card.emit(MissionCatalog.heading(id), MissionCatalog.title(id),
				MissionCatalog.world_name(id), _step_length)
			return
		if step.has("flash"):
			_step_length = float(step["flash"])
			flash.emit(_step_length)
			return
		if step.has("cam") or step.has("cam_return"):
			_step_length = float(step.get("time", 1.0))
			_cam_track = step.get("track", Callable())
			if camera == null:
				continue
			_cam_from = camera.position
			_cam_from_boom = float(camera.call("boom"))
			_cam_to = _return_target() if step.has("cam_return") \
				else (_cam_track.call() if _cam_track.is_valid() else step["cam"])
			_cam_to_boom = _saved_boom if step.has("cam_return") \
				else float(step.get("boom", _cam_from_boom))
			_cam_from_yaw = camera.rotation.y
			_cam_to_yaw = _saved_yaw if step.has("cam_return") \
				else float(step.get("yaw", _cam_from_yaw))
			_cam_arc = float(step.get("arc", 0.0))
			_cam_moving = true
			return


## The view at the end of the "cam" step `step` at once (nothing for any other step).
func _jump_to_view(step: Dictionary) -> void:
	if camera == null or not step.has("cam"):
		return
	var track: Callable = step.get("track", Callable())
	camera.rotation.y = float(step.get("yaw", camera.rotation.y))
	camera.call("set_view", track.call() if track.is_valid() else step["cam"],
		float(step.get("boom", camera.call("boom"))))


# --- Decisions (user spec 2026-12-24) -------------------------------------------------------

## Puts a question to the player: the world stands still until one of the two or three
## `answers` ({"id": StringName, "text": String, optional "steps": cutscene steps that follow
## it}) is chosen. A small cutscene of its own; inside a longer one use an "ask" step.
func ask(id: StringName, question: String, answers: Array) -> void:
	play_cutscene([{"ask": id, "question": question, "answers": answers}], true, false)


func in_choice() -> bool:
	return not _choice.is_empty()


## The player's answer to question `id` in this mission, &"" while it was not asked.
func answer(id: StringName) -> StringName:
	return choices.get(id, &"")


func _open_choice(step: Dictionary) -> void:
	var answers: Array = step.get("answers", [])
	if answers.is_empty() or answers.size() > ChoicePanel.MAX_ANSWERS:
		push_error("Mission: Frage %s hat %d Antworten (erlaubt: 1 bis %d)" % [step["ask"], answers.size(),
			ChoicePanel.MAX_ANSWERS])
		_step_length = 0.0
		return
	_choice = step
	line_cleared.emit()
	if is_inside_tree():
		get_tree().paused = true
	var texts: Array[String] = []
	for a: Dictionary in answers:
		texts.append(String(a["text"]))
	choice_asked.emit(String(step["question"]), texts)


## Answer number `index` (from 0) to the open question; the scene goes on with its steps.
func choose(index: int) -> void:
	if not in_choice():
		return
	var answers: Array = _choice["answers"]
	if index < 0 or index >= answers.size():
		return
	var id: StringName = _choice["ask"]
	var picked: Dictionary = answers[index]
	_choice = {}
	choices[id] = StringName(picked["id"])
	if not _cut_freeze and is_inside_tree():
		get_tree().paused = false
	var follow: Array = picked.get("steps", [])
	for i in range(follow.size()):
		_steps.insert(_step_index + 1 + i, follow[i])
	choice_made.emit(id, choices[id])
	_next_step()


## Where the view goes back to: the shaman, or where it was without her.
func _return_target() -> Vector3:
	var s: Unit = shaman()
	return s.position if s != null and s.in_world else _saved_view


func _finish_cutscene() -> void:
	_cut_active = false
	_cam_moving = false
	_cam_track = Callable()
	_steps = []
	if camera != null:
		camera.set("input_locked", false)
	if _cut_freeze and is_inside_tree():
		get_tree().paused = false
	_cut_freeze = false
	line_cleared.emit()
	cutscene_ended.emit()
