class_name TotemWorld extends Node

## The rules of the volcano world (map "Vulkanwelt", user spec 2026-12-10).
##
## EVERY TRIBE has a Totem and a clock of its own. A follower sent into the totem
## is gone (after TOTEM_SACRIFICE_TIME inside; the sacrifice counts as he walks in,
## 2026-12-12), and the world is calm for that tribe for Balance.TOTEM_CALM_TIME
## (4 min, also the time it gets at the start). When the clock runs out without a
## sacrifice the UNREST begins: volcanoes break out around the tribe's settlement,
## slowly (one every TOTEM_UNREST_INTERVAL), and each one nearer than the last. The
## ring they stand on shrinks from TOTEM_UNREST_START_DISTANCE to
## TOTEM_UNREST_MIN_DISTANCE over TOTEM_UNREST_APPROACH_TIME of unrest. The next
## sacrifice ends it and winds the clock up again. The same rule for the player
## and for every AI tribe; an AI tribe sends a brave by itself (see _tick_ai_duty).
##
## THE MIDDLE of the map never rests, whatever the tribes do: every
## TOTEM_CENTER_INTERVAL_MIN..MAX a volcano breaks out somewhere on the ash plain,
## and TOTEM_CENTER_SMOOTH_DELAY later the plain is levelled again
## (TOTEM_CENTER_SMOOTH_DURATION), so the next one finds flat ground.
##
## The volcanoes are the spell's (VolcanoSpell.cone_targets + VolcanoZone): a
## permanent mountain, two lava waves, burnt ground. They belong to nobody
## (NEUTRAL_TRIBE). No eruption ever stands closer than TOTEM_SAFE_RADIUS to a
## totem: it has to stay reachable, or the unrest could never be ended.
##
## Own RNG, seeded by Main and saved with the match. Ticked on the physics clock;
## the headless tests call tick() themselves.

signal sacrificed(tribe_id: int)
signal unrest_started(tribe_id: int)
signal erupted(tribe_id: int, at: Vector3)   # tribe_id NEUTRAL_TRIBE = the middle

const NEUTRAL_TRIBE: int = -1
## How often an AI tribe looks whether its totem wants somebody (s).
const AI_DUTY_INTERVAL: float = 2.0
## Tries to find a spot on the ring before it is widened.
const SITE_TRIES: int = 16

## Tribes an AI plays: TotemWorld sends their sacrifice (Main fills it).
var ai_tribes: Array[int] = []

var tribes: Array[Tribe] = []
var unit_manager: UnitManager = null
var building_manager: BuildingManager = null
var tribe_commands: TribeCommands = null
var spell_context: SpellContext = null
var terrain_data: TerrainData = null
## Base anchor per tribe (cells): the settlement's centre while it has no building.
var anchors: Array[Vector2i] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

## Per tribe (index = tribe id).
var _calm_left: PackedFloat32Array = PackedFloat32Array()
var _unrest_time: PackedFloat32Array = PackedFloat32Array()
var _eruption_timer: PackedFloat32Array = PackedFloat32Array()
var _seen_sacrifices: PackedInt32Array = PackedInt32Array()
var _eruptions: PackedInt32Array = PackedInt32Array()

## The middle: time to the next eruption, and to the levelling after the last one
## (< 0 = nothing to level).
var _center_timer: float = 0.0
var _center_smooth_timer: float = -1.0
var _ai_duty_timer: float = 0.0


func setup(p_tribes: Array[Tribe], p_unit_manager: UnitManager,
		p_building_manager: BuildingManager, p_tribe_commands: TribeCommands,
		p_spell_context: SpellContext, p_anchors: Array[Vector2i], p_seed: int) -> void:
	tribes = p_tribes
	unit_manager = p_unit_manager
	building_manager = p_building_manager
	tribe_commands = p_tribe_commands
	spell_context = p_spell_context
	terrain_data = p_spell_context.terrain_data if p_spell_context != null else null
	anchors = p_anchors
	rng.seed = p_seed
	var n: int = tribes.size()
	_calm_left.resize(n)
	_unrest_time.resize(n)
	_eruption_timer.resize(n)
	_seen_sacrifices.resize(n)
	_eruptions.resize(n)
	for i in range(n):
		_calm_left[i] = Balance.TOTEM_CALM_TIME
		_unrest_time[i] = 0.0
		_eruption_timer[i] = 0.0
		_seen_sacrifices[i] = tribes[i].totem_sacrifices
		_eruptions[i] = 0
	_center_timer = Balance.TOTEM_CENTER_FIRST_DELAY
	_center_smooth_timer = -1.0


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if terrain_data == null or unit_manager == null:
		return
	for tribe in tribes:
		_tick_tribe(tribe, delta)
	_tick_center(delta)
	_ai_duty_timer -= delta
	if _ai_duty_timer <= 0.0:
		_ai_duty_timer = AI_DUTY_INTERVAL
		for id in ai_tribes:
			if id >= 0 and id < tribes.size():
				_tick_ai_duty(tribes[id])


