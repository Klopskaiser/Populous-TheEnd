class_name CrossbowFlak extends CrewedVehicle

## Bolzenwerfer (named "Armbrust-Flak" until 2026-12-11; test unit, user spec
## 2026-12-11): a rapid-fire crossbow on wheels with a crew of up to 4 (1 drives,
## 2 fire). Slower than a brave (FLAK_SPEED 3.5).
##
## - Two modes: PACKED (drives at brave speed, cannot fire) and DEPLOYED (set
##   down, fires, turns almost instantly). Switching takes FLAK_DEPLOY_TIME /
##   FLAK_PACK_TIME and happens on its own: a move order packs it up first, a
##   target in range sets it down.
## - Fires FlakBolts (150/min) that pierce up to 6 units on their way, fly to the
##   range limit and land in the ground (FlakBolt). Leads moving targets like the
##   catapult. Friendly fire like the catapult.
## - Magazine of FLAK_MAGAZINE (20) bolts; empty -> reload_time(): FLAK_RELOAD_TIME
##   with a full crew of 4, twice that with 2, linear in between. The same time
##   without a shot (driving or standing) refills it as well. The fire rate does
##   not depend on the crew.
## - Auto targets (2026-12-11): enemy units within FLAK_AGGRO_RADIUS (16 m),
##   otherwise enemy buildings there; units always take priority (a building
##   is dropped for a unit). Auto unit targets are chased only within aggro.
## - Range 14 m, bolts fly as far. Driving up to a target it closes in to
##   FLAK_CLOSE_IN_RANGE (12 m) before setting down, so a target at the edge of
##   the range does not make it pack and deploy over and over (like the golem's
##   crab walk, which crawls until the target is well within reach).
## - An attack order on an enemy GROUND vehicle goes to its crew, one member
##   after the other until the vehicle is empty; airships (hull and deck crew)
##   are out of reach (2026-12-11).
## - Line of fire (2026-12-11): it fires only when a bolt would actually reach
##   the target (FlakBolt.line_reaches: no terrain wall, at most half a building
##   in between); otherwise it moves up instead. Auto targets with a clear line
##   are preferred.
## - Technicians aboard: the first one like on the fire ram (speed bonus,
##   fire/panic/convert resistance), every further one -20 % reload time and
##   +15 % fire rate (2026-12-11).

enum Mode {PACKED, DEPLOYING, DEPLOYED, PACKING}

const MAX_CREW: int = Balance.FLAK_MAX_CREW
const MIN_MOVE_CREW: int = Balance.FLAK_MIN_MOVE_CREW
const MIN_FIRE_CREW: int = Balance.FLAK_MIN_FIRE_CREW
const FIRE_RANGE: float = Balance.FLAK_FIRE_RANGE
const CLOSE_IN_RANGE: float = Balance.FLAK_CLOSE_IN_RANGE
const MIN_RANGE: float = Balance.FLAK_MIN_RANGE
const MAGAZINE: int = Balance.FLAK_MAGAZINE
const SHOT_INTERVAL: float = Balance.FLAK_SHOT_INTERVAL
const AIM_TOLERANCE: float = Balance.FLAK_AIM_TOLERANCE
## The muzzle sits this far ahead of the axle centre.
const MUZZLE_OFFSET: float = 1.0
## Line-of-fire checks are reused this long for the same target (seconds).
const LINE_CHECK_INTERVAL: float = 0.2
## At most this many candidates get a line check per target scan.
const LINE_CHECK_MAX_CANDIDATES: int = 8
## Blocked building target: close in to this distance of the footprint centre.
const BLOCKED_BUILDING_APPROACH: float = 4.0
## Recoil of the crossbow (visual only, placeholder model).
const RECOIL_TIME: float = 0.12
## Steam engine of the model (visual only): flywheel speed in rad/s while it
## idles, drives and fires, and how fast it changes.
const ENGINE_IDLE: float = 2.5
const ENGINE_DRIVE: float = 9.0
const ENGINE_FIRE: float = 14.0
const ENGINE_ACCEL: float = 18.0
const ENGINE_SLOWDOWN: float = 5.0
## The engine keeps its firing speed this long after the string is cocked, so
## it does not drop to idle between two shots that come a little apart.
const ENGINE_FIRE_HOLD: float = 0.8
## One steam puff per this many radians of the flywheel.
const PUFF_ANGLE: float = TAU
const PUFF_COUNT: int = 6
const PUFF_LIFE: float = 1.3
## The bolt stack of the magazine follows the ammunition at this rate (1/s).
const FILL_RATE: float = 2.5

