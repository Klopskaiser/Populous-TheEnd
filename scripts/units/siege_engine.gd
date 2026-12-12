class_name SiegeEngine extends CrewedVehicle

## Belagerungswaffe (Katapult, phase 7f): a crewed VEHICLE, not a believer.
##
## - Built by the workshop, manned by braves/combat units (never the shaman).
##   Ownership follows the crew (see CrewedVehicle). Crew members walk on side
##   slots (3 per side).
## - Movement needs >= 1 boarded crew; firing needs >= 2 (rate scales up to
##   6 crew). Slowest unit (0.5x brave); wide 1x2 m body -> vehicle paths
##   (NavGrid 2x2 clearance). The frame turns at a REAL turn rate (like the
##   fire ram, SIEGE_TURN_RATE) and only fires once it points at the aim.
## - Attack: SiegeShot in a high arc, 16 m range, 3 m minimum. Against a
##   moving unit it LEADS the target: aims where the target will be when the
##   stone lands (estimated velocity x flight time). Auto-aggro
##   FIRES at units already in the band, otherwise creeps toward the nearest
##   enemy BUILDING (the siege specialist).
## - Rendered as its OWN 3D model: wooden frame, wheels, throwing arm; the
##   crew stays normal sprites around it.

const MAX_CREW: int = Balance.SIEGE_MAX_CREW
const MIN_MOVE_CREW: int = Balance.SIEGE_MIN_MOVE_CREW
const MIN_FIRE_CREW: int = Balance.SIEGE_MIN_FIRE_CREW
## Fire range band: beyond FIRE_RANGE it advances, below MIN_RANGE the arc is
## too flat — it holds fire.
const FIRE_RANGE: float = Balance.SIEGE_FIRE_RANGE
const MIN_RANGE: float = Balance.SIEGE_MIN_RANGE
## Anteil der Feuerreichweite, auf den sich das Geraet heranarbeitet — knapp
## innerhalb, damit ein Schritt Ungenauigkeit den Schuss nicht wieder verhindert.
const APPROACH_RANGE_FRACTION: float = 0.85
## Shot cooldown by boarded crew: 2 -> slowest, 6 (full) -> fastest.
const COOLDOWN_MIN_CREW: float = Balance.SIEGE_COOLDOWN_MIN_CREW
const COOLDOWN_FULL_CREW: float = Balance.SIEGE_COOLDOWN_FULL_CREW
## Slowest unit in the game (user-tuned).
const SIEGE_SPEED: float = Balance.SIEGE_SPEED
## Auto-aggro scan radius (UNITS first, then buildings — user feedback);
## comfortably above the fire range so approaching enemies are engaged early.
const SIEGE_AGGRO: float = Balance.SIEGE_AGGRO_RADIUS
## Real turn rate of the frame (rad/s) and the aim tolerance (rad) for firing.
const TURN_RATE: float = Balance.SIEGE_TURN_RATE
const AIM_TOLERANCE: float = Balance.SIEGE_AIM_TOLERANCE

## `attack_building` (the bombardment target), `building_manager` (the building
## scan) and `_target_ordered` (explicit-order flag) are inherited from Unit.
## For the catapult, `_target_ordered` additionally gates the slow APPROACH onto
## a unit outside the fire band — auto-acquired unit targets are never chased
## (trundling after a fleeing brave was the "drives in, never shoots" bug).

## Throwing-arm animation, in seconds since the shot: the arm snaps up, rebounds
## off the stop bar and is wound back down. All three together stay below the
## fastest reload (2.5 s / 1.95 = 1.28 s, six technicians), so it is cocked
## again for every shot.
const ARM_SNAP_TIME: float = 0.12
const ARM_HOLD_TIME: float = 0.25
const ARM_WIND_TIME: float = 0.7
const ARM_ANIM_TIME: float = ARM_SNAP_TIME + ARM_HOLD_TIME + ARM_WIND_TIME
## The stone leaves the bucket just before the arm hits the stop bar.
const STONE_RELEASE_TIME: float = ARM_SNAP_TIME * 0.8
## Swing of a user model's arm from its cocked rest pose up to the stop bar
## (rad, about the arm's X axis; positive lifts the bucket at the rear).
const ARM_MODEL_SWING: float = 1.15
## Placeholder arm: raised 0.6 rad at rest, the shot swings it by -1.5 rad.
const ARM_PLACEHOLDER_REST: float = 0.6
const ARM_PLACEHOLDER_SWING: float = -1.5
## The winch of a user model turns this far while the arm travels.
const WINCH_TURN: float = TAU