# --- Queries (HUD, tests) --------------------------------------------------------------

## Seconds until the tribe's totem wants its next sacrifice; 0 during the unrest.
func calm_left(tribe_id: int) -> float:
	return _calm_left[tribe_id] if _valid(tribe_id) else 0.0


func is_unrest(tribe_id: int) -> bool:
	return _valid(tribe_id) and _calm_left[tribe_id] <= 0.0 and _counts(tribes[tribe_id])


## Seconds the unrest has lasted (0 while calm).
func unrest_time(tribe_id: int) -> float:
	return _unrest_time[tribe_id] if _valid(tribe_id) else 0.0


## Volcanoes this unrest has thrown up so far.
func eruption_count(tribe_id: int) -> int:
	return _eruptions[tribe_id] if _valid(tribe_id) else 0


## Seconds to the next eruption in the middle.
func center_time_left() -> float:
	return _center_timer


## How far from the settlement's centre the next volcano breaks out after
## `unrest_seconds` of unrest: nearer the longer it lasts.
static func eruption_distance(unrest_seconds: float) -> float:
	var t: float = clampf(unrest_seconds / Balance.TOTEM_UNREST_APPROACH_TIME, 0.0, 1.0)
	return lerpf(Balance.TOTEM_UNREST_START_DISTANCE, Balance.TOTEM_UNREST_MIN_DISTANCE, t)


func totem_of(tribe: Tribe) -> Totem:
	if tribe == null:
		return null
	for b in tribe.buildings:
		if is_instance_valid(b) and b is Totem and b.health > 0:
			return b as Totem
	return null


## The middle of the tribe's settlement (world x/z): the mean of its buildings
## (the totem itself does not count); without any, its base anchor.
func settlement_center(tribe: Tribe) -> Vector2:
	var sum: Vector2 = Vector2.ZERO
	var count: int = 0
	for b in tribe.buildings:
		if not is_instance_valid(b) or b.health <= 0 or b is Totem:
			continue
		var c: Vector3 = b.center_world()
		sum += Vector2(c.x, c.z)
		count += 1
	if count > 0:
		return sum / float(count)
	if tribe.id < anchors.size():
		return (Vector2(anchors[tribe.id]) + Vector2(0.5, 0.5)) * TerrainData.CELL_SIZE
	return MapGenerator.volcano_center(terrain_data)


# --- The tribes' clocks ----------------------------------------------------------------

func _valid(tribe_id: int) -> bool:
	return tribe_id >= 0 and tribe_id < _calm_left.size()


## A tribe that is out of the match has no clock any more.
func _counts(tribe: Tribe) -> bool:
	return tribe != null and not tribe.eliminated


func _tick_tribe(tribe: Tribe, delta: float) -> void:
	var id: int = tribe.id
	if not _valid(id) or not _counts(tribe):
		return
	if tribe.totem_sacrifices != _seen_sacrifices[id]:
		_seen_sacrifices[id] = tribe.totem_sacrifices
		_calm_left[id] = Balance.TOTEM_CALM_TIME
		_unrest_time[id] = 0.0
		_eruptions[id] = 0
		_update_mood(tribe)
		sacrificed.emit(id)
		return
	if _calm_left[id] > 0.0:
		_calm_left[id] = maxf(_calm_left[id] - delta, 0.0)
		if _calm_left[id] <= 0.0:
			_unrest_time[id] = 0.0
			_eruption_timer[id] = Balance.TOTEM_UNREST_FIRST_DELAY
			unrest_started.emit(id)
		_update_mood(tribe)
		return
	_unrest_time[id] += delta
	_eruption_timer[id] -= delta
	if _eruption_timer[id] <= 0.0:
		_eruption_timer[id] = Balance.TOTEM_UNREST_INTERVAL
		var site: Vector2 = unrest_site(tribe)
		if site.x >= 0.0 and erupt(site, id):
			_eruptions[id] += 1


func _update_mood(tribe: Tribe) -> void:
	var totem: Totem = totem_of(tribe)
	if totem == null:
		return
	var left: float = _calm_left[tribe.id]
	if left <= 0.0:
		totem.set_mood(Totem.Mood.ANGRY)
	elif left <= Balance.TOTEM_WARNING_TIME:
		totem.set_mood(Totem.Mood.WARNING)
	else:
		totem.set_mood(Totem.Mood.CALM)


