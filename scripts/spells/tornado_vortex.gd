class_name TornadoVortex extends Node3D

## The tornado entity: lives for `lifetime` seconds and drifts randomly. The
## twister is TRIBE-BLIND (like all terrain violence): buildings under the
## vortex — own ones included — take +1 destruction stage every
## STAGE_INTERVAL, and ANY unit in its path is whirled up to the tip
## (carried via Unit.throw_carrier), briefly dragged along and then flung
## away at high speed; they land with fall damage (1/2 brave life), tumble
## on with the fling's momentum and stand up once slow — water kills
## instantly (all of that is the normal THROWN/ROLL handling). Ticked via
## the UnitManager projectile list; on expiry any remaining riders are flung.

## Size/lifetime are per-instance so a variant (Supertornado) can be bigger:
## a plain tornado keeps the defaults, the Supertornado's main funnel is set
## larger via setup(). Defaults = the normal tornado.
var lifetime: float = Balance.TORNADO_LIFETIME
var radius: float = Balance.TORNADO_RADIUS   # pickup / building-hit radius
var top_height: float = 8.0                  # riders spiral up to the tip
## Spell id this funnel makes its noise under: one spell_<id> on appearance plus
## a spell_<id>_loop howl that follows it (phase 10b). Empty = silent, which is
## what the Supertornado's satellites use — its own roar covers them, and three
## howls at once would only muddy it.
var sfx_id: StringName = &"tornado"
## Funnel flare: how much wider the vortex is at the TIP than at the ground
## (user request). Everything follows this one number — the visible rings, the
## catch radius at altitude and the circle the riders whirl on — so the
## Supertornado's flare is automatically as much bigger as its funnel
## (radius 4.4 -> a 7.5 m mouth against the plain tornado's 3.7 m).
##
## 1.7, not the 2.0 it started at: both mouths read ~15 % too wide in play
## (user call after seeing them).
##
## It only ever WIDENS: at ground level the radius stays exactly `radius`, so
## the balance of what a twister sweeps up on foot is untouched, and above the
## tip the mouth width is held rather than falling off (a high-flying airship
## must not become immune — before this it was a plain cylinder).
const TOP_WIDEN: float = 1.7
## Movement profile: parks on the cast point first, then crawls off and
## accelerates over ACCEL_TIME up to MAX_SPEED.
const IDLE_TIME: float = 1.0
const ACCEL_TIME: float = 4.0
const MIN_SPEED: float = 0.4
const MAX_SPEED: float = 2.0
const REDIRECT_INTERVAL: float = 1.0
const STAGE_INTERVAL: float = Balance.TORNADO_STAGE_INTERVAL   # +1 stage per interval over a building
const LIFT_TIME: float = 0.9         # seconds to reach the tip
const CARRY_TIME: float = 0.6        # dragged along at the tip before release
const SPIN_SPEED: float = 7.0        # rider angular speed (rad/s)
const FLING_SPEED: float = 12.0      # horizontal release speed
const FLING_UP: float = 3.5
const FALL_DAMAGE: int = Balance.TORNADO_FALL_DAMAGE   # applied on landing
## Golems are too heavy to be whirled up; one that is not hardened takes this much a second while her
## hit circle touches the funnel's ground circle (user spec 2026-12-22), dealt every GOLEM_INTERVAL.
var golem_dps: float = Balance.TORNADO_GOLEM_DPS
const GOLEM_INTERVAL: float = 0.2
var _golem_timer: float = 0.0

# --- Siege engines (phase 7f) ------------------------------------------------------
## A catapult/fire ram too heavy to whirl up like a unit gets a survival window:
## once it has stood SIEGE_GRACE_TIME continuous seconds inside the influence
## radius the vortex CAPTURES it — from then on it rides along with the drifting
## funnel and rises over SIEGE_RISE_TIME up to the tip, where it bursts into
## SIEGE_WOOD_CHUNKS wood chunks (1 wood each). If the vortex ends before it
## reaches the tip it explodes in mid-air (chunks flung from the current height).
## Leaving the radius BEFORE capture only resets the grace timer (it never left
## the ground, so it cannot drop onto a building). Its crew is sucked up
## separately as normal units.
const SIEGE_GRACE_TIME: float = 1.0
const SIEGE_RISE_TIME: float = 2.0
const SIEGE_WOOD_CHUNKS: int = 2

var done: bool = false
var tribe_id: int = 0
var unit_manager: UnitManager = null
var terrain_data: TerrainData = null
var building_manager: BuildingManager = null