var mode: int = Mode.PACKED
## Seconds left of the running deploy/pack.
var _mode_timer: float = 0.0
var ammo: int = MAGAZINE
## > 0 while an EMPTY magazine is being reloaded.
var _reload_left: float = 0.0
## Seconds since the last shot (refill after reload_time()).
var _since_shot: float = 0.0
var _shot_cooldown: float = 0.0
## Frame heading, slewed toward `facing` (fast when deployed).
var _heading: Vector3 = Vector3.ZERO
## Lead tracking (same scheme as SiegeEngine).
var _track_unit: Unit = null
var _track_pos: Vector3 = Vector3.ZERO
var _track_vel: Vector3 = Vector3.ZERO
var _track_time: float = 0.0
## The enemy ground vehicle an attack order was given on: its crew is shot one
## member after the other (only while the current target is still ORDERED).
var _ordered_vehicle: CrewedVehicle = null
## Driving up to the current target: it stops only at CLOSE_IN_RANGE (see
## _attack_reach). Cleared once it stands in reach and fires.
var _closing_in: bool = false
## Cached line-of-fire result (see _line_clear).
var _line_ok: bool = true
var _line_key: int = 0
var _line_timer: float = 0.0
## Visual parts.
var _bow: Node3D = null
var _legs: Array[Node3D] = []
var _recoil: float = RECOIL_TIME
## Moving parts of the real model (null with the placeholder).
var _rig: FlakRig = null
## Seconds since the last shot and the length of its cocking cycle (the cocking
## wheel turns once per shot).
var _cycle_time: float = 1000.0
var _cycle_len: float = SHOT_INTERVAL
var _engine_angle: float = 0.0
var _engine_speed: float = 0.0
var _puff_due: float = 0.0
var _shown_fill: float = 1.0
var _visual_last_pos: Vector3 = Vector3.ZERO
var _puffs: Array[MeshInstance3D] = []
var _puff_age: PackedFloat32Array = PackedFloat32Array()
var _puff_next: int = 0


func _init() -> void:
	super()
	speed = Balance.FLAK_SPEED
	base_speed = Balance.FLAK_SPEED
	max_crew = MAX_CREW
	min_move_crew = MIN_MOVE_CREW
	min_fire_crew = MIN_FIRE_CREW
	vehicle_separation = Balance.FLAK_SEPARATION


## Destroyed on the ground it explodes like the fire ram, with the same death blast
## (CrewedVehicle._death_blast, Balance.FIRERAM_DEATH_BLAST_*): the lethal fire hit
## blows it up at once instead of letting it burn down (user spec 2026-12-11).
func explodes_on_destruction() -> bool:
	return true


func unit_kind() -> StringName:
	return &"flak"


func aggro_radius() -> float:
	return Balance.FLAK_AGGRO_RADIUS


func build_wood() -> int:
	return Balance.FLAK_WOOD


func fire_range() -> float:
	return FIRE_RANGE


func _model_heading() -> Vector3:
	return facing if _heading == Vector3.ZERO else _heading


## FLAK_RELOAD_TIME with the full crew of 4; with the 2 needed to fire it takes
## FLAK_RELOAD_MULT_MIN_CREW times as long, linear in between (fewer than 2 count
## as 2). Every technician after the first cuts it by another 20 % (additive).
func reload_time() -> float:
	var extra: int = maxi(technician_crew_count() - 1, 0)
	return Balance.FLAK_RELOAD_TIME * crew_reload_factor(active_crew_count()) \
		* maxf(1.0 - Balance.FLAK_TECH_RELOAD_CUT_PER_EXTRA * float(extra), 0.2)


## Reload factor for `crew` serving: FLAK_RELOAD_MULT_MIN_CREW at MIN_FIRE_CREW,
## 1.0 at MAX_CREW, linear in between. Pure and static (testable).
static func crew_reload_factor(crew: int) -> float:
	var t: float = clampf(float(crew - MIN_FIRE_CREW) / float(MAX_CREW - MIN_FIRE_CREW), 0.0, 1.0)
	return lerpf(Balance.FLAK_RELOAD_MULT_MIN_CREW, 1.0, t)


## Every technician after the first raises the fire rate by 15 % (additive).
func shot_interval() -> float:
	return SHOT_INTERVAL / _tech_rate_multiplier(0.0, Balance.FLAK_TECH_FIRERATE_PER_EXTRA)


func deploy_time() -> float:
	return Balance.FLAK_DEPLOY_TIME


func pack_time() -> float:
	return Balance.FLAK_PACK_TIME


## The first technician gets the fire ram's resistances (only the technicians
## themselves, as on the ram).
func crew_aura_for(member) -> Vector2i:
	if member == null or member.unit_kind() != &"technician":
		return Vector2i.ZERO
	return Vector2i(Unit.BUFF_FIRE_RESIST | Unit.BUFF_PANIC_RESIST
		| Unit.BUFF_CONVERT_RESIST, 0)


