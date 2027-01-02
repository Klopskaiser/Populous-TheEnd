class_name MenuBattle extends Node

## The battle behind the main menu (user spec 2026-12-12): two armies (tribe 0 and
## tribe 1, on either end of a battle axis through the island centre) keep sending
## warriors, stag warriors, firewarriors, preachers and all five ground vehicles into
## the fight, endlessly. Each side has a shaman who casts a random spell now and
## then (charges refilled; she comes back after a while when killed). Newcomers
## appear out of the camera's picture and walk in: each spawn searches the side's
## half of the island for a spot the orbiting camera does not see, and when there
## is none any more the battle axis turns square to the view again. Whatever a
## spell does to the ground (earthquake, volcano, landbridge, sink, flatten) is
## levelled back to the map's original heights soon after, so the scene never
## wears out. Silent (AudioManager.world_muted) and bounded: no side ever has more
## than MAX_UNITS units or MAX_VEHICLES vehicles, so units and projectiles cannot
## pile up. Everything runs on this node's own physics tick — no SceneTreeTimers
## or tweens that could outlive the menu.
##
## Main adds it in MatchConfig.Mode.MENU_BATTLE (Main._setup_menu_battle); the menu
## owns that Main, so leaving the menu frees all of it.

const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const STAG_WARRIOR_SCENE: PackedScene = preload("res://scenes/units/stag_warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const PREACHER_SCENE: PackedScene = preload("res://scenes/units/preacher.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const TECHNICIAN_SCENE: PackedScene = preload("res://scenes/units/technician.tscn")
const VEHICLE_SCENES: Array[PackedScene] = [
	preload("res://scenes/units/siege_engine.tscn"),
	preload("res://scenes/units/fire_ram.tscn"),
	preload("res://scenes/units/crossbow_flak.tscn"),
	preload("res://scenes/units/steam_tank_crossbow.tscn"),
	preload("res://scenes/units/steam_tank_cannon.tscn"),
]

## The two sides: tribe 0 and tribe 1.
const SIDES: int = 2
## Upper bound per side: every unit of the tribe (crew included). Reinforcements
## stop at it, so the losing side — with fewer units alive — gets more of them.
const MAX_UNITS: int = 70
## Upper bound of vehicles per side (crewed or not).
const MAX_VEHICLES: int = 3
## Units each side starts with, close to the centre so the fight is on at once.
const START_UNITS: int = 30
## Distance of the start lines and of the gates (what each side marches at: the
## enemy's gate) from the island centre, in cells along the battle axis.
const START_OFFSET: int = 8
const GATE_OFFSET: int = 22
## Reinforcements come in out of the picture: the search runs over rings from
## SPAWN_MIN_RADIUS to SPAWN_MAX_RADIUS cells around the centre, within
## SPAWN_HALF_ANGLE degrees of the side's end of the axis, nearest to its gate first.
const SPAWN_MIN_RADIUS: int = 18
const SPAWN_MAX_RADIUS: int = 64
const SPAWN_RADIUS_STEP: int = 3
const SPAWN_ANGLE_STEP: float = 8.0
const SPAWN_HALF_ANGLE: float = 80.0
## A spot counts as hidden when no point within SPAWN_CHECK_REACH metres (a squad
## spreads that far) and up to SPAWN_CHECK_HEIGHT above the ground lands on the
## screen grown by SPAWN_SCREEN_MARGIN pixels.
const SPAWN_CHECK_REACH: float = 3.0
const SPAWN_CHECK_HEIGHT: float = 3.0
const SPAWN_SCREEN_MARGIN: float = 48.0
## The axis turns at most this often (seconds), square to the view give or take
## AXIS_JITTER degrees.
const AXIS_MIN_HOLD: float = 8.0
const AXIS_JITTER: float = 25.0
## Seconds between two reinforcement squads of one side, and their size.
const SQUAD_INTERVAL: float = 5.0
const SQUAD_SIZE: int = 7
## Seconds between two vehicles of one side.
const VEHICLE_INTERVAL: float = 16.0
## Idle units get a new attack-move at the enemy gate this often.
const REORDER_INTERVAL: float = 3.0
## Seconds between two spells (the sides take turns).
const SPELL_INTERVAL: float = 6.0
## A killed shaman comes back at her gate after this many seconds.
const SHAMAN_RESPAWN: float = 12.0
## The spells the shamans pick from (no golems, no tree growth: they would stay).
const SPELLS: Array[StringName] = [
	&"fireball", &"lightning", &"swarm", &"tornado", &"firestorm", &"hypnosis",
	&"earthquake", &"volcano", &"landbridge", &"sink", &"flatten"]
## Ground changed by a spell is levelled back this many seconds after its last
## change (lava and running terrain spells nearby postpone it), over REPAIR_DURATION.
const REPAIR_DELAY: float = 8.0
const REPAIR_DURATION: float = 4.0
const REPAIR_CHECK_INTERVAL: float = 1.0
## Height difference below which a vertex counts as repaired (metres).
const REPAIR_EPSILON: float = 0.01
## Lava and morphs this close (cells) to a changed area postpone its repair.
const REPAIR_BUSY_MARGIN: int = 6
## The map is watched in square tiles of this many cells, each repaired on its own.
const REPAIR_TILE: int = 8

var _unit_manager: UnitManager = null
var _commands: TribeCommands = null
var _nav: NavGrid = null
var _td: TerrainData = null
var _ctx: SpellContext = null
## The menu camera (null: everything counts as hidden).
var _camera: Camera3D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _center: Vector2i = Vector2i.ZERO
## The battle axis (unit vector on the ground, x/z), pointing from side 0 to side 1;
## each side's gate lies GATE_OFFSET cells out along its end of it.
var _axis: Vector2 = Vector2.RIGHT
var _axis_time: float = -AXIS_MIN_HOLD
var _squad_timers: PackedFloat32Array = PackedFloat32Array()
var _vehicle_timers: PackedFloat32Array = PackedFloat32Array()
var _shaman_timers: PackedFloat32Array = PackedFloat32Array()
var _reorder_timer: float = 0.0
var _spell_timer: float = SPELL_INTERVAL * 0.5
var _spell_side: int = 0
var _time: float = 0.0

## The map's heights as built — what every repair returns to.
var _original: PackedFloat32Array = PackedFloat32Array()
## Per repair tile (index tz * _tiles_per_side + tx): game time of its last change
## (-1 = as built), its running repair morph (untyped: freed when done) and that
## morph's rect (to tell our own deformations from a spell's).
var _tiles_per_side: int = 0
var _tile_last: PackedFloat32Array = PackedFloat32Array()
var _tile_morph: Array = []
var _tile_repair_rect: Array[Rect2i] = []
var _repair_timer: float = 0.0
## Counters for the diagnosis (tests/diag_menu_battle.gd).
var spawned_units: int = 0
var spells_cast: int = 0
var repairs_started: int = 0
var axis_changes: int = 0
## Reinforcements that appeared inside the picture anyway, and spawns skipped for
## want of a hidden spot (diagnosis; both should stay at or near 0).
var spawns_in_view: int = 0
var spawns_skipped: int = 0
## Per side: summed distance (cells) of its spawn spots from the centre, and their count.
var spawn_distance: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
var spawn_spots: PackedInt32Array = PackedInt32Array([0, 0])
## Longest spawn search so far, in microseconds (diagnosis: it runs on the frame).
var max_search_usec: int = 0


func setup(unit_manager: UnitManager, commands: TribeCommands, nav: NavGrid,
		ctx: SpellContext, camera: Camera3D = null) -> void:
	_unit_manager = unit_manager
	_camera = camera
	_commands = commands
	_nav = nav
	_td = nav.terrain
	_ctx = ctx
	_rng.randomize()
	_original = _td.heights.duplicate()
	_tiles_per_side = ceili(float(_td.size) / float(REPAIR_TILE))
	_tile_last.resize(_tiles_per_side * _tiles_per_side)
	_tile_last.fill(-1.0)
	_tile_morph.resize(_tile_last.size())
	_tile_repair_rect.resize(_tile_last.size())
	_center = TerrainData.center_cell(_td)
	_axis = _view_axis(0.0)
	_squad_timers.resize(SIDES)
	_vehicle_timers.resize(SIDES)
	_shaman_timers.resize(SIDES)
	for side in range(SIDES):
		# Staggered, so the two sides never spawn in the same tick.
		_squad_timers[side] = SQUAD_INTERVAL * (0.5 + 0.5 * float(side))
		_vehicle_timers[side] = VEHICLE_INTERVAL * (0.3 + 0.5 * float(side))
		_shaman_timers[side] = 0.0
		_spawn_start_army(side)
		_spawn_vehicle(side, _axis_cell(side, START_OFFSET + 8))
		_spawn_shaman(side)
	_order_all_idle()
	var events: Node = get_node_or_null("/root/Events")
	if events != null and not events.terrain_deformed.is_connected(_on_terrain_deformed):
		events.terrain_deformed.connect(_on_terrain_deformed)


## -1 for side 0, +1 for side 1 (their ends of the axis).
static func _side_sign(side: int) -> int:
	return -1 if side == 0 else 1


## The side's end of the axis (unit vector).
func _side_dir(side: int) -> Vector2:
	return _axis * float(_side_sign(side))


## The cell `dist` cells out from the centre on the side's end of the axis.
func _axis_cell(side: int, dist: float) -> Vector2i:
	var d: Vector2 = _side_dir(side) * dist
	return _center + Vector2i(roundi(d.x), roundi(d.y))


## Where the side's army gathers, and what the enemy marches at.
func _gate(side: int) -> Vector2i:
	return _axis_cell(side, GATE_OFFSET)


func _enter_tree() -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.world_muted = true


## Leaving the menu: sound back on, and GameState lets go of this battle's world
## (the next match sets its own; until then nothing may tick the old tribes).
func _exit_tree() -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.world_muted = false
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and game_state.terrain_data == _td:
		game_state.reset()


func _physics_process(delta: float) -> void:
	if _unit_manager == null:
		return
	_time += delta
	for side in range(SIDES):
		_squad_timers[side] -= delta
		if _squad_timers[side] <= 0.0:
			_squad_timers[side] = SQUAD_INTERVAL
			_spawn_squad(side)
		_vehicle_timers[side] -= delta
		if _vehicle_timers[side] <= 0.0:
			_vehicle_timers[side] = VEHICLE_INTERVAL
			var wish: Vector2i = _spawn_point(side)
			if wish.x >= 0:
				_spawn_vehicle(side, wish)
		_tick_shaman(side, delta)
	_reorder_timer -= delta
	if _reorder_timer <= 0.0:
		_reorder_timer = REORDER_INTERVAL
		_order_all_idle()
	_spell_timer -= delta
	if _spell_timer <= 0.0:
		_spell_timer = SPELL_INTERVAL
		_cast_random_spell(_spell_side)
		_spell_side = (_spell_side + 1) % SIDES
	_repair_timer -= delta
	if _repair_timer <= 0.0:
		_repair_timer = REPAIR_CHECK_INTERVAL
		_tick_repairs()


# --- Armies ---------------------------------------------------------------------------

## Living units of a side (crew included) and its vehicles among them.
func alive_count(side: int) -> int:
	var tribe: Tribe = GameState.get_tribe(side)
	if tribe == null:
		return 0
	var n: int = 0
	for u in tribe.units:
		if is_instance_valid(u) and u.state != Unit.State.DEAD:
			n += 1
	return n


func vehicle_count(side: int) -> int:
	var tribe: Tribe = GameState.get_tribe(side)
	if tribe == null:
		return 0
	var n: int = 0
	for u in tribe.units:
		if is_instance_valid(u) and u.state != Unit.State.DEAD and u is CrewedVehicle:
			n += 1
	return n


## How many of `want` may still come in for a side with `alive` units (pure).
static func room_for(alive: int, want: int, cap: int = MAX_UNITS) -> int:
	return clampi(cap - alive, 0, want)


func _random_foot_scene() -> PackedScene:
	var roll: float = _rng.randf()
	if roll < 0.5 * Balance.AI_STAG_WARRIOR_SHARE:
		return STAG_WARRIOR_SCENE
	if roll < 0.5:
		return WARRIOR_SCENE
	if roll < 0.8:
		return FIREWARRIOR_SCENE
	return PREACHER_SCENE


func _spawn_start_army(side: int) -> void:
	var anchor: Vector2i = _axis_cell(side, START_OFFSET)
	var spawned: int = 0
	for radius in range(0, 16):
		for cell in _ring(anchor, radius):
			if spawned >= START_UNITS:
				return
			if (cell.x + cell.y) % 2 != 0 or not _nav.is_cell_walkable(cell):
				continue
			if _spawn(_random_foot_scene(), side, cell) == null:
				return
			spawned += 1


func _spawn_squad(side: int) -> void:
	var count: int = room_for(alive_count(side), SQUAD_SIZE)
	if count <= 0:
		return
	var anchor: Vector2i = _spawn_point(side)
	if anchor.x < 0:
		return
	var squad: Array[Unit] = []
	for k in range(count):
		var cell: Vector2i = _walkable_near(anchor, k)
		if cell.x < 0:
			break
		var u: Unit = _spawn(_random_foot_scene(), side, cell)
		if u != null:
			squad.append(u)
			if not _hidden(u.position, 0.0):
				spawns_in_view += 1
	if not squad.is_empty():
		_commands.order_move(squad, _nav.cell_to_world(_gate((side + 1) % SIDES)), false, true)


## One vehicle of a random kind with a full technician crew aboard, if the side
## has room for it and its crew.
func _spawn_vehicle(side: int, wish: Vector2i) -> void:
	if vehicle_count(side) >= MAX_VEHICLES:
		return
	var scene: PackedScene = VEHICLE_SCENES[_rng.randi_range(0, VEHICLE_SCENES.size() - 1)]
	var cell: Vector2i = _walkable_near(wish, 0)
	if cell.x < 0:
		return
	# Vehicle and crew must fit under the cap together (max crew is at most 6).
	if room_for(alive_count(side), 7) < 7:
		return
	var vehicle: CrewedVehicle = _spawn(scene, side, cell) as CrewedVehicle
	if vehicle == null:
		return
	for i in range(vehicle.max_crew):
		var u: Unit = _unit_manager.spawn_unit(TECHNICIAN_SCENE, side, vehicle.position)
		if u == null:
			break
		spawned_units += 1
		u.order_crew(vehicle)
		vehicle.on_crew_boarded(u)


func _spawn(scene: PackedScene, side: int, cell: Vector2i) -> Unit:
	var u: Unit = _unit_manager.spawn_unit(scene, side, _nav.cell_to_world(cell))
	if u != null:
		spawned_units += 1
	return u


## Every idle unit (no crew aboard a vehicle, no shaman) attack-moves at the
## enemy gate; combat takes over on contact.
func _order_all_idle() -> void:
	for side in range(SIDES):
		var tribe: Tribe = GameState.get_tribe(side)
		if tribe == null:
			continue
		var idle: Array[Unit] = []
		for u in tribe.units:
			if not is_instance_valid(u) or u.state != Unit.State.IDLE:
				continue
			if u.unit_kind() == &"shaman":
				continue
			idle.append(u)
		if not idle.is_empty():
			var enemy_gate: Vector2i = _gate((side + 1) % SIDES)
			_commands.order_move(idle, _nav.cell_to_world(enemy_gate), false, true)


# --- Shamans and spells -----------------------------------------------------------------

func _spawn_shaman(side: int) -> void:
	var spot: Vector2i = _spawn_point(side)
	var cell: Vector2i = _walkable_near(spot, 0) if spot.x >= 0 else spot
	if cell.x >= 0:
		_spawn(SHAMAN_SCENE, side, cell)


func _tick_shaman(side: int, delta: float) -> void:
	var tribe: Tribe = GameState.get_tribe(side)
	if tribe == null or tribe.shaman_alive():
		_shaman_timers[side] = 0.0
		return
	_shaman_timers[side] += delta
	if _shaman_timers[side] >= SHAMAN_RESPAWN:
		_shaman_timers[side] = 0.0
		_spawn_shaman(side)


## The side's shaman casts a random spell at an enemy near the fighting (charge
## refilled first: this is a show, not a match).
func _cast_random_spell(side: int) -> void:
	var tribe: Tribe = GameState.get_tribe(side)
	if tribe == null or not tribe.shaman_alive() or tribe.shaman.state == Unit.State.CAST:
		return
	var target: Vector3 = _spell_target(side)
	if target == Vector3.INF:
		return
	for attempt in range(3):
		var spell_id: StringName = SPELLS[_rng.randi_range(0, SPELLS.size() - 1)]
		var spell: Spell = tribe.get_spell(spell_id)
		if spell == null:
			continue
		spell.charges = maxi(spell.charges, 1)
		if _commands.cast_spell(tribe, spell_id, target):
			spells_cast += 1
			return


## A random living enemy within the battle area; INF when there is none.
func _spell_target(side: int) -> Vector3:
	var enemy: Tribe = GameState.get_tribe((side + 1) % SIDES)
	if enemy == null or enemy.units.is_empty():
		return Vector3.INF
	var reach: float = float(GATE_OFFSET + 4) * TerrainData.CELL_SIZE
	var mid: Vector3 = _nav.cell_to_world(_center)
	for attempt in range(8):
		var u: Unit = enemy.units[_rng.randi_range(0, enemy.units.size() - 1)]
		if not is_instance_valid(u) or u.state == Unit.State.DEAD or u.flies:
			continue
		if Vector2(u.position.x - mid.x, u.position.z - mid.z).length() <= reach:
			return u.position
	return Vector3.INF


# --- Levelling the ground -----------------------------------------------------------

func _on_terrain_deformed(rect: Rect2i) -> void:
	for t in range(_tile_last.size()):
		if rect == _tile_repair_rect[t] and _repair_running(_tile_morph[t]):
			return   # our own repair moving the ground
	var tiles: Rect2i = _tiles_of(rect)
	for tz in range(tiles.position.y, tiles.end.y):
		for tx in range(tiles.position.x, tiles.end.x):
			_tile_last[tz * _tiles_per_side + tx] = _time


## The tile range (in tiles, end exclusive) a cell rect touches.
func _tiles_of(rect: Rect2i) -> Rect2i:
	var x0: int = clampi(floori(float(rect.position.x) / REPAIR_TILE), 0, _tiles_per_side - 1)
	var z0: int = clampi(floori(float(rect.position.y) / REPAIR_TILE), 0, _tiles_per_side - 1)
	var x1: int = clampi(floori(float(rect.end.x) / REPAIR_TILE), 0, _tiles_per_side - 1)
	var z1: int = clampi(floori(float(rect.end.y) / REPAIR_TILE), 0, _tiles_per_side - 1)
	return Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1)