var _fire_cooldown: float = 0.0
## Frame heading, slewed toward `facing` at TURN_RATE (`facing` itself snaps).
## ZERO until the first tick, which snaps it to the spawn facing.
var _heading: Vector3 = Vector3.ZERO
## Lead tracking of the current unit target: last sampled position, smoothed
## flat velocity and how long it has been watched (SIEGE_LEAD_MIN_TRACK).
var _track_unit: Unit = null
var _track_pos: Vector3 = Vector3.ZERO
var _track_vel: Vector3 = Vector3.ZERO
var _track_time: float = 0.0
var _arm: Node3D = null
var _arm_rest: float = ARM_PLACEHOLDER_REST
var _arm_swing: float = ARM_PLACEHOLDER_SWING
var _arm_time: float = ARM_ANIM_TIME
## Optional parts of a user model: the stone in the bucket (hidden while the shot
## is in the air) and the winch (turns with the arm).
var _stone: Node3D = null
var _winch: Node3D = null
var _winch_rest: float = 0.0


func _init() -> void:
	super()
	speed = SIEGE_SPEED
	base_speed = SIEGE_SPEED
	max_crew = MAX_CREW
	min_move_crew = MIN_MOVE_CREW
	min_fire_crew = MIN_FIRE_CREW
	# Vehicle-vs-vehicle spacing (phase 8.2): body ~1x2 m plus the crew slots
	# (side offset 0.95, rank spacing 0.85) — engines parked/marching together
	# used to overlap visually and their crews clipped into each other.
	vehicle_separation = Balance.SIEGE_SEPARATION


func unit_kind() -> StringName:
	return &"siege"


## Catapult-vs-vehicle (ranged): a catapult MAY aim at another crewed vehicle
## (including airships) — its shot's splash then hits the enemy crew. Every
## other unit still targets the crew, never the vehicle.
func _may_target_vehicle(enemy: Unit) -> bool:
	return enemy is CrewedVehicle


func aggro_radius() -> float:
	return SIEGE_AGGRO


func build_wood() -> int:
	return Balance.WORKSHOP_CATAPULT_WOOD


## Frame heading with real turn inertia (model and crew slots follow it).
func _model_heading() -> Vector3:
	return facing if _heading == Vector3.ZERO else _heading


func tick(delta: float) -> void:
	_slew_heading(delta)
	super.tick(delta)


## Rotates the frame toward `facing` at TURN_RATE (the fire ram's slew).
func _slew_heading(delta: float) -> void:
	var target: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if target.length_squared() < 0.000001:
		return
	target = target.normalized()
	if _heading == Vector3.ZERO:
		_heading = target   # fresh vehicle: start where it faces, no spin-up
		return
	var cur: float = atan2(_heading.x, _heading.z)
	var want: float = atan2(target.x, target.z)
	var diff: float = wrapf(want - cur, -PI, PI)
	var step: float = TURN_RATE * delta
	if absf(diff) <= step:
		_heading = target
	else:
		var a: float = cur + signf(diff) * step
		_heading = Vector3(sin(a), 0.0, cos(a))


## Whether the frame points at `point` closely enough to fire.
func _aimed_at(point: Vector3) -> bool:
	var to: Vector3 = Vector3(point.x - position.x, 0.0, point.z - position.z)
	if to.length_squared() < 0.000001:
		return true
	var head: Vector3 = _model_heading()
	var cur: float = atan2(head.x, head.z)
	var want: float = atan2(to.x, to.z)
	return absf(wrapf(want - cur, -PI, PI)) <= AIM_TOLERANCE


# --- Orders & ticking ---------------------------------------------------------------