func is_reloading() -> bool:
	return _reload_left > 0.0


# --- Ticking -------------------------------------------------------------------------

func tick(delta: float) -> void:
	_tick_mode(delta)
	_tick_magazine(delta)
	_slew_heading(delta)
	super.tick(delta)


func _tick_mode(delta: float) -> void:
	if mode != Mode.DEPLOYING and mode != Mode.PACKING:
		return
	_mode_timer -= delta
	if _mode_timer > 0.0:
		return
	mode = Mode.DEPLOYED if mode == Mode.DEPLOYING else Mode.PACKED
	_mode_timer = 0.0


func _tick_magazine(delta: float) -> void:
	_since_shot += delta
	_shot_cooldown = maxf(_shot_cooldown - delta, 0.0)
	_line_timer -= delta
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_reload_left = 0.0
			ammo = MAGAZINE
			_play_reload_sound(&"flak_reload_done")
	elif ammo < MAGAZINE and _since_shot >= reload_time():
		ammo = MAGAZINE   # a pause (driving or standing) refills the magazine


## Rotates the frame toward `facing`: almost instantly when deployed, at the
## usual vehicle rate while packed.
func _slew_heading(delta: float) -> void:
	var target: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if target.length_squared() < 0.000001:
		return
	target = target.normalized()
	if _heading == Vector3.ZERO:
		_heading = target
		return
	var rate: float = Balance.FLAK_TURN_RATE_DEPLOYED if mode == Mode.DEPLOYED \
		else Balance.FLAK_TURN_RATE
	var cur: float = atan2(_heading.x, _heading.z)
	var want: float = atan2(target.x, target.z)
	var diff: float = wrapf(want - cur, -PI, PI)
	var step: float = rate * delta
	if absf(diff) <= step:
		_heading = target
	else:
		var a: float = cur + signf(diff) * step
		_heading = Vector3(sin(a), 0.0, cos(a))


func _aimed_at(point: Vector3) -> bool:
	var to: Vector3 = Vector3(point.x - position.x, 0.0, point.z - position.z)
	if to.length_squared() < 0.000001:
		return true
	var head: Vector3 = _model_heading()
	return absf(wrapf(atan2(to.x, to.z) - atan2(head.x, head.z), -PI, PI)) <= AIM_TOLERANCE


## True when the flak may drive now; otherwise starts packing up (a deploy in
## progress reverses and takes only the time already spent setting down).
func _ready_to_drive() -> bool:
	match mode:
		Mode.PACKED:
			return true
		Mode.DEPLOYED:
			mode = Mode.PACKING
			_mode_timer = pack_time()
		Mode.DEPLOYING:
			mode = Mode.PACKING
			_mode_timer = maxf(deploy_time() - _mode_timer, 0.0)
	return false


## True when the flak may fire now; otherwise starts setting down.
func _ready_to_fire() -> bool:
	match mode:
		Mode.DEPLOYED:
			return true
		Mode.PACKED:
			mode = Mode.DEPLOYING
			_mode_timer = deploy_time()
		Mode.PACKING:
			mode = Mode.DEPLOYING
			_mode_timer = maxf(pack_time() - _mode_timer, 0.0)
	return false


func _tick_move(delta: float) -> void:
	if not _ready_to_drive():
		return   # packing up first; the route waits
	super._tick_move(delta)


func _approach(dest: Vector3, delta: float) -> bool:
	if not _ready_to_drive():
		return true
	return super._approach(dest, delta)


## Pushed aside by a marching big body only while packed (it stands on its legs).
func _tick_yield(delta: float) -> void:
	if mode != Mode.PACKED:
		return
	super._tick_yield(delta)


# --- Targeting -----------------------------------------------------------------------

## Explicit attack order. On an enemy ground vehicle the flak cannot hit the
## machine itself: it takes the nearest crew member and keeps going through the
## crew (_focus_next_crew). Airships and anyone aboard them are out of reach.
func order_attack(enemy: Unit) -> void:
	attack_building = null
	_ordered_vehicle = null
	if enemy == null or not is_instance_valid(enemy):
		return
	if enemy is Airship or enemy.rides_airborne():
		return
	if enemy is CrewedVehicle:
		var v: CrewedVehicle = enemy as CrewedVehicle
		if v.crew_rides_on_deck() or v.tribe_id == tribe_id:
			return
		var m: Unit = v.nearest_crew_target(position, tribe_id)
		if m == null:
			return
		super.order_attack(m)
		if attack_target == m:
			_ordered_vehicle = v
		return
	super.order_attack(enemy)


func order_attack_building(building) -> void:
	_ordered_vehicle = null
	super.order_attack_building(building)