## Where the tribe's next volcano breaks out: a random point on the ring around its
## settlement (eruption_distance), on dry land and clear of every totem. A ring with
## no such point (all sea, or the totem in the way) is widened step by step.
## (-1, -1) = nowhere at all.
func unrest_site(tribe: Tribe) -> Vector2:
	var centre: Vector2 = settlement_center(tribe)
	var dist: float = eruption_distance(_unrest_time[tribe.id])
	for widen in range(6):
		for i in range(SITE_TRIES):
			var angle: float = rng.randf() * TAU
			var p: Vector2 = centre + Vector2(cos(angle), sin(angle)) * dist
			if site_allowed(p):
				return p
		dist += VolcanoSpell.RADIUS
	return Vector2(-1.0, -1.0)


## Dry land inside the disc, and not within TOTEM_SAFE_RADIUS of any totem.
func site_allowed(p: Vector2) -> bool:
	if not terrain_data.has_ground(p.x, p.y):
		return false
	if terrain_data.get_height(p.x, p.y) <= TerrainData.SEA_LEVEL + 0.2:
		return false
	if building_manager != null:
		for b in building_manager.buildings:
			if not is_instance_valid(b) or b.health <= 0 or not (b is Totem):
				continue
			var c: Vector3 = b.center_world()
			if Vector2(c.x, c.z).distance_to(p) < Balance.TOTEM_SAFE_RADIUS:
				return false
	return true


## A volcano at `at` (world x/z), nobody's: the mountain grows, then the lava
## comes. False when the ground there cannot be raised (no cone).
func erupt(at: Vector2, for_tribe: int = NEUTRAL_TRIBE) -> bool:
	if spell_context == null or unit_manager == null:
		return false
	var plan: Dictionary = VolcanoSpell.cone_targets(terrain_data, at)
	if (plan.indices as PackedInt32Array).is_empty():
		return false
	var pos: Vector3 = Vector3(at.x, terrain_data.get_height(at.x, at.y), at.y)
	var morph: TerrainMorph = TerrainMorph.new()
	morph.setup(spell_context, plan, VolcanoSpell.DURATION)
	morph.sfx_id = &"volcano"
	unit_manager.register_projectile(morph)
	var zone: VolcanoZone = VolcanoZone.new()
	zone.setup(NEUTRAL_TRIBE, pos, unit_manager, terrain_data, building_manager)
	unit_manager.register_projectile(zone)
	erupted.emit(for_tribe, pos)
	return true


# --- The middle --------------------------------------------------------------------------

func _tick_center(delta: float) -> void:
	if _center_smooth_timer >= 0.0:
		_center_smooth_timer -= delta
		if _center_smooth_timer < 0.0:
			smooth_center()
	_center_timer -= delta
	if _center_timer > 0.0:
		return
	_center_timer = rng.randf_range(Balance.TOTEM_CENTER_INTERVAL_MIN,
		Balance.TOTEM_CENTER_INTERVAL_MAX)
	# Inside the plain by a cone's radius: the mountain never reaches past its edge,
	# so levelling the plain is all it takes to undo it.
	var reach: float = maxf(MapGenerator.volcano_center_radius(terrain_data)
		- VolcanoSpell.RADIUS - 1.0, 0.0)
	var centre: Vector2 = MapGenerator.volcano_center(terrain_data)
	for i in range(SITE_TRIES):
		var angle: float = rng.randf() * TAU
		var p: Vector2 = centre + Vector2(cos(angle), sin(angle)) * sqrt(rng.randf()) * reach
		if site_allowed(p) and erupt(p):
			_center_smooth_timer = Balance.TOTEM_CENTER_SMOOTH_DELAY
			return


## Levels the ash plain again: every vertex on it goes back to the plain's height
## over TOTEM_CENTER_SMOOTH_DURATION. Returns the number of vertices that move.
func smooth_center() -> int:
	if spell_context == null or unit_manager == null:
		return 0
	var plan: Dictionary = center_plan(terrain_data)
	var count: int = (plan.indices as PackedInt32Array).size()
	if count == 0:
		return 0
	var morph: TerrainMorph = TerrainMorph.new()
	morph.setup(spell_context, plan, Balance.TOTEM_CENTER_SMOOTH_DURATION)
	morph.sfx_id = &"flatten"
	unit_manager.register_projectile(morph)
	return count