## Tiles quiet for REPAIR_DELAY get a TerrainMorph back to the original heights;
## a tile is clean again once a check finds nothing left to level. Each tile on
## its own: a spell elsewhere never holds up the repair here.
func _tick_repairs() -> void:
	for t in range(_tile_last.size()):
		if _tile_last[t] < 0.0 or _repair_running(_tile_morph[t]):
			continue
		_tile_morph[t] = null
		if _time - _tile_last[t] < REPAIR_DELAY:
			continue
		@warning_ignore("integer_division")
		var rect: Rect2i = Rect2i((t % _tiles_per_side) * REPAIR_TILE,
			(t / _tiles_per_side) * REPAIR_TILE, REPAIR_TILE, REPAIR_TILE)
		if _area_busy(rect):
			continue
		var plan: Dictionary = repair_plan(_td, _original, rect)
		if (plan.indices as PackedInt32Array).is_empty():
			_tile_last[t] = -1.0
			continue
		var repair: TerrainMorph = TerrainMorph.new()
		repair.setup(_ctx, plan, REPAIR_DURATION)
		_unit_manager.register_projectile(repair)
		_tile_morph[t] = repair
		_tile_repair_rect[t] = plan.rect
		_tile_last[t] = _time   # checked again once it is done and quiet
		repairs_started += 1