## Explicit attack order on a unit (right-click, AI): clears a building focus;
## the base marks the target as ORDERED, so the catapult will close in on it
## even out of the fire band (the only case a unit is chased) and never
## auto-swaps off it when it creeps too close.
func order_attack(enemy: Unit) -> void:
	attack_building = null
	super.order_attack(_hull_for(enemy))


## Every lock-on (auto scan, retarget, explicit order) goes through here: a passenger is
## swapped for its airship hull (_hull_for).
func _begin_attack(enemy: Unit) -> void:
	super._begin_attack(_hull_for(enemy))


## An enemy riding an airship deck is bombarded through its HULL (bug fix 2026-12-07, user
## report). Before, the catapult locked onto the passenger itself — by flat distance often the
## nearest enemy, typically one who had just boarded — and lobbed at the GROUND below the ship
## (_lead_aim puts a unit target on the terrain; only an Airship target makes an air shot).
## The stone never came near the hull 10 m up, but the ground burst hit the deck crew through
## its flat radius: the passengers died one by one and the ship flew on untouched.
func _hull_for(u: Unit) -> Unit:
	if u == null or not is_instance_valid(u) or not u.rides_airborne():
		return u
	var ship = u.siege_engine
	if ship is Airship and ship.tribe_id != tribe_id and ship.state != State.DEAD:
		return ship
	return u


## Auto target acquisition (idle + aggressive move — NO explicit order). The
## siege weapon FIRES at whatever is already in the fire band (units first,
## then buildings) and, finding nothing to shoot, creeps toward the nearest
## enemy BUILDING within aggro (stationary → catchable). It never auto-chases
## a unit: as the slowest thing on the field it would just trundle after a
## fleeing target forever without ever firing. Returns true when it engaged.
func _auto_acquire(delta: float) -> bool:
	if active_crew_count() < MIN_FIRE_CREW:
		return false
	if not _due_to_scan(delta):
		return false
	var u: Unit = _nearest_enemy_unit(fire_range())
	if u != null:
		_begin_attack(u)   # auto: _target_ordered stays false (no chase)
		return true
	var b = _scan_enemy_building(SIEGE_AGGRO)
	if b != null:
		_set_building_target(b, true)   # keep the move route (resume after)
		return true
	return false


## Aggressive-move auto-engage (Unit._tick_move) and idle both use the same
## acquisition, so a catapult sent into a base stops and bombards reliably.
func _engage_on_sight(delta: float) -> bool:
	return _auto_acquire(delta)


func _tick_idle(delta: float) -> void:
	_auto_acquire(delta)


## Bombardment. A live unit target takes precedence over the building focus;
## a dead/gone target falls back to the building, then to re-acquisition.
func _tick_attack(delta: float) -> void:
	if active_crew_count() < MIN_MOVE_CREW:
		attack_building = null
		_end_attack()
		_set_state(State.IDLE)
		return
	# The target boarded an airship after it was picked: switch to the hull and keep an
	# explicit order explicit (_hull_for).
	var hull: Unit = _hull_for(attack_target)
	if hull != attack_target:
		var ordered: bool = _target_ordered
		_begin_attack(hull)
		if attack_target == hull:
			_target_ordered = ordered
	if _unit_target_attackable(attack_target) and attack_target.tribe_id != tribe_id:
		_bombard_unit(attack_target, delta)
		return
	if attack_target != null:
		_end_attack()   # dead/converted unit target: drop it cleanly
	if _building_target_valid():
		# A unit stepping into the fire band interrupts the siege (throttled);
		# the building focus stays as the fallback afterwards. Only for an
		# auto-picked building: an ORDERED one is bombarded until it falls.
		if _building_yields_to_units() and _due_to_scan(delta):
			var u: Unit = _nearest_enemy_unit(fire_range())
			if u != null:
				_begin_attack(u)
				return
		_bombard_point(attack_building.center_world(), delta, true)
		return
	attack_building = null
	_retarget_or_idle()