## The ordered vehicle's next crew member becomes the (ordered) target; false
## when there is no ordered vehicle or nobody left aboard.
func _focus_next_crew() -> bool:
	var v: CrewedVehicle = _ordered_vehicle
	if v == null or not is_instance_valid(v) or v.state == State.DEAD \
			or v.tribe_id == tribe_id or not v.auto_attackable():
		_ordered_vehicle = null
		return false
	var m: Unit = v.nearest_crew_target(position, tribe_id)
	if m == null:
		_ordered_vehicle = null
		return false
	_end_attack()
	_begin_attack(m)
	if attack_target != m:
		_ordered_vehicle = null
		return false
	_target_ordered = true
	return true


## Units within aggro first (chase leashed to the aggro radius), otherwise an
## enemy building within aggro.
func _auto_acquire(delta: float) -> bool:
	if active_crew_count() < MIN_FIRE_CREW:
		return false
	if not _due_to_scan(delta):
		return false
	# Picked up on the move: it is driving anyway, so it closes in (CLOSE_IN_RANGE).
	var driving: bool = state == State.MOVE
	var u: Unit = _nearest_enemy_unit(aggro_radius())
	if u != null:
		_begin_attack(u)   # auto: _target_ordered stays false (leashed chase)
		_closing_in = driving
		return true
	var b = _scan_enemy_building(aggro_radius())
	if b != null:
		_set_building_target(b, true)   # keep the move route (resume after)
		_closing_in = driving
		return true
	return false


func _engage_on_sight(delta: float) -> bool:
	return _auto_acquire(delta)


func _tick_idle(delta: float) -> void:
	_closing_in = false
	_auto_acquire(delta)


## How close a target must be before it stops and fires: the full FIRE_RANGE
## when it stands, CLOSE_IN_RANGE while it is driving up to the target.
func _attack_reach() -> float:
	return CLOSE_IN_RANGE if _closing_in else FIRE_RANGE


func _tick_attack(delta: float) -> void:
	if active_crew_count() < MIN_MOVE_CREW:
		attack_building = null
		_end_attack()
		_set_state(State.IDLE)
		return
	if _unit_target_attackable(attack_target) and attack_target.tribe_id != tribe_id:
		_shoot_unit(attack_target, delta)
		return
	if attack_target != null:
		if _target_ordered and _focus_next_crew():
			return
		_end_attack()
	if _building_target_valid():
		if _building_yields_to_units() and _due_to_scan(delta):
			var u: Unit = _nearest_enemy_unit(aggro_radius())
			if u != null:
				_begin_attack(u)
				return
		_shoot_point(attack_building.center_world(), delta, true, true,
			attack_building)
		return
	attack_building = null
	_retarget_or_idle()


func _retarget_or_idle() -> void:
	if _target_ordered and _focus_next_crew():
		return
	_end_attack()
	if active_crew_count() >= MIN_FIRE_CREW:
		var u: Unit = _nearest_enemy_unit(aggro_radius())
		if u != null:
			_begin_attack(u)
			return
		var b = _scan_enemy_building(aggro_radius())
		if b != null:
			_set_building_target(b, true)
			return
	if not waypoint_queue.is_empty():
		attack_building = null
		_start_path_to(waypoint_queue[0])
		return
	attack_building = null
	_set_state(State.IDLE)


func _shoot_unit(target: Unit, delta: float) -> void:
	_track_target(target, delta)
	var dist: float = reach_dist_to(target)
	if dist > _attack_reach():
		# Whoever is already in range beats the chase of an AUTO target; an
		# ordered target (or the ordered vehicle's crew) is kept.
		if not _target_ordered and _due_to_scan(delta):
			var near: Unit = _nearest_enemy_unit(FIRE_RANGE)
			if near != null and near != target:
				_begin_attack(near)
				return
		if not _target_ordered and dist > aggro_radius():
			_end_attack()
			_retarget_or_idle()
			return
		_in_melee = false
		_closing_in = true
		_approach(target.position, delta)
		_face_point(target.position)
		return
	var aim: Vector3 = _lead_aim(target)
	if not _line_clear(aim, target):
		# A wall (or a building) is in the way: never fire into it, move up.
		# An auto target gives way to one in range with a clear line.
		if not _target_ordered and _due_to_scan(delta):
			var other: Unit = _nearest_enemy_unit(FIRE_RANGE)
			if other != null and other != target and _line_clear_to_unit(other):
				_begin_attack(other)
				return
		_in_melee = false
		_closing_in = true
		_approach(target.position, delta)
		_face_point(target.position)
		return
	_shoot_point(aim, delta, false, _track_time >= Balance.SIEGE_LEAD_MIN_TRACK)