## True while a repair morph still moves the ground. Untyped on purpose: the
## finished morph is freed by the UnitManager, and a freed instance must not be
## assigned to a typed variable.
static func _repair_running(morph) -> bool:
	return morph != null and is_instance_valid(morph) and not morph.done


## Tiles waiting for (or in) their repair (diagnosis).
func dirty_tiles() -> int:
	var n: int = 0
	for last in _tile_last:
		if last >= 0.0:
			n += 1
	return n


## True while lava or a spell's own terrain morph is still at work at the area.
func _area_busy(rect: Rect2i) -> bool:
	var zone: Rect2i = rect.grow(REPAIR_BUSY_MARGIN)
	for p in _unit_manager.projectiles:
		if not is_instance_valid(p) or p.done:
			continue
		if p is TerrainMorph:
			if not (p in _tile_morph) and zone.intersects((p as TerrainMorph)._rect):
				return true
		elif p is VolcanoZone or p is LavaSurge or p is LavaFlow:
			var pos: Vector3 = (p as Node3D).position
			var cell: Vector2i = Vector2i(int(floor(pos.x / TerrainData.CELL_SIZE)),
				int(floor(pos.z / TerrainData.CELL_SIZE)))
			if zone.has_point(cell):
				return true
	return false


## A TerrainMorph plan that returns every vertex of the cell rect `rect` whose
## height left `original` to it: {indices, targets, rect}. Empty when the area is
## as it was. Pure, so the suite checks it.
static func repair_plan(td: TerrainData, original: PackedFloat32Array, rect: Rect2i) -> Dictionary:
	var indices: PackedInt32Array = PackedInt32Array()
	var targets: PackedFloat32Array = PackedFloat32Array()
	var lo: Vector2i = Vector2i(td.verts, td.verts)
	var hi: Vector2i = Vector2i(-1, -1)
	var x0: int = clampi(rect.position.x, 0, td.verts - 1)
	var z0: int = clampi(rect.position.y, 0, td.verts - 1)
	var x1: int = clampi(rect.end.x, 0, td.verts - 1)
	var z1: int = clampi(rect.end.y, 0, td.verts - 1)
	if original.size() == td.heights.size():
		for vz in range(z0, z1 + 1):
			for vx in range(x0, x1 + 1):
				var idx: int = vz * td.verts + vx
				if absf(td.heights[idx] - original[idx]) <= REPAIR_EPSILON:
					continue
				indices.append(idx)
				targets.append(original[idx])
				lo = Vector2i(mini(lo.x, vx), mini(lo.y, vz))
				hi = Vector2i(maxi(hi.x, vx), maxi(hi.y, vz))
	var changed: Rect2i = Rect2i()
	if not indices.is_empty():
		# Cells around the changed vertices (a vertex touches the four cells around it).
		changed = Rect2i(maxi(lo.x - 1, 0), maxi(lo.y - 1, 0),
			hi.x - lo.x + 2, hi.y - lo.y + 2)
	return {"indices": indices, "targets": targets, "rect": changed}