var _life: float = Balance.TORNADO_LIFETIME
var _drift: Vector3 = Vector3.ZERO
var _redirect: float = 0.0
## First building hit fires on contact, then every STAGE_INTERVAL.
var _stage_timer: float = 0.0
var _pickup_timer: float = 0.0
## Rider entries: {unit, time: float, angle: float}.
var _riders: Array = []
## The same for animals (user spec 2026-12-22: whirled like the units): {animal, time, angle}.
var _animal_riders: Array = []
## Per not-yet-captured siege engine: seconds continuously within the influence
## radius (the grace timer). Reset when it leaves before SIEGE_GRACE_TIME.
var _siege_timers: Dictionary = {}
## Captured siege engines riding the funnel: {unit, rise: float, angle: float}.
var _siege_riders: Array = []
## The visible funnel (built in _ready, so null outside the tree / in tests).
var _visual: TornadoVisual = null


func setup(p_tribe_id: int, at: Vector3, p_unit_manager: UnitManager,
		p_terrain_data: TerrainData, p_building_manager: BuildingManager,
		p_radius: float = Balance.TORNADO_RADIUS, p_top_height: float = 8.0,
		p_lifetime: float = Balance.TORNADO_LIFETIME) -> void:
	tribe_id = p_tribe_id
	position = at
	unit_manager = p_unit_manager
	terrain_data = p_terrain_data
	building_manager = p_building_manager
	radius = p_radius
	top_height = p_top_height
	lifetime = p_lifetime
	_life = lifetime
	# Spawn on the GROUND under the cast point, never at the target's altitude:
	# casting on a flying airship passes its high y, which would make the vortex
	# form up in the air on the hull and only drop later. Snapping to the terrain
	# here forms it where the ship's shadow is (right under it), so it destroys
	# the airship from the ground up.
	# Clamp the spawn to the map BEFORE the first drift tick. _tick_drift clamps
	# too, but only after IDLE_TIME — an out-of-bounds cast point would otherwise
	# sit still for a second and then jump to the border in one frame.
	var spawn_inside: Vector2 = TerrainData.clamp_into_world(
		terrain_data, position.x, position.z)
	position.x = spawn_inside.x
	position.z = spawn_inside.y
	if terrain_data != null:
		position.y = terrain_data.get_height(position.x, position.z)


## Funnel radius `h` metres above the base — the cone the visible rings draw.
## Clamped at both ends: never narrower than `radius` (ground level), never
## wider than the mouth (above the tip).
func radius_at_height(h: float) -> float:
	var t: float = clampf(h / maxf(top_height, 0.001), 0.0, 1.0)
	return lerpf(radius, radius * TOP_WIDEN, t)


## Flat XZ distance from the funnel axis.
func _axis_dist(at: Vector3) -> float:
	return Vector2(at.x - position.x, at.z - position.z).length()


## True while `at` lies inside the cone (flat distance within the funnel radius
## at that height). This is what makes the hit volume a FUNNEL instead of the
## cylinder it used to be.
func _inside_cone(at: Vector3) -> bool:
	return _axis_dist(at) <= radius_at_height(at.y - position.y)


func tick(delta: float) -> void:
	if done:
		return
	_life -= delta
	if _life <= 0.0:
		_release_all_riders()
		if _visual != null and is_instance_valid(_visual):
			_visual.dissipate()   # outlives this node by its fade-out
		done = true
		return
	_tick_drift(delta)
	_stage_timer -= delta
	if _stage_timer <= 0.0:
		_stage_timer = STAGE_INTERVAL
		_wreck_buildings()
	_pickup_timer -= delta
	if _pickup_timer <= 0.0:
		_pickup_timer = 0.2
		_pick_up_units()
		_shred_trees_and_scatter_piles()
	_golem_timer -= delta
	while _golem_timer <= 0.0:
		_golem_timer += GOLEM_INTERVAL
		_batter_golems()
	_tick_riders(delta)
	_tick_animal_riders(delta)
	_affect_siege_engines(delta)
	_affect_airships()


## `_drift` is a unit DIRECTION; the actual speed ramps with age: 1 s parked
## on the cast point, then crawling off and accelerating toward MAX_SPEED.
func _tick_drift(delta: float) -> void:
	var age: float = lifetime - _life
	if age < IDLE_TIME:
		return
	_redirect -= delta
	if _redirect <= 0.0:
		_redirect = REDIRECT_INTERVAL + randf() * 0.6
		var angle: float = randf() * TAU
		_drift = Vector3(cos(angle), 0.0, sin(angle))
	var speed: float = lerpf(MIN_SPEED, MAX_SPEED,
		clampf((age - IDLE_TIME) / ACCEL_TIME, 0.0, 1.0))
	position += _drift * speed * delta
	var inside: Vector2 = TerrainData.clamp_into_world(
		terrain_data, position.x, position.z)
	position.x = inside.x
	position.z = inside.y
	if terrain_data != null:
		position.y = terrain_data.get_height(position.x, position.z)