## Stands and fires at a fixed point; `approach` closes in on a point beyond
## the range (buildings). `may_fire` false: aim, but hold (lead not ready).
## `building`: the target building (its own footprint is no obstacle).
func _shoot_point(target_pos: Vector3, delta: float, approach: bool,
		may_fire: bool = true, building = null) -> void:
	if _flat_dist(position, target_pos) > FIRE_RANGE:
		if not approach:
			return
		_in_melee = false
		_closing_in = true
		_approach(stand_off_point(position, target_pos, CLOSE_IN_RANGE), delta)
		_face_point(target_pos)
		return
	if approach and _closing_in and _flat_dist(position, target_pos) > CLOSE_IN_RANGE:
		# Driving up: on to CLOSE_IN_RANGE before it sets down.
		_in_melee = false
		_approach(stand_off_point(position, target_pos, CLOSE_IN_RANGE), delta)
		_face_point(target_pos)
		return
	if building != null and not _line_clear(target_pos, building):
		_in_melee = false
		_closing_in = true
		_approach(stand_off_point(position, target_pos, BLOCKED_BUILDING_APPROACH), delta)
		_face_point(target_pos)
		return
	_closing_in = false
	if _has_path():
		_clear_path()
	_face_point(target_pos)
	_in_melee = true
	if active_crew_count() < MIN_FIRE_CREW:
		return
	if not _ready_to_fire():
		return   # setting down
	if _reload_left > 0.0 or ammo <= 0 or _shot_cooldown > 0.0:
		return
	if not may_fire or not _aimed_at(target_pos):
		return
	_fire(target_pos)


func _fire(target_pos: Vector3) -> void:
	ammo -= 1
	_since_shot = 0.0
	_shot_cooldown = shot_interval()
	if ammo <= 0:
		_reload_left = reload_time()
		_play_reload_sound(&"flak_reload")
	_recoil = 0.0
	_cycle_time = 0.0
	_cycle_len = _shot_cooldown
	if path_service == null:
		return
	var head: Vector3 = _model_heading()
	var muzzle: Vector3 = position + head * MUZZLE_OFFSET
	var ground: float = terrain_data.get_height(muzzle.x, muzzle.z) \
		if terrain_data != null else position.y
	muzzle.y = ground + FlakBolt.FLY_HEIGHT
	var bolt: FlakBolt = FlakBolt.new()
	bolt.setup(self, muzzle, target_pos, Balance.FLAK_BOLT_RANGE)
	path_service.register_projectile(bolt)
	# Own shot sound (2026-12-11, like the catapult's siege_fire): a flak_fire
	# asset takes over, otherwise the shared "throw" whoosh plays as before.
	if is_inside_tree():
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_sfx(&"flak_fire"):
			audio.play_sfx(&"flak_fire", position)
			return
	_emit_combat_hit(&"throw")


## Reload sounds (2026-12-12): flak_reload starts with the reload, when the last
## bolt of the magazine is out; flak_reload_done plays when the magazine is full
## again. The quiet refill during a pause (driving or standing) has neither, it
## shows no reload either. Silent without a file.
func _play_reload_sound(key: StringName) -> void:
	if not is_inside_tree():
		return
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(key, position)


## Muzzle point for a shot at `aim` (the frame turns to it before firing).
func _muzzle_toward(aim: Vector3) -> Vector3:
	var to: Vector3 = Vector3(aim.x - position.x, 0.0, aim.z - position.z)
	var head: Vector3 = to.normalized() if to.length_squared() > 0.000001 \
		else _model_heading()
	var muzzle: Vector3 = position + head * MUZZLE_OFFSET
	var ground: float = terrain_data.get_height(muzzle.x, muzzle.z) \
		if terrain_data != null else position.y
	muzzle.y = ground + FlakBolt.FLY_HEIGHT
	return muzzle


## Would a bolt reach `aim`? `key_obj` is the target (unit or building) the
## result is cached for (LINE_CHECK_INTERVAL); a building target's own
## footprint counts as reached.
func _line_clear(aim: Vector3, key_obj) -> bool:
	var key: int = key_obj.get_instance_id() if key_obj != null else 0
	if key == _line_key and _line_timer > 0.0:
		return _line_ok
	_line_key = key
	_line_timer = LINE_CHECK_INTERVAL
	var building = key_obj if key_obj is Building else null
	_line_ok = FlakBolt.line_reaches(terrain_data, nav_grid, _muzzle_toward(aim), aim, building)
	return _line_ok


## Uncached line check at a unit's chest (target selection).
func _line_clear_to_unit(u: Unit) -> bool:
	var aim: Vector3 = u.position
	aim.y = (terrain_data.get_height(aim.x, aim.z) if terrain_data != null else aim.y) \
		+ FlakBolt.FLY_HEIGHT
	return FlakBolt.line_reaches(terrain_data, nav_grid, _muzzle_toward(aim), aim)