## Re-acquisition after a target is lost — same "fire, don't chase" rule as
## _auto_acquire (the inherited version would lock the nearest enemy UNIT at
## any range and the catapult would trundle after it instead of sieging).
func _retarget_or_idle() -> void:
	_end_attack()
	if active_crew_count() >= MIN_FIRE_CREW:
		var u: Unit = _nearest_enemy_unit(fire_range())
		if u != null:
			_begin_attack(u)
			return
		var b = _scan_enemy_building(SIEGE_AGGRO)
		if b != null:
			_set_building_target(b, true)   # keep the move route
			return
	# Nothing left to shoot: carry on to the pending (attack-)move destination.
	if not waypoint_queue.is_empty():
		attack_building = null
		_start_path_to(waypoint_queue[0])
		return
	attack_building = null
	_set_state(State.IDLE)


## Unit target: fire while it is in the band. Only an ORDERED target is chased
## when it drifts out of the band; an auto target is dropped instead. A target
## that crept inside the minimum range is swapped for another in-band enemy.
func _bombard_unit(target: Unit, delta: float) -> void:
	_track_target(target, delta)
	var dist: float = _flat_dist(position, target.position)
	var reach: float = fire_range_vs(target)   # farther against a big golem (user spec 2026-11-23)
	if dist > reach:
		if not _target_ordered:
			_end_attack()
			_retarget_or_idle()
			return
		_in_melee = false
		_approach(target.position, delta)
		_face_point(target.position)
		return
	if dist < MIN_RANGE:
		# A target that crept too close cannot be hit. Prefer ANY shootable
		# enemy in the firing band over holding fire — even over an ordered
		# target (it is unhittable from here anyway). _nearest_enemy_unit only
		# returns units in [MIN_RANGE, FIRE_RANGE], i.e. the shootable set.
		# Unthrottled: this branch only runs in the rare too-close state. The
		# catapult never reverses (unlike the fire ram); with no alternative it
		# holds and waits for the target to clear the minimum.
		var alt: Unit = _nearest_enemy_unit(fire_range())
		if alt != null and alt != target:
			_begin_attack(alt)
			return
		if _has_path():
			_clear_path()
		_in_melee = true
		_face_point(target.position)
		return   # too close — hold fire until it clears the minimum
	_bombard_point(_lead_aim(target, reach), delta, false, reach,
		_track_time >= Balance.SIEGE_LEAD_MIN_TRACK)


## Samples the target's flat velocity from its position change (smoothed, capped).
## A new target restarts the estimate from rest.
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
	var v: Vector3 = Vector3(step.x, 0.0, step.z) / delta
	v = v.limit_length(Balance.SIEGE_LEAD_MAX_SPEED)
	# Running mean of all samples until SMOOTH_TIME has passed, an exponential
	# average after that: the estimate is unbiased from the first sample on (a
	# plain lerp from zero still read only ~3/4 of the speed when the first shot
	# left after SIEGE_LEAD_MIN_TRACK — the stone landed 1.6 m behind a walker).
	_track_time += delta
	_track_vel = _track_vel.lerp(v,
		clampf(delta / minf(_track_time, Balance.SIEGE_LEAD_SMOOTH_TIME), 0.0, 1.0))


## Aim point against a unit: where it will stand when the stone lands, pulled
## back into the firing band [MIN_RANGE, reach] (a target fleeing out of range
## still gets the closest shot the catapult can make).
func _lead_aim(target: Unit, reach: float) -> Vector3:
	var aim: Vector3 = lead_point(position, target.position, _track_vel)
	var flat: Vector2 = Vector2(aim.x - position.x, aim.z - position.z)
	var d: float = flat.length()
	if d > 0.001 and (d > reach or d < MIN_RANGE):
		flat = flat * (clampf(d, MIN_RANGE, reach) / d)
		aim.x = position.x + flat.x
		aim.z = position.z + flat.y
	# Ground target: the stone lands on the terrain at the lead point. An
	# airship keeps its own height (the hull is intercepted in flight).
	if terrain_data != null and not (target is Airship):
		aim.y = terrain_data.get_height(aim.x, aim.z)
	return aim