## Buildings whose (slightly grown) footprint contains the vortex take one
## destruction stage per interval — tribe-blind, own buildings included.
func _wreck_buildings() -> void:
	if building_manager == null:
		return
	var cell: Vector2i = Vector2i(
		int(floor(position.x / TerrainData.CELL_SIZE)),
		int(floor(position.z / TerrainData.CELL_SIZE)))
	for b in building_manager.buildings.duplicate():
		if not is_instance_valid(b) or b.health <= 0:
			continue
		if b.footprint_rect().grow(1).has_point(cell):
			b.apply_destruction_stages(1)


## Trees and wood piles caught by the twister are WHIRLED UP like units: each
## becomes a flying TornadoDebris chunk (a tree's model turns into a wood pile as
## it lifts) that spirals up, is flung out and slides to rest as a pile — a
## sapling (no wood) vanishes on impact instead. Phase 7d / 7d-fix.
func _shred_trees_and_scatter_piles() -> void:
	if unit_manager == null:
		return
	var tm: TreeManager = unit_manager.tree_manager
	var wpm: WoodPileManager = unit_manager.wood_pile_manager
	if tm != null:
		for d in tm.uproot_in_radius(position, radius):
			_spawn_debris(d["position"], d["wood"])
	if wpm != null:
		for pile in wpm.piles_in_radius(position, radius):
			var amount: int = pile.amount
			var boards: int = pile.boards
			var at: Vector3 = pile.position
			wpm.remove_pile(pile)
			_spawn_debris(at, amount, false, boards)


## Launches one flying wood chunk from `at` carrying `wood` (0 = a sapling that
## vanishes on landing). With `fling_now` the chunk is flung straight from `at`
## instead of spiralling up the funnel first (mid-air siege explosion).
func _spawn_debris(at: Vector3, wood: int, fling_now: bool = false,
		boards: int = 0) -> void:
	if unit_manager == null:
		return
	var debris: TornadoDebris = TornadoDebris.new()
	debris.setup(at, wood, terrain_data, unit_manager.wood_pile_manager, self,
		randf() * TAU, top_height, radius * 0.9, fling_now)
	debris.set_boards(boards)   # boards fly with the pile (Paket 2)
	# Wood rides the flaring wall too (same cone as the riders).
	debris.spiral_r1 = radius_at_height(top_height) * 0.9
	unit_manager.register_projectile(debris)


## Whirls up ANY unit in the pickup radius (not already airborne) — the
## twister doesn't care whose followers stand in its way. The fall damage
## for the later landing is set at capture.
func _pick_up_units() -> void:
	if unit_manager == null:
		return
	# Query the widest slice (the mouth), then keep what is inside the CONE at
	# its own height: on the ground that is exactly the old radius, higher up
	# the funnel grabs as wide as it looks (user request).
	for u in unit_manager.get_units_in_radius(position, radius_at_height(top_height)):
		if u.state == Unit.State.DEAD or u.state == Unit.State.THROWN:
			continue
		if not _inside_cone(u.position):
			continue
		# `force`: the twister is the only thing besides death that tears a
		# casting shaman out of her incantation (phase 10c, user spec).
		u.note_harm(self)   # kill statistics: a deadly fall counts for the caster
		u.throw_airborne(Vector3.ZERO, FALL_DAMAGE, true)
		if u.state != Unit.State.THROWN:
			continue   # could not be thrown (e.g. died)
		u.throw_carrier = self
		_riders.append({"unit": u, "time": 0.0, "angle": randf() * TAU})
	_pick_up_animals()


## Damage to the golems the funnel touches (golem_dps) — tribe-blind like the rest of it.
func _batter_golems() -> void:
	if unit_manager == null:
		return
	for u in unit_manager.vehicles.duplicate():
		if not is_instance_valid(u) or not (u is Golem) or u.state == Unit.State.DEAD \
				or (u as Golem).is_hardened() or UnitManager.body_dist(position, u) > radius:
			continue
		u.note_harm(self)   # kill statistics: counts for the caster
		u.take_damage(int(round(golem_dps * GOLEM_INTERVAL)))