## Lead point at chest height (FlakBolt.FLY_HEIGHT above the ground there).
func _lead_aim(target: Unit) -> Vector3:
	var aim: Vector3 = lead_point(position, target.position, _track_vel)
	var ground: float = terrain_data.get_height(aim.x, aim.z) \
		if terrain_data != null else target.position.y
	aim.y = ground + FlakBolt.FLY_HEIGHT
	return aim


## Where a bolt fired from `from` meets a target moving with flat velocity
## `vel` (straight flight at FlakBolt.SPEED; SiegeEngine.lead_point's solve).
static func lead_point(from: Vector3, target_pos: Vector3, vel: Vector3) -> Vector3:
	var d: Vector2 = Vector2(target_pos.x - from.x, target_pos.z - from.z)
	var v: Vector2 = Vector2(vel.x, vel.z)
	var s: float = FlakBolt.SPEED
	var t: float = d.length() / s
	var a: float = v.dot(v) - s * s
	if a < -0.0001:
		var b: float = 2.0 * d.dot(v)
		var c: float = d.dot(d)
		var disc: float = b * b - 4.0 * a * c
		if disc >= 0.0:
			var sq: float = sqrt(disc)
			t = maxf((-b - sq) / (2.0 * a), (-b + sq) / (2.0 * a))
	return target_pos + Vector3(vel.x * t, 0.0, vel.z * t)


func _track_target(target: Unit, delta: float) -> void:
	if target != _track_unit:
		_track_unit = target
		_track_pos = target.position
		_track_vel = Vector3.ZERO
		_track_time = 0.0
		return
	if delta <= 0.0:
		return
	var step: Vector3 = target.position - _track_pos
	_track_pos = target.position
	var v: Vector3 = (Vector3(step.x, 0.0, step.z) / delta).limit_length(
		Balance.SIEGE_LEAD_MAX_SPEED)
	_track_time += delta
	_track_vel = _track_vel.lerp(v,
		clampf(delta / minf(_track_time, Balance.SIEGE_LEAD_SMOOTH_TIME), 0.0, 1.0))


## Nearest enemy unit (golems included) within `max_range` of its edge and
## outside the minimum range; not on an airship deck or a tower platform (the
## bolt flies at chest height and cannot reach them). Units within the fire
## range that a bolt can actually reach win (nearest of them, at most
## LINE_CHECK_MAX_CANDIDATES checked); otherwise the nearest one, to move up to.
func _nearest_enemy_unit(max_range: float) -> Unit:
	if path_service == null:
		return null
	var cands: Array[Unit] = path_service.get_enemy_candidates(
		position, max_range, tribe_id, SCAN_MAX_CANDIDATES)
	if path_service is UnitManager:
		for v in (path_service as UnitManager).vehicles:
			if is_instance_valid(v) and v is Golem:
				cands.append(v)
	var best: Unit = null
	var best_d: float = INF
	var in_range: Array = []   # [dist, unit] within FIRE_RANGE
	for u in cands:
		if u == null or not is_instance_valid(u) or u == self:
			continue
		if u.state == State.DEAD or u.tribe_id == tribe_id or u is CrewedVehicle:
			continue
		if not u.is_targetable() or u.rides_airborne() or u.garrison_housed:
			continue
		var d: float = reach_dist_to(u)
		if d > max_range or _flat_dist(position, u.position) < MIN_RANGE:
			continue
		if d <= FIRE_RANGE:
			in_range.append([d, u])
		if d < best_d:
			best_d = d
			best = u
	if in_range.size() > 0:
		in_range.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for i in range(mini(in_range.size(), LINE_CHECK_MAX_CANDIDATES)):
			if _line_clear_to_unit(in_range[i][1]):
				return in_range[i][1]
	return best


# --- Visuals (own 3D model, in-game only) -------------------------------------------