## Where a stone fired from `from` meets a target at `target_pos` moving with the
## flat velocity `vel`: solves |d + v t| = SPEED t for the flight time t (the
## stone flies at a fixed SiegeShot.SPEED — no technician or crew changes it).
static func lead_point(from: Vector3, target_pos: Vector3, vel: Vector3) -> Vector3:
	var d: Vector2 = Vector2(target_pos.x - from.x, target_pos.z - from.z)
	var v: Vector2 = Vector2(vel.x, vel.z)
	var t: float = SiegeShot.flight_time(d.length())
	var s: float = SiegeShot.SPEED
	var a: float = v.dot(v) - s * s
	if a < -0.0001:
		var b: float = 2.0 * d.dot(v)
		var c: float = d.dot(d)
		var disc: float = b * b - 4.0 * a * c
		if disc >= 0.0:
			var sq: float = sqrt(disc)
			t = maxf((-b - sq) / (2.0 * a), (-b + sq) / (2.0 * a))
	return target_pos + Vector3(vel.x * t, 0.0, vel.z * t)


## Stands in the [MIN_RANGE, FIRE_RANGE] band and fires at a fixed point.
## `approach` closes the gap when the point is beyond the fire range (used for
## buildings — stationary and catchable). Never melees.
## `max_range` < 0: fire_range() (a unit target passes its own, see fire_range_vs).
## `may_fire` false: aim and reload, but hold the shot (lead estimate not ready).
func _bombard_point(target_pos: Vector3, delta: float, approach: bool, max_range: float = -1.0,
		may_fire: bool = true) -> void:
	var dist: float = _flat_dist(position, target_pos)
	if dist > (max_range if max_range >= 0.0 else fire_range()):
		if not approach:
			return
		_in_melee = false
		# NICHT auf den Zielpunkt selbst zulaufen (Bugfix, Nutzerreport): der liegt
		# bei einem Gebaeude IM Grundriss und damit auf unbegehbarem Grund, und auf
		# einem Vulkanberg erst recht. Der A* scheiterte, und das Katapult stand
		# fuer immer davor und zielte, ohne je zu schiessen. Es laeuft jetzt bis
		# knapp INNERHALB der Feuerreichweite — der Schuss fliegt eine Parabel und
		# kennt kein Gelaende, die Hoehe des Ziels ist ihm also gleichgueltig.
		_approach(stand_off_point(position, target_pos,
			fire_range() * APPROACH_RANGE_FRACTION), delta)
		_face_point(target_pos)
		return
	if _has_path():
		_clear_path()
	_face_point(target_pos)
	_in_melee = true
	attack_anim = &"throw"
	if dist < MIN_RANGE:
		return   # arc too flat — holds fire until the target clears the minimum
	var crew_now: int = active_crew_count()
	if crew_now < MIN_FIRE_CREW:
		return   # 1 crew can steer but not load and fire
	_fire_cooldown -= delta
	if _fire_cooldown > 0.0:
		return
	if not may_fire or not _aimed_at(target_pos):
		return   # still turning (or still reading the target's movement)
	_fire_cooldown = fire_cooldown_now(crew_now)
	_launch_shot(target_pos)


## Seconds between shots for a boarded crew of `count` (2 -> 6 s, 6 -> 2.5 s,
## linear in between; below 2 there is no shot at all).
static func fire_cooldown_for_crew(count: int) -> float:
	if count < MIN_FIRE_CREW:
		return INF
	var t: float = float(clampi(count, MIN_FIRE_CREW, MAX_CREW) - MIN_FIRE_CREW) \
		/ float(MAX_CREW - MIN_FIRE_CREW)
	return lerpf(COOLDOWN_MIN_CREW, COOLDOWN_FULL_CREW, t)


## Reload of THIS catapult: the static crew formula divided by the technician
## surcharge (nothing from the first since 2026-12-12, +15 % per further one,
## additive — a full crew of six shoots 75 % faster). Only the RELOAD changes: the stone's flight
## speed (SiegeShot.SPEED) is fixed. The bonus sits here and not in the static
## formula because the tests and the planning code call that one without an
## instance.
func fire_cooldown_now(count: int) -> float:
	var base: float = fire_cooldown_for_crew(count)
	if is_inf(base):
		return base
	return base / _tech_rate_multiplier(
		Balance.TECHNICIAN_SIEGE_FIRERATE_BASE, Balance.TECHNICIAN_SIEGE_FIRERATE_PER_EXTRA)