## Animals in the funnel ride it like the units (user spec 2026-12-22; before, it flung them
## out at once): up the wall to the tip, dragged along, flung out, FALL_DAMAGE on landing.
func _pick_up_animals() -> void:
	for a in AnimalHarm.near(position, radius_at_height(top_height)):
		if a.state == Animal.State.FLY or not _inside_cone(a.position):
			continue
		if AnimalHarm.carry(a, self, FALL_DAMAGE):
			_animal_riders.append({"animal": a, "time": 0.0, "angle": randf() * TAU})


func _tick_animal_riders(delta: float) -> void:
	if _animal_riders.is_empty():
		return
	var kept: Array = []
	for r in _animal_riders:
		var a: Animal = r.animal
		if a.state != Animal.State.FLY or a.carrier != self:
			continue
		r.time += delta
		r.angle += SPIN_SPEED * delta
		AnimalHarm.carry_to(a, _rider_spot(r.time, r.angle),
			Vector3(cos(r.angle + PI * 0.5), 0.0, sin(r.angle + PI * 0.5)))
		if r.time >= LIFT_TIME + CARRY_TIME:
			_fling_animal(a, r.angle)
		else:
			kept.append(r)
	_animal_riders = kept


func _fling_animal(a: Animal, angle: float) -> void:
	AnimalHarm.fling_from_carry(a, Vector3(cos(angle), 0.0, sin(angle)) * FLING_SPEED
		+ Vector3.UP * FLING_UP)


## Where a rider is `time` seconds after it was caught, at `angle` around the axis. Riders
## whirl on the funnel wall, so their circle WIDENS with the cone (user request) — it used
## to pinch to half a metre at the tip, which read as a spike rather than a twister.
func _rider_spot(time: float, angle: float) -> Vector3:
	var lift: float = clampf(time / LIFT_TIME, 0.0, 1.0)
	var spiral_r: float = radius_at_height(lift * top_height) * 0.8
	return Vector3(position.x + cos(angle) * spiral_r, position.y + lift * top_height,
		position.z + sin(angle) * spiral_r)


## Riders spiral up to the tip, ride along briefly, then get flung outward.
func _tick_riders(delta: float) -> void:
	if _riders.is_empty():
		return
	var kept: Array = []
	for r in _riders:
		var u = r.unit
		if u == null or not is_instance_valid(u) or u.state != Unit.State.THROWN \
				or u.throw_carrier != self:
			continue
		r.time += delta
		r.angle += SPIN_SPEED * delta
		u.position = _rider_spot(r.time, r.angle)
		u._sync_soa_pos()
		u.facing = Vector3(cos(r.angle + PI * 0.5), 0.0, sin(r.angle + PI * 0.5))
		if r.time >= LIFT_TIME + CARRY_TIME:
			_fling(u, r.angle)
		else:
			kept.append(r)
	_riders = kept


## Ground vehicles get a grace window before being torn up: a vehicle that has
## stood SIEGE_GRACE_TIME continuous seconds inside the influence radius is
## CAPTURED and starts riding the funnel (see _tick_siege_riders); one that
## drifts out before that only loses its grace timer — it never left the ground,
## so it cannot drop onto a building. Runs every tick with the real delta so the
## timing is exact. Airships are NOT lifted — contact kills them instantly.
func _affect_siege_engines(delta: float) -> void:
	if unit_manager == null:
		return
	_tick_siege_riders(delta)
	var near_now: Dictionary = {}
	for u in unit_manager.get_units_in_radius(position, radius_at_height(top_height)):
		if not (u is CrewedVehicle) or u is Airship or u.state == Unit.State.DEAD:
			continue
		if not _inside_cone(u.position):
			continue   # ground vehicles sit at h=0, so this is the plain radius
		if _is_siege_rider(u):
			continue   # already captured and rising
		near_now[u] = true
		var t: float = float(_siege_timers.get(u, 0.0)) + delta
		_siege_timers[u] = t
		if t >= SIEGE_GRACE_TIME:
			_capture_siege(u as CrewedVehicle)
			_siege_timers.erase(u)
	# Vehicles that left the radius before capture reset their grace timer.
	for engine in _siege_timers.keys():
		if not near_now.has(engine):
			_siege_timers.erase(engine)


func _is_siege_rider(u) -> bool:
	for r in _siege_riders:
		if r.unit == u:
			return true
	return false


## Captures a vehicle into the funnel: from now the vortex drives its position.
func _capture_siege(engine: CrewedVehicle) -> void:
	if not is_instance_valid(engine):
		return
	engine.tornado_capture()
	_siege_riders.append({"unit": engine, "rise": 0.0, "angle": randf() * TAU})