## Number of map vertices off their original height (diagnosis).
func damaged_vertices() -> int:
	var n: int = 0
	for i in range(_original.size()):
		if absf(_td.heights[i] - _original[i]) > REPAIR_EPSILON:
			n += 1
	return n


# --- Out of the picture ----------------------------------------------------------

## A walkable cell on the side's half of the island, on the centre's island, that
## the camera does not see; nearest to the side's gate first. When the side has
## none left (the camera has turned on to look along the axis), the axis turns
## square to the view and the search runs again. (-1, -1): none even then (the
## spawn waits for its next turn).
func _spawn_point(side: int) -> Vector2i:
	var started: int = Time.get_ticks_usec()
	var cell: Vector2i = _search_spawn(side)
	if cell.x < 0 and _time - _axis_time >= AXIS_MIN_HOLD:
		_turn_axis()
		cell = _search_spawn(side)
	max_search_usec = maxi(max_search_usec, Time.get_ticks_usec() - started)
	if cell.x < 0:
		spawns_skipped += 1
	else:
		spawn_distance[side] += Vector2(cell - _center).length()
		spawn_spots[side] += 1
	return cell


## Mean distance (cells) of the side's spawn spots from the centre (diagnosis).
func mean_spawn_distance(side: int) -> float:
	return spawn_distance[side] / float(maxi(spawn_spots[side], 1))