func _create_model() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Model"
	add_child(root)
	_model = root

	# The real model (assets/models/units/crossbow_flak.glb, built by
	# tools/fahrzeuge/bolzenwerfer_bauen.py) when present; FlakRig moves its parts.
	var custom: Node3D = AssetLibrary.instantiate_model("models/units/crossbow_flak.glb")
	if custom != null:
		root.add_child(custom)
		_rig = FlakRig.new()
		_rig.setup(custom)
		_flag_mesh = custom.find_child("Flag", true, false) as MeshInstance3D
		_finish_model(root)
		_visual_last_pos = position
		_shown_fill = float(ammo) / float(MAGAZINE)
		_pose_rig(0.0)
		return

	# Placeholder from primitives (no model file).
	# Low chassis on four wheels (named "Wheel*" so CrewedVehicle spins them).
	var frame: MeshInstance3D = MeshInstance3D.new()
	var frame_box: BoxMesh = BoxMesh.new()
	frame_box.size = Vector3(0.85, 0.25, 1.6)
	frame.mesh = frame_box
	frame.material_override = _mat(C_WOOD)
	frame.position.y = 0.42
	root.add_child(frame)
	var i: int = 0
	for sx in [-0.5, 0.5]:
		for sz in [-0.55, 0.55]:
			var axle: Node3D = Node3D.new()
			axle.name = "Wheel%d" % i
			axle.position = Vector3(sx, 0.26, sz)
			root.add_child(axle)
			var wheel: MeshInstance3D = MeshInstance3D.new()
			var cyl: CylinderMesh = CylinderMesh.new()
			cyl.top_radius = 0.26
			cyl.bottom_radius = 0.26
			cyl.height = 0.12
			wheel.mesh = cyl
			wheel.material_override = _mat(C_WOOD_DARK)
			wheel.rotation.z = PI * 0.5
			axle.add_child(wheel)
			i += 1

	# Support legs at the front corners: folded up while packed, down when set.
	for sx in [-0.45, 0.45]:
		var hinge: Node3D = Node3D.new()
		hinge.position = Vector3(sx, 0.45, 0.75)
		root.add_child(hinge)
		var leg: MeshInstance3D = MeshInstance3D.new()
		var leg_box: BoxMesh = BoxMesh.new()
		leg_box.size = Vector3(0.08, 0.5, 0.08)
		leg.mesh = leg_box
		leg.material_override = _mat(C_WOOD_DARK)
		leg.position.y = -0.25
		hinge.add_child(leg)
		hinge.rotation.x = -PI * 0.5
		_legs.append(hinge)

	# The crossbow on a post: stock along the heading, bow across the front,
	# a bolt box on top.
	var post: MeshInstance3D = MeshInstance3D.new()
	var post_box: BoxMesh = BoxMesh.new()
	post_box.size = Vector3(0.14, 0.35, 0.14)
	post.mesh = post_box
	post.material_override = _mat(C_WOOD_DARK)
	post.position = Vector3(0.0, 0.7, 0.1)
	root.add_child(post)
	_bow = Node3D.new()
	_bow.position = Vector3(0.0, 0.92, 0.1)
	root.add_child(_bow)
	var stock: MeshInstance3D = MeshInstance3D.new()
	var stock_box: BoxMesh = BoxMesh.new()
	stock_box.size = Vector3(0.14, 0.12, 1.4)
	stock.mesh = stock_box
	stock.material_override = _mat(C_WOOD)
	stock.position.z = 0.2
	_bow.add_child(stock)
	var limbs: MeshInstance3D = MeshInstance3D.new()
	var limbs_box: BoxMesh = BoxMesh.new()
	limbs_box.size = Vector3(1.3, 0.07, 0.1)
	limbs.mesh = limbs_box
	limbs.material_override = _mat(C_METAL)
	limbs.position = Vector3(0.0, 0.0, 0.8)
	_bow.add_child(limbs)
	var box: MeshInstance3D = MeshInstance3D.new()
	var box_mesh: BoxMesh = BoxMesh.new()
	box_mesh.size = Vector3(0.3, 0.22, 0.4)
	box.mesh = box_mesh
	box.material_override = _mat(C_WOOD_DARK)
	box.position = Vector3(0.0, 0.17, 0.05)
	_bow.add_child(box)

	# Owner flag at the rear.
	var pole: MeshInstance3D = MeshInstance3D.new()
	var pole_cyl: CylinderMesh = CylinderMesh.new()
	pole_cyl.top_radius = 0.03
	pole_cyl.bottom_radius = 0.03
	pole_cyl.height = 1.0
	pole.mesh = pole_cyl
	pole.material_override = _mat(C_WOOD_DARK)
	pole.position = Vector3(0.3, 1.0, -0.7)
	root.add_child(pole)
	_flag_mesh = MeshInstance3D.new()
	var flag_box: BoxMesh = BoxMesh.new()
	flag_box.size = Vector3(0.4, 0.25, 0.03)
	_flag_mesh.mesh = flag_box
	_flag_mesh.position = Vector3(0.5, 1.38, -0.7)
	root.add_child(_flag_mesh)

	_finish_model(root)


## Legs follow the deploy state; the real model also runs its engine, cocks the
## string once per shot and swings the magazine up while reloading (FlakRig).
func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	if not is_inside_tree():
		return
	_recoil = minf(_recoil + delta, RECOIL_TIME)
	_cycle_time += delta
	if _rig != null:
		_pose_rig(delta)
		return
	var down: float = deploy_fraction()
	for hinge in _legs:
		hinge.rotation.x = lerpf(-PI * 0.5, -0.35, down)
	if _bow != null:
		_bow.position.z = 0.1 - 0.12 * (1.0 - _recoil / RECOIL_TIME)