## Captured vehicles spiral around the (drifting) funnel centre and rise to the
## tip over SIEGE_RISE_TIME, then burst. Mirrors _tick_riders but for vehicles,
## which cannot use the normal THROWN rider path.
func _tick_siege_riders(delta: float) -> void:
	if _siege_riders.is_empty():
		return
	var kept: Array = []
	for r in _siege_riders:
		var u = r.unit
		if u == null or not is_instance_valid(u) or u.state == Unit.State.DEAD:
			continue
		r.rise += delta
		r.angle += SPIN_SPEED * delta
		var f: float = clampf(r.rise / SIEGE_RISE_TIME, 0.0, 1.0)
		var spiral_r: float = radius_at_height(f * top_height) * 0.6   # follows the cone
		u.position = Vector3(
			position.x + cos(r.angle) * spiral_r,
			position.y + f * top_height,
			position.z + sin(r.angle) * spiral_r)
		u._sync_soa_pos()
		if r.rise >= SIEGE_RISE_TIME:
			_burst_siege(u as CrewedVehicle)   # reached the tip
		else:
			kept.append(r)
	_siege_riders = kept


## Airship contact (shadow within the funnel): no lift phase — the vortex
## tears the ship apart INSTANTLY (user spec); the explosion hurls the
## passengers down and two wood chunks scatter like any whirled-up wood.
func _affect_airships() -> void:
	if unit_manager == null:
		return
	# Airships cruise at 10 m — right at (or above) the funnel mouth, so they
	# are caught on the FLARED radius, not the narrow ground one.
	for u in unit_manager.get_units_in_radius(position, radius_at_height(top_height)):
		if not (u is Airship) or u.state == Unit.State.DEAD:
			continue
		if not _inside_cone(u.position):
			continue
		var at: Vector3 = Vector3(u.position.x, position.y, u.position.z)
		(u as Airship).explode()
		for i in range(SIEGE_WOOD_CHUNKS):
			_spawn_debris(at, 1)


## Bursts a captured vehicle at the tip: it releases its crew and is destroyed,
## and two 1-wood chunks are whirled up from its spot (they fling/settle like any
## tornado wood debris).
func _burst_siege(engine: CrewedVehicle) -> void:
	if not is_instance_valid(engine):
		return
	var at: Vector3 = engine.position
	engine.burst_into_wood()
	for i in range(SIEGE_WOOD_CHUNKS):
		_spawn_debris(at, 1)


## Explodes a captured vehicle in MID-AIR: the vortex ended before it reached the
## tip, so the two wood chunks are flung straight from its current height instead
## of spiralling up first.
func _explode_siege_in_air(engine: CrewedVehicle) -> void:
	if not is_instance_valid(engine):
		return
	var at: Vector3 = engine.position
	engine.burst_into_wood()
	for i in range(SIEGE_WOOD_CHUNKS):
		_spawn_debris(at, 1, true)


func _fling(u: Unit, angle: float) -> void:
	var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
	u.fling_from_carry(out * FLING_SPEED + Vector3.UP * FLING_UP)


func _release_all_riders() -> void:
	for r in _riders:
		var u = r.unit
		if u != null and is_instance_valid(u) and u.state == Unit.State.THROWN \
				and u.throw_carrier == self:
			_fling(u, r.angle)
	_riders.clear()
	for r in _animal_riders:
		var a: Animal = r.animal
		if a.state == Animal.State.FLY and a.carrier == self:
			_fling_animal(a, r.angle)
	_animal_riders.clear()
	# Captured siege engines that never reached the tip explode where they are.
	for r in _siege_riders:
		var e = r.unit
		if e != null and is_instance_valid(e) and e.state != Unit.State.DEAD:
			_explode_siege_in_air(e as CrewedVehicle)
	_siege_riders.clear()


func _ready() -> void:
	if sfx_id != &"":
		SpellAudio.play_effect(self, sfx_id, global_position)
		# The howl follows the funnel and is released automatically once this
		# node is freed (AudioManager._process).
		SpellAudio.start_loop(self, SpellAudio.effect_name(sfx_id, &"_loop"))
	# The funnel itself (in-tree only): narrow where it touches down, flared at
	# the mouth — and the mouth is exactly the radius the effect uses up there
	# (TOP_WIDEN). See TornadoVisual for the look and its readability rules.
	_visual = TornadoVisual.new()
	_visual.setup(radius, top_height, global_position)
	add_child(_visual)