func _search_spawn(side: int) -> Vector2i:
	var dir: Vector2 = _side_dir(side)
	var gate: Vector2 = Vector2(_gate(side))
	var island: int = _nav.island_at(_center)
	var max_radius: int = mini(SPAWN_MAX_RADIUS, int(_td.size * 0.5) - 2)
	var candidates: Array = []   # [distance to the gate, cell]
	var half: int = floori(SPAWN_HALF_ANGLE / SPAWN_ANGLE_STEP)
	for radius in range(SPAWN_MIN_RADIUS, max_radius + 1, SPAWN_RADIUS_STEP):
		for k in range(-half, half + 1):
			var d: Vector2 = dir.rotated(deg_to_rad(SPAWN_ANGLE_STEP * float(k))) * float(radius)
			var cell: Vector2i = _center + Vector2i(roundi(d.x), roundi(d.y))
			if not _nav.is_cell_walkable(cell) or _nav.island_at(cell) != island:
				continue
			candidates.append([Vector2(cell).distance_to(gate), cell])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for c in candidates:
		if _hidden(_nav.cell_to_world(c[1]), SPAWN_CHECK_REACH):
			return c[1]
	return Vector2i(-1, -1)


## True when the camera sees nothing within `reach` metres of `pos` (on the ground
## and up to SPAWN_CHECK_HEIGHT above it), with SPAWN_SCREEN_MARGIN to spare.
func _hidden(pos: Vector3, reach: float) -> bool:
	if _camera == null or not is_instance_valid(_camera) or not _camera.is_inside_tree():
		return true
	var screen: Rect2 = _camera.get_viewport().get_visible_rect().grow(SPAWN_SCREEN_MARGIN)
	var offsets: Array[Vector3] = [Vector3.ZERO]
	if reach > 0.0:
		offsets.append_array([Vector3(reach, 0.0, 0.0), Vector3(-reach, 0.0, 0.0),
			Vector3(0.0, 0.0, reach), Vector3(0.0, 0.0, -reach)])
	for off in offsets:
		for h in [0.0, SPAWN_CHECK_HEIGHT]:
			var p: Vector3 = pos + off + Vector3(0.0, h, 0.0)
			if _camera.is_position_behind(p):
				continue
			if screen.has_point(_camera.unproject_position(p)):
				return false
	return true