## Height map of the levelled plain (TerrainMorph plan): every vertex within the
## plain's radius that is not at MapGenerator.VOLC_CENTER_HEIGHT already.
static func center_plan(td: TerrainData) -> Dictionary:
	var cs: float = TerrainData.CELL_SIZE
	var centre: Vector2 = MapGenerator.volcano_center(td)
	var radius: float = MapGenerator.volcano_center_radius(td)
	var level: float = MapGenerator.VOLC_CENTER_HEIGHT
	var indices: PackedInt32Array = PackedInt32Array()
	var targets: PackedFloat32Array = PackedFloat32Array()
	var min_v: Vector2i = Vector2i(td.verts, td.verts)
	var max_v: Vector2i = Vector2i(-1, -1)
	for vz in range(maxi(int(floor((centre.y - radius) / cs)), 0),
			mini(int(ceil((centre.y + radius) / cs)), td.verts - 1) + 1):
		for vx in range(maxi(int(floor((centre.x - radius) / cs)), 0),
				mini(int(ceil((centre.x + radius) / cs)), td.verts - 1) + 1):
			if Vector2(float(vx) * cs, float(vz) * cs).distance_to(centre) > radius:
				continue
			var idx: int = vz * td.verts + vx
			if absf(td.heights[idx] - level) < 0.01:
				continue
			indices.append(idx)
			targets.append(level)
			min_v = Vector2i(mini(min_v.x, vx), mini(min_v.y, vz))
			max_v = Vector2i(maxi(max_v.x, vx), maxi(max_v.y, vz))
	if indices.is_empty():
		return {"indices": indices, "targets": targets, "rect": Rect2i()}
	var cmin: Vector2i = Vector2i(clampi(min_v.x - 1, 0, td.size - 1), clampi(min_v.y - 1, 0, td.size - 1))
	var cmax: Vector2i = Vector2i(clampi(max_v.x, 0, td.size - 1), clampi(max_v.y, 0, td.size - 1))
	return {"indices": indices, "targets": targets, "rect": Rect2i(cmin, cmax - cmin + Vector2i.ONE)}


# --- The AI's sacrifice --------------------------------------------------------------------

## An AI tribe keeps its totem quiet like a careful player: once the clock is down
## to TOTEM_AI_LEAD (or the unrest is on) and nobody is on the way, the brave
## nearest to the totem is sent in. No brave at hand, no sacrifice: then the
## volcanoes come for the AI too. The one INSIDE (3:50, 2026-12-12) does not count
## as on the way: the next one queues behind him and walks in when he is done.
func _tick_ai_duty(tribe: Tribe) -> void:
	if not _counts(tribe) or tribe_commands == null:
		return
	if _calm_left[tribe.id] > Balance.TOTEM_AI_LEAD:
		return
	var totem: Totem = totem_of(tribe)
	if totem == null or not totem.is_usable() or not totem.incoming.is_empty():
		return
	var at: Vector3 = totem.center_world()
	var best: Brave = null
	var best_d: float = INF
	for u in tribe.units:
		if not is_instance_valid(u) or not (u is Brave) or u is Technician:
			continue
		if u.state == Unit.State.DEAD or not u.in_world or not u.can_take_orders():
			continue
		var d: float = u.position.distance_squared_to(at)
		# An idle brave first; a busy one only when nobody is idle.
		if u.state != Unit.State.IDLE:
			d += 1.0e6
		if d < best_d:
			best_d = d
			best = u as Brave
	if best != null:
		tribe_commands.order_train(totem, [best] as Array[Unit])


# --- Save game -----------------------------------------------------------------------------

func save_state() -> Dictionary:
	return {
		"calm_left": _calm_left.duplicate(),
		"unrest_time": _unrest_time.duplicate(),
		"eruption_timer": _eruption_timer.duplicate(),
		"seen_sacrifices": _seen_sacrifices.duplicate(),
		"eruptions": _eruptions.duplicate(),
		"center_timer": _center_timer,
		"center_smooth_timer": _center_smooth_timer,
		"anchors": anchors.duplicate(),
		"rng_seed": rng.seed,
		"rng_state": rng.state,
	}


## After setup(): the clocks of the saved match.
func load_state(d: Dictionary) -> void:
	var n: int = tribes.size()
	for key in ["calm_left", "unrest_time", "eruption_timer"]:
		var src = d.get(key, PackedFloat32Array())
		var dst: PackedFloat32Array = get("_" + key)
		for i in range(mini(n, src.size())):
			dst[i] = float(src[i])
		set("_" + key, dst)
	for key in ["seen_sacrifices", "eruptions"]:
		var src = d.get(key, PackedInt32Array())
		var dst: PackedInt32Array = get("_" + key)
		for i in range(mini(n, src.size())):
			dst[i] = int(src[i])
		set("_" + key, dst)
	_center_timer = float(d.get("center_timer", Balance.TOTEM_CENTER_FIRST_DELAY))
	_center_smooth_timer = float(d.get("center_smooth_timer", -1.0))
	if d.has("rng_seed"):
		rng.seed = int(d["rng_seed"])
	if d.has("rng_state"):
		rng.state = int(d["rng_state"])
	for tribe in tribes:
		if _valid(tribe.id):
			_update_mood(tribe)