func _launch_shot(target_pos: Vector3) -> void:
	if path_service == null:
		return
	_arm_time = 0.0   # throwing-arm snap animation
	anim_start_ms = Time.get_ticks_msec()
	var shot: SiegeShot = SiegeShot.new()
	shot.setup(tribe_id, position, target_pos, self, path_service,
		terrain_data, building_manager)
	_dress_shot(shot)
	# Aimed at an airship hull: a miss fizzles in the air instead of dropping
	# phantom lava on the ground far below the dodged ship.
	shot.air_shot = attack_target is Airship
	path_service.register_projectile(shot)
	# Dedicated launch sound when the file exists; otherwise the shared
	# synthesised "throw" whoosh (pre-asset behaviour).
	if is_inside_tree():
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_sfx(&"siege_fire"):
			audio.play_sfx(&"siege_fire", position)
			return
	_emit_combat_hit(&"throw")


## Nearest attackable enemy UNIT within `max_range` that is not inside the
## minimum range (those cannot be hit by the arcing shot). Used with
## FIRE_RANGE so auto-fire only ever locks a target it can hit right away.
func _nearest_enemy_unit(max_range: float) -> Unit:
	if path_service == null:
		return null
	var best: Unit = null
	var best_d: float = INF
	# get_enemy_candidates is the phase-8.2 query: friendly units and corpses do
	# NOT consume the candidate budget, and buckets are walked ring-outward. The
	# old get_units_in_radius(..., SCAN_MAX_CANDIDATES) went BLIND inside the own
	# army — its 24 slots were spent on the own crew, the escorting wave and
	# corpses, so a catapult attack-moving with its own troops found no enemy at
	# all and simply drove on (user report 2026-09-08). Foot units were fixed in
	# 8.2 (Unit._scan_for_enemy); the vehicles were never pulled along.
	# Enemy VEHICLES need the second, dedicated pass: they are
	# is_targetable() == false, and the cell prefilter behind get_enemy_candidates
	# only marks targetable units, so their cell is masked away entirely.
	var cands: Array[Unit] = path_service.get_enemy_candidates(
		position, max_range, tribe_id, SCAN_MAX_CANDIDATES)
	cands.append_array(
		path_service.get_enemy_vehicles_in_radius(position,
			max_range + Golem.max_ranged_reach_bonus(path_service, tribe_id), tribe_id))
	for cand in cands:
		# A passenger counts as its airship hull (_hull_for): range and choice by the hull.
		var u: Unit = _hull_for(cand)
		if u == self or u.state == State.DEAD or u.tribe_id == tribe_id:
			continue
		# NOTE (phase 7i): unlike foot units, the catapult MAY bombard units that
		# are being converted (State.SIT) — its splash does not care about the
		# trance. So no SIT skip here.
		# Skip other non-targetable units, but an enemy VEHICLE is fair game
		# (its crew takes the shot's splash) — catapult-vs-catapult/ram/airship.
		if not u.is_targetable() and not (u is CrewedVehicle):
			continue
		# ... unless the ground vehicle is unmanned (harmless, capturable) —
		# only an explicit order bombards it; airships stay auto-attackable.
		if u is CrewedVehicle and not u.auto_attackable():
			continue
		var d: float = _flat_dist(position, u.position)
		# Against a golem she reaches farther (Golem.ranged_reach_bonus, user spec 2026-11-23).
		if d < MIN_RANGE or d > max_range + Golem.ranged_reach_bonus(u):
			continue
		if d < best_d:
			best_d = d
			best = u
	return best


# --- Visuals (own 3D model, in-game only) -------------------------------------------