## Feeds the simulation state to the model's moving parts.
func _pose_rig(delta: float) -> void:
	_rig.pose_anchors(deploy_fraction())
	var phase: float = clampf(_cycle_time / maxf(_cycle_len, 0.001), 0.0, 1.0)
	var reloading: bool = _reload_left > 0.0
	_rig.pose_cycle(phase, _cycle_time, ammo > 0 and not reloading)
	if reloading:
		var q: float = 1.0 - clampf(_reload_left / maxf(reload_time(), 0.001), 0.0, 1.0)
		_shown_fill = FlakRig.reload_fill(q)
		_rig.pose_magazine(FlakRig.reload_tilt(q), _shown_fill)
	else:
		_shown_fill = move_toward(_shown_fill, float(ammo) / float(MAGAZINE), FILL_RATE * delta)
		_rig.pose_magazine(0.0, _shown_fill)
	# The engine: off while nobody serves the vehicle, idling when it stands,
	# faster on the move and fastest while it cocks the string.
	var moved: float = Vector2(position.x - _visual_last_pos.x, position.z - _visual_last_pos.z).length()
	_visual_last_pos = position
	var want: float = 0.0
	if state != State.DEAD and not is_neutral():
		want = ENGINE_IDLE
		if _cycle_time < _cycle_len + ENGINE_FIRE_HOLD:
			want = ENGINE_FIRE
		elif delta > 0.0 and moved / delta > 0.3:
			want = ENGINE_DRIVE
	_engine_speed = move_toward(_engine_speed, want,
		(ENGINE_ACCEL if want > _engine_speed else ENGINE_SLOWDOWN) * delta)
	var turned: float = _engine_speed * delta
	_engine_angle = wrapf(_engine_angle + turned, 0.0, TAU * 64.0)
	_rig.pose_engine(_engine_angle)
	_tick_puffs(delta, turned)


## Steam from the chimney: one puff per PUFF_ANGLE of the flywheel, from a small
## pool of billboards that rise, grow and fade. No randomness (the drift follows
## the puff's slot), so the RNG stream of the simulation stays untouched.
func _tick_puffs(delta: float, turned: float) -> void:
	if _rig.chimney == null:
		return
	if _puffs.is_empty():
		_create_puffs()
	_puff_due += turned
	if _puff_due >= PUFF_ANGLE and visible and _model != null and _model.visible:
		_puff_due = fmod(_puff_due, PUFF_ANGLE)
		var p: MeshInstance3D = _puffs[_puff_next]
		p.global_position = _rig.chimney.global_position
		_puff_age[_puff_next] = 0.0
		_puff_next = (_puff_next + 1) % PUFF_COUNT
	for i in range(PUFF_COUNT):
		var age: float = _puff_age[i]
		if age >= PUFF_LIFE:
			_puffs[i].visible = false
			continue
		age += delta
		_puff_age[i] = age
		var t: float = age / PUFF_LIFE
		var puff: MeshInstance3D = _puffs[i]
		puff.visible = t < 1.0
		var drift: float = float(i % 3) - 1.0
		puff.global_position += Vector3(0.12 * drift, 0.9 - 0.5 * t, 0.08 * float(i % 2)) * delta
		puff.scale = Vector3.ONE * lerpf(0.16, 0.55, sqrt(t))
		(puff.material_override as StandardMaterial3D).albedo_color.a = 0.75 * (1.0 - t) * minf(t * 8.0, 1.0)


func _create_puffs() -> void:
	var quad: QuadMesh = QuadMesh.new()
	var soft: GradientTexture2D = GradientTexture2D.new()
	var ramp: Gradient = Gradient.new()
	ramp.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	ramp.add_point(0.55, Color(1.0, 1.0, 1.0, 0.7))
	soft.gradient = ramp
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 32
	soft.height = 32
	_puff_age.resize(PUFF_COUNT)
	for i in range(PUFF_COUNT):
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		mat.albedo_texture = soft
		mat.albedo_color = Color(0.93, 0.93, 0.9, 0.0)
		var puff: MeshInstance3D = MeshInstance3D.new()
		puff.name = "Puff%d" % i
		puff.mesh = quad
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.top_level = true
		puff.visible = false
		add_child(puff)
		_puffs.append(puff)
		_puff_age[i] = PUFF_LIFE


## 0 = packed, 1 = set down (in between while switching).
func deploy_fraction() -> float:
	match mode:
		Mode.DEPLOYED:
			return 1.0
		Mode.DEPLOYING:
			return 1.0 - clampf(_mode_timer / maxf(deploy_time(), 0.001), 0.0, 1.0)
		Mode.PACKING:
			return clampf(_mode_timer / maxf(pack_time(), 0.001), 0.0, 1.0)
	return 0.0