## The camera's right on the ground, turned by up to `jitter` degrees: an axis
## square to the view, so both ends have hidden ground near the camera.
func _view_axis(jitter: float) -> Vector2:
	if _camera == null or not is_instance_valid(_camera):
		return Vector2.RIGHT
	var right: Vector3 = _camera.global_transform.basis.x
	var axis: Vector2 = Vector2(right.x, right.z)
	if axis.length() < 0.01:
		return Vector2.RIGHT
	return axis.normalized().rotated(deg_to_rad(_rng.randf_range(-jitter, jitter)))


func _turn_axis() -> void:
	var axis: Vector2 = _view_axis(AXIS_JITTER)
	# Each side keeps the end nearer its old one, so the armies do not swap places.
	_axis = axis if axis.dot(_axis) >= 0.0 else -axis
	_axis_time = _time
	axis_changes += 1


# --- Cells ------------------------------------------------------------------------

## The `skip`-th walkable cell around `center` (ring search), or (-1, -1).
func _walkable_near(center: Vector2i, skip: int) -> Vector2i:
	var seen: int = 0
	for radius in range(0, 16):
		for cell in _ring(center, radius):
			if not _nav.is_cell_walkable(cell):
				continue
			if seen >= skip:
				return cell
			seen += 1
	return Vector2i(-1, -1)


static func _ring(center: Vector2i, radius: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if radius == 0:
		cells.append(center)
		return cells
	for d in range(-radius, radius + 1):
		cells.append(center + Vector2i(d, -radius))
		cells.append(center + Vector2i(d, radius))
	for d in range(-radius + 1, radius):
		cells.append(center + Vector2i(-radius, d))
		cells.append(center + Vector2i(radius, d))
	return cells