func _create_model() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Model"
	add_child(root)
	_model = root

	# User-provided model (assets/models/units/siege_engine.glb) when present.
	# Optional named children: "Arm" (Node3D) pivots on firing — its rest pose is
	# the cocked arm —, "Stone" is hidden while the shot flies, "Winch" turns
	# with the arm, "Wheel*" roll (CrewedVehicle), "Flag" (MeshInstance3D) takes
	# the tribe colour. Without them the vehicle simply fires without the snap
	# animation / shows no flag.
	var custom: Node3D = AssetLibrary.instantiate_model("models/units/siege_engine.glb")
	if custom != null:
		root.add_child(custom)
		_arm = custom.find_child("Arm", true, false) as Node3D
		if _arm != null:
			_arm_rest = _arm.rotation.x
			_arm_swing = ARM_MODEL_SWING
		_stone = custom.find_child("Stone", true, false) as Node3D
		_winch = custom.find_child("Winch", true, false) as Node3D
		if _winch != null:
			_winch_rest = _winch.rotation.x
		_flag_mesh = custom.find_child("Flag", true, false) as MeshInstance3D
		_finish_model(root)
		return

	# Base frame (the 1x2 m body).
	var frame: MeshInstance3D = MeshInstance3D.new()
	var frame_box: BoxMesh = BoxMesh.new()
	frame_box.size = Vector3(0.9, 0.3, 1.9)
	frame.mesh = frame_box
	frame.material_override = _mat(C_WOOD)
	frame.position.y = 0.45
	root.add_child(frame)

	# Four wheels.
	for sx in [-0.5, 0.5]:
		for sz in [-0.7, 0.7]:
			var wheel: MeshInstance3D = MeshInstance3D.new()
			var cyl: CylinderMesh = CylinderMesh.new()
			cyl.top_radius = 0.28
			cyl.bottom_radius = 0.28
			cyl.height = 0.14
			wheel.mesh = cyl
			wheel.material_override = _mat(C_WOOD_DARK)
			wheel.rotation.z = PI * 0.5
			wheel.position = Vector3(sx, 0.28, sz)
			root.add_child(wheel)

	# Upright supports.
	for sz in [-0.4, 0.4]:
		var post: MeshInstance3D = MeshInstance3D.new()
		var post_box: BoxMesh = BoxMesh.new()
		post_box.size = Vector3(0.12, 0.7, 0.12)
		post.mesh = post_box
		post.material_override = _mat(C_WOOD_DARK)
		post.position = Vector3(0.0, 0.9, sz)
		root.add_child(post)

	# Throwing arm (pivots at the back; snaps up when firing).
	_arm = Node3D.new()
	_arm.position = Vector3(0.0, 1.0, 0.55)
	_arm.rotation.x = ARM_PLACEHOLDER_REST
	root.add_child(_arm)
	var arm_mesh: MeshInstance3D = MeshInstance3D.new()
	var arm_box: BoxMesh = BoxMesh.new()
	arm_box.size = Vector3(0.14, 0.1, 1.5)
	arm_mesh.mesh = arm_box
	arm_mesh.material_override = _mat(C_WOOD)
	arm_mesh.position.z = -0.7
	_arm.add_child(arm_mesh)
	var basket: MeshInstance3D = MeshInstance3D.new()
	var basket_sphere: SphereMesh = SphereMesh.new()
	basket_sphere.radius = 0.16
	basket_sphere.height = 0.32
	basket.mesh = basket_sphere
	basket.material_override = _mat(C_METAL)
	basket.position.z = -1.4
	_arm.add_child(basket)

	# Owner flag (recoloured on takeover).
	var pole: MeshInstance3D = MeshInstance3D.new()
	var pole_cyl: CylinderMesh = CylinderMesh.new()
	pole_cyl.top_radius = 0.03
	pole_cyl.bottom_radius = 0.03
	pole_cyl.height = 1.0
	pole.mesh = pole_cyl
	pole.material_override = _mat(C_WOOD_DARK)
	pole.position = Vector3(0.0, 1.1, 0.85)
	root.add_child(pole)
	_flag_mesh = MeshInstance3D.new()
	var flag_box: BoxMesh = BoxMesh.new()
	flag_box.size = Vector3(0.4, 0.25, 0.03)
	_flag_mesh.mesh = flag_box
	_flag_mesh.position = Vector3(0.2, 1.5, 0.85)
	root.add_child(_flag_mesh)

	_finish_model(root)


## Adds the throwing-arm snap on top of the shared vehicle visuals.
func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	if not is_inside_tree() or _arm == null:
		return
	if _arm_time >= ARM_ANIM_TIME:
		return   # cocked and at rest: nothing to move
	_arm_time = minf(_arm_time + delta, ARM_ANIM_TIME)
	var snap: float = arm_snap(_arm_time)
	_arm.rotation.x = _arm_rest + snap * _arm_swing
	if _winch != null:
		_winch.rotation.x = _winch_rest + snap * WINCH_TURN
	if _stone != null:
		# The stone leaves the bucket just before the arm hits the stop bar and
		# lies in it again once the arm is wound back.
		_stone.visible = _arm_time < STONE_RELEASE_TIME or _arm_time >= ARM_ANIM_TIME


## Look of the shot (in-game only): the "Stone" of a user model flies as the
## projectile. It leaves the bucket STONE_RELEASE_TIME after the shot, from
## where the swinging arm holds it at that moment — until then the shot stays
## invisible and the stone in the bucket visible. Without a "Stone" mesh the
## shot keeps its fireball.
func _dress_shot(shot: SiegeShot) -> void:
	var stone: MeshInstance3D = _stone as MeshInstance3D
	if stone == null or stone.mesh == null or _arm == null or not is_inside_tree():
		return
	var arm_parent: Node3D = _arm.get_parent() as Node3D
	if arm_parent == null:
		return
	# Where the stone sits in the arm's frame, and the arm at the release angle.
	var in_arm: Vector3 = _arm.global_transform.affine_inverse() * stone.global_position
	var lifted: Transform3D = Transform3D(Basis.from_euler(Vector3(
		_arm_rest + arm_snap(STONE_RELEASE_TIME) * _arm_swing,
		_arm.rotation.y, _arm.rotation.z)), _arm.position)
	shot.stone_mesh = stone.mesh
	shot.stone_scale = stone.global_transform.basis.get_scale()
	shot.release_delay = STONE_RELEASE_TIME
	shot.release_from = arm_parent.global_transform * (lifted * in_arm)


## How far the arm has swung `time` seconds after the shot: 0 = cocked, 1 = at
## the stop bar. Accelerates up, bounces twice off the bar, eases back down.
static func arm_snap(time: float) -> float:
	if time < ARM_SNAP_TIME:
		var up: float = time / ARM_SNAP_TIME
		return up * up
	time -= ARM_SNAP_TIME
	if time < ARM_HOLD_TIME:
		var held: float = time / ARM_HOLD_TIME
		return 1.0 - 0.1 * absf(sin(held * TAU)) * (1.0 - held)
	time -= ARM_HOLD_TIME
	if time < ARM_WIND_TIME:
		return 1.0 - smoothstep(0.0, 1.0, time / ARM_WIND_TIME)
	return 0.0


## Working the catapult hardens a technician like the fire ram does (user spec
## 2026-12-12): while he serves here he is fire-, panic- and conversion-resistant.
## Only the technicians themselves, as on the ram and the crossbow flak — the
## first one pays in these instead of fire rate.
func crew_aura_for(member) -> Vector2i:
	if member == null or member.unit_kind() != &"technician":
		return Vector2i.ZERO
	return Vector2i(Unit.BUFF_FIRE_RESIST | Unit.BUFF_PANIC_RESIST
		| Unit.BUFF_CONVERT_RESIST, 0)


## How far she fires right now: FIRE_RANGE, 1 m more with a technician aboard (user spec
## 2026-11-21, TECHNICIAN_SIEGE_RANGE_BONUS).
func fire_range() -> float:
	if technician_crew_count() > 0:
		return FIRE_RANGE + Balance.TECHNICIAN_SIEGE_RANGE_BONUS
	return FIRE_RANGE


## How far she fires at `u`: fire_range(), against a golem plus +2 m for every full 10 m of its height
## (Golem.ranged_reach_bonus, user spec 2026-11-23).
func fire_range_vs(u) -> float:
	return fire_range() + Golem.ranged_reach_bonus(u)
