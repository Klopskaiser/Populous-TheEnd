class_name CrossbowFlak extends GroundVehicle

## Bolzenwerfer (named "Armbrust-Flak" until 2026-12-11; test unit, user spec
## 2026-12-11): a rapid-fire crossbow on wheels with a crew of up to 4 (1 drives,
## 2 fire). Slower than a brave (FLAK_SPEED 3.5).
##
## - Two modes: PACKED (drives at brave speed, cannot fire) and DEPLOYED (set
##   down, fires). Switching takes FLAK_DEPLOY_TIME / FLAK_PACK_TIME and happens
##   on its own: a move order packs it up first, a target in range sets it down.
## - Turret (user spec 2026-12-12): set down, the frame stays put and only the
##   crossbow swings, up to FLAK_TURRET_ARC (100 deg) to either side at
##   FLAK_TURRET_TURN_RATE. A target beyond the arc packs it up; the frame turns
##   onto it at FLAK_TURN_RATE and it sets down again. Bolts leave the muzzle in
##   front of the turret (_muzzle_along) along the crossbow (swing fire): it fires
##   once that line passes within FLAK_SWING_FIRE_OFFSET of the aim point.
## - Switch "Verankern" (anchor_held, 2026-12-12): sets it down and keeps it set
##   down until switched off, while its own crew serves it; move orders are
##   ignored, only targets within the turret's arc and range are taken.
## - Fires FlakBolts (160/min) that pierce up to 6 units on their way, fly to the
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
## Swing fire: it fires once the crossbow's line passes this close to the aim point
## (the graze radius: a graze is enough).
const SWING_FIRE_OFFSET: float = Balance.FLAK_SWING_FIRE_OFFSET
## The muzzle sits this far ahead of the axle centre (turret straight ahead).
const MUZZLE_OFFSET: float = 1.0
## The turret axis sits this far ahead of the axle centre (model: TURM_Z).
const TURRET_PIVOT_OFFSET: float = 0.62
const TURRET_ARC: float = Balance.FLAK_TURRET_ARC
## Crew slots this far further back than on the other vehicles (turret, 2026-12-12).
const CREW_RANK_SHIFT: float = -0.3
## The limbs sweep this far about the turret axis (tip radius plus the arm).
const LIMB_SWEEP_RADIUS: float = 1.05
## Line-of-fire checks are reused this long for the same target (seconds).
const LINE_CHECK_INTERVAL: float = 0.2
## At most this many candidates get a line check per target scan.
const LINE_CHECK_MAX_CANDIDATES: int = 8
## Blocked building target: close in to this distance of the footprint centre.
const BLOCKED_BUILDING_APPROACH: float = 4.0
## Driving up to a building it heads for a point this far INSIDE CLOSE_IN_RANGE. Aimed
## at exactly CLOSE_IN_RANGE it stopped a hair outside (path arrival tolerance), the
## "still beyond close-in range" check then sent it to where it already stood, every
## tick, and it never set down or fired (user bug 2026-12-13: right-click on a building).
const CLOSE_IN_MARGIN: float = 1.0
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
## Frame heading, slewed toward `facing` only while packed.
var _heading: Vector3 = Vector3.ZERO
## Turret yaw relative to the frame (rad, +- TURRET_ARC; positive = to the left).
var _turret_yaw: float = 0.0
## A target beyond the turret's arc: pack up, turn the frame onto it, set down.
var _turn_hull: bool = false
## Switch "Verankern" (user spec 2026-12-12, like the golem's "stationary"): it sets
## down and stays set down until switched off. No driving (move orders are ignored),
## only targets the turret reaches from where it stands. Cleared as soon as none of
## its own crew serves it any more.
var anchor_held: bool = false
## The point the turret aims at (last _face_point; INF = none): it aims from its own
## axis, which sits TURRET_PIVOT_OFFSET ahead of the centre that `facing` is taken from.
var _turret_aim: Vector3 = Vector3.INF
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
	# The front pair stands behind the sweep of the limbs (radius ~1 m about the
	# turret axis, TURRET_PIVOT_OFFSET ahead): 1.3 m from the axis instead of 1.1.
	crew_rank_shift = CREW_RANK_SHIFT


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


## How far it fires right now: FIRE_RANGE, FLAK_TECH_RANGE_BONUS more with a
## technician aboard (user spec 2026-12-12, like the catapult); the bolt flies as far
## (bolt_range). CLOSE_IN_RANGE stays.
func fire_range() -> float:
	return FIRE_RANGE + _tech_range_bonus()


## How far a bolt flies before it lands: FLAK_BOLT_RANGE, plus the technician bonus.
func bolt_range() -> float:
	return Balance.FLAK_BOLT_RANGE + _tech_range_bonus()


func _tech_range_bonus() -> float:
	return Balance.FLAK_TECH_RANGE_BONUS if technician_crew_count() > 0 else 0.0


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


func is_reloading() -> bool:
	return _reload_left > 0.0


# --- Ticking -------------------------------------------------------------------------

func tick(delta: float) -> void:
	_tick_mode(delta)
	_tick_magazine(delta)
	_slew_heading(delta)
	super.tick(delta)


func _tick_mode(delta: float) -> void:
	if anchor_held:
		if not _may_hold_anchor():
			anchor_held = false
		elif mode == Mode.PACKED or mode == Mode.PACKING:
			_ready_to_fire()   # sets down (a pack in progress reverses)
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


## Packed, the frame turns toward `facing` at the vehicle rate and the turret
## swings back to straight ahead. Setting down, set down and packing up the frame
## stays put; the turret follows `facing` within its arc (back to straight ahead
## while packing up).
func _slew_heading(delta: float) -> void:
	var target: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if target.length_squared() < 0.000001:
		return
	target = target.normalized()
	if _heading == Vector3.ZERO:
		_heading = target
		return
	var turret_step: float = Balance.FLAK_TURRET_TURN_RATE * delta
	if mode == Mode.PACKED:
		_turret_aim = Vector3.INF
		_turret_yaw = move_toward(_turret_yaw, 0.0, turret_step)
		var cur: float = atan2(_heading.x, _heading.z)
		var diff: float = wrapf(atan2(target.x, target.z) - cur, -PI, PI)
		var step: float = Balance.FLAK_TURN_RATE * delta
		if absf(diff) <= step:
			_heading = target
		else:
			var a: float = cur + signf(diff) * step
			_heading = Vector3(sin(a), 0.0, cos(a))
		return
	var want: float = 0.0
	if mode != Mode.PACKING:
		var dir: Vector3 = target
		if _turret_aim != Vector3.INF:
			var pivot: Vector3 = _turret_pivot()
			var to: Vector3 = Vector3(_turret_aim.x - pivot.x, 0.0, _turret_aim.z - pivot.z)
			if to.length_squared() > 0.000001:
				dir = to.normalized()
		want = clampf(_angle_off_frame(dir), -TURRET_ARC, TURRET_ARC)
	_turret_yaw = move_toward(_turret_yaw, want, turret_step)


## `facing` points from the centre; the turret remembers the point itself.
func _face_point(point: Vector3) -> void:
	super._face_point(point)
	_turret_aim = point


## Signed angle (rad) of the flat direction `dir` from the frame heading.
func _angle_off_frame(dir: Vector3) -> float:
	var head: Vector3 = _model_heading()
	return wrapf(atan2(dir.x, dir.z) - atan2(head.x, head.z), -PI, PI)


## Where the crossbow points: frame heading turned by the turret yaw.
func turret_heading() -> Vector3:
	var head: Vector3 = _model_heading()
	var a: float = atan2(head.x, head.z) + _turret_yaw
	return Vector3(sin(a), 0.0, cos(a))


func turret_yaw() -> float:
	return _turret_yaw


## Swing fire (user spec 2026-12-12): the bolt flies along the crossbow, so it may
## fire once that line (through the turret axis) passes within SWING_FIRE_OFFSET of
## `point` ahead of the turret — early in the swing at close range, only well
## aligned far out.
func _aimed_at(point: Vector3) -> bool:
	return swing_miss(point) <= SWING_FIRE_OFFSET


## How far (flat, m) the crossbow's current line passes beside `point`; INF when
## the point lies behind the turret axis.
func swing_miss(point: Vector3) -> float:
	var head: Vector3 = turret_heading()
	var pivot: Vector3 = _turret_pivot()
	var to: Vector3 = Vector3(point.x - pivot.x, 0.0, point.z - pivot.z)
	if to.dot(head) <= 0.0:
		return INF
	return absf(to.x * head.z - to.z * head.x)


## Can the turret reach `point` without turning the frame?
func _turret_reaches(point: Vector3) -> bool:
	var to: Vector3 = Vector3(point.x - position.x, 0.0, point.z - position.z)
	if to.length_squared() < 0.000001:
		return true
	return absf(_angle_off_frame(to)) <= TURRET_ARC


## True when the frame lets the turret take `point`. A point beyond the arc
## packs the flak up; packed, the frame turns (_slew_heading) until it points
## at it, then the flak may set down again.
func _frame_allows(point: Vector3) -> bool:
	if anchor_held:
		_turn_hull = false
		return _turret_reaches(point)   # held anchored: the frame never turns
	if not _turret_reaches(point):
		_turn_hull = true
	if not _turn_hull:
		return true
	if not _ready_to_drive():
		return false   # packing up first
	var to: Vector3 = Vector3(point.x - position.x, 0.0, point.z - position.z)
	if to.length_squared() > 0.000001 and absf(_angle_off_frame(to)) > AIM_TOLERANCE:
		return false   # the frame is still turning
	_turn_hull = false
	return true


## True when the flak may drive now; otherwise starts packing up (a deploy in
## progress reverses and takes only the time already spent setting down). Held
## anchored it never drives and stays set down.
func _ready_to_drive() -> bool:
	if anchor_held:
		return false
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


# --- Anchor switch -------------------------------------------------------------------

## Only its own crew can hold it anchored: at least one active (serving) member and
## not a neutral, abandoned vehicle.
func _may_hold_anchor() -> bool:
	return state != State.DEAD and not is_neutral() and active_crew_count() > 0


## Switch "Verankern". On: it stops, sets down and stays set down; false when it may
## not (nobody of its own crew serves it). Off: it stays where it is and packs up
## with the next move order.
func set_anchor_held(on: bool) -> bool:
	if not on:
		anchor_held = false
		return true
	if not _may_hold_anchor():
		return false
	anchor_held = true
	_turn_hull = false
	if state == State.MOVE:
		_clear_path()
		_set_state(State.IDLE)
	_ready_to_fire()
	return true


## Held anchored it does not drive: move orders are ignored.
func order_move(target: Vector3, queue_up: bool = false, aggressive: bool = false) -> void:
	if anchor_held:
		return
	super.order_move(target, queue_up, aggressive)


## Held anchored: can it fire at `point` from where it stands (arc and range)?
func _reachable_while_held(point: Vector3) -> bool:
	return _turret_reaches(point) and _flat_dist(position, point) <= fire_range()


# --- Targeting -----------------------------------------------------------------------

## Explicit attack order. On an enemy ground vehicle the flak cannot hit the
## machine itself: it takes the nearest crew member and keeps going through the
## crew (_focus_next_crew). Airships and anyone aboard them are out of reach.
func order_attack(enemy: Unit) -> void:
	_fire_from_here()
	attack_building = null
	_ordered_vehicle = null
	if enemy == null or not is_instance_valid(enemy):
		return
	if enemy is Airship or enemy.rides_airborne():
		return
	if enemy is CrewedVehicle and not (enemy as CrewedVehicle).has_hull_health():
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


## Never at an own building (the catapult's anti-raider shot): a bolt stops at our own
## walls and hurts nobody inside (user report 2026-12-13).
func order_attack_building(building) -> void:
	if building != null and is_instance_valid(building) and building.tribe_id == tribe_id:
		return
	_fire_from_here()
	_ordered_vehicle = null
	super.order_attack_building(building)


func order_attack_animal(a: Animal) -> bool:
	_fire_from_here()
	return super.order_attack_animal(a)


## Attack order while it is set down (user spec 2026-12-28): whatever is in range is shot
## from where it stands. Forgets a drive-up still pending from the previous target, which
## made it pack up and close in to CLOSE_IN_RANGE first.
func _fire_from_here() -> void:
	if _set_down():
		_closing_in = false


## Distance to an own building's footprint within which a melee attacker counts as
## storming it.
const STORM_MARGIN: float = 1.5


## An enemy melee unit storming one of OUR buildings (assaulting it from up to
## STORM_MARGIN off the footprint) or standing on a building cell: no target for the
## flak — the bolts would fly into our own walls (user spec 2026-12-13). Raiders inside
## are out of the world anyway (State.RAID).
func _storms_own_building(u: Unit) -> bool:
	if nav_grid != null and nav_grid.is_cell_blocked_by_building(nav_grid.world_to_cell(u.position)):
		return true
	var b = u.attack_building
	if b == null or not is_instance_valid(b) or b.tribe_id != tribe_id or u._is_ranged():
		return false
	return b.footprint_distance_to(Vector2(u.position.x, u.position.z)) <= STORM_MARGIN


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


## Combat loop: GroundVehicle. Units within aggro first (chase leashed to the aggro
## radius), otherwise an enemy building within aggro.
func _min_fire_crew() -> int:
	return MIN_FIRE_CREW


func _min_move_crew() -> int:
	return MIN_MOVE_CREW


func _unit_scan_radius() -> float:
	return aggro_radius()


func _fire_at_unit(target: Unit, delta: float) -> void:
	_shoot_unit(target, delta)


func _fire_at_building(building, delta: float) -> void:
	_shoot_point(building.center_world(), delta, true, true, building)


## Anchored it only takes a building it reaches from where it stands — in the auto scan
## AND in the re-acquisition (the latter was missing before the 2026-12-12 refactor).
func _accepts_scanned_building(building) -> bool:
	return not anchor_held or _reachable_while_held(building.center_world())


## Picked up on the move: it is driving anyway, so it closes in (CLOSE_IN_RANGE).
func _on_auto_engaged(driving: bool) -> void:
	_closing_in = driving


func _replace_ordered_target() -> bool:
	return _focus_next_crew()


func _tick_idle(delta: float) -> void:
	_closing_in = false
	super._tick_idle(delta)


## How close a target must be before it stops and fires: the full FIRE_RANGE
## when it stands, CLOSE_IN_RANGE while it is driving up to the target. Set down
## (or setting down / packing) it always fires out to FIRE_RANGE (user spec
## 2026-12-13: a unit 13 m away made it pack up and drive one metre closer).
func _attack_reach() -> float:
	return CLOSE_IN_RANGE if _closing_in and mode == Mode.PACKED else fire_range()


## True while it stands on its legs or is setting down / packing up.
func _set_down() -> bool:
	return mode != Mode.PACKED


# --- Holding the position (user spec 2026-12-13) -----------------------------------
# It shoots what it can hit from where it stands before it moves for anything: an AUTO
# unit target that walks (or is shoved) out of range or behind cover hands over to
# another unit it can hit, else to a building it can hit; only with nothing left to hit
# from here does it pack up and close in. The auto scan picks in the same order (a unit
# no bolt could reach no longer blocks a building in range). Ordered targets are still
# followed.

## The nearest enemy unit (not `exclude`) it can hit from where it stands: within
## FIRE_RANGE and with a clear line.
func _unit_hittable_here(exclude: Unit) -> Unit:
	var u: Unit = _nearest_enemy_unit(fire_range())
	if u == null or u == exclude or reach_dist_to(u) > fire_range() \
			or not _line_clear_to_unit(u):
		return null
	return u


func _building_hittable_here(building) -> bool:
	var c: Vector3 = building.center_world()
	return _flat_dist(position, c) <= fire_range() and _line_clear(c, building)


## Nearest enemy building within FIRE_RANGE that a bolt reaches from here (and, held
## anchored, within the turret arc); null when there is none.
func _building_hittable_in_range():
	if building_manager == null:
		return null
	var cands: Array = []   # [dist, building]
	for b in building_manager.buildings:
		if not is_instance_valid(b) or b.tribe_id == tribe_id or b.health <= 0 \
				or not b.is_attackable():
			continue
		var d: float = _flat_dist(position, b.center_world())
		if d <= fire_range() and _accepts_scanned_building(b):
			cands.append([d, b])
	cands.sort_custom(func(x, y): return x[0] < y[0])
	for k in range(mini(cands.size(), LINE_CHECK_MAX_CANDIDATES)):
		var b = cands[k][1]
		var c: Vector3 = b.center_world()
		if FlakBolt.line_reaches(terrain_data, nav_grid, _muzzle_toward(c), c, b):
			return b
	return null


## Auto unit `target` cannot be hit from here: swap to what can. False when there is
## nothing (it may move then).
func _hold_position_for(target: Unit) -> bool:
	if _target_ordered:
		return false
	var other: Unit = _unit_hittable_here(target)
	if other != null:
		_begin_attack(other)
		return true
	if _building_target_valid() and _building_hittable_here(attack_building):
		_end_attack()   # GroundVehicle._tick_attack fires at the building again
		return true
	var b = _building_hittable_in_range()
	if b != null:
		_end_attack()
		_set_building_target(b, true)   # an auto target: keeps the move route
		return true
	return false


## Auto scan and re-acquisition: what it can hit from here first (unit, then building),
## only then the GroundVehicle rule (nearest unit in aggro, to move up to, then a
## building in aggro).
func _engage_nearest() -> bool:
	var u: Unit = _unit_hittable_here(null)
	if u != null:
		_begin_attack(u)
		return true
	var b = _building_hittable_in_range()
	if b != null:
		_set_building_target(b, true)
		return true
	return super._engage_nearest()


## An auto-picked building it can hit (or any, once set down) yields only to a unit it
## can hit from here (before: any unit within aggro, and it packed up to drive at one
## 15 m away).
func _unit_to_leave_building_for() -> Unit:
	if _set_down() or _building_hittable_here(attack_building):
		return _unit_hittable_here(null)
	return super._unit_to_leave_building_for()


func _shoot_unit(target: Unit, delta: float) -> void:
	if _storms_own_building(target):
		_end_attack()   # now at our own walls: no longer a target (2026-12-13)
		_retarget_or_idle()
		return
	_track_target(target, delta)
	if anchor_held and not _target_ordered and not _reachable_while_held(target.position):
		# Held anchored it cannot follow an auto target that left its arc or range.
		_end_attack()
		_retarget_or_idle()
		return
	var dist: float = reach_dist_to(target)
	if dist > _attack_reach():
		if _hold_position_for(target):
			return
		# Whoever is already in range beats the chase of an AUTO target; an
		# ordered target (or the ordered vehicle's crew) is kept.
		if not _target_ordered and _due_to_scan(delta):
			var near: Unit = _nearest_enemy_unit(fire_range())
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
		if _hold_position_for(target):
			return
		# A wall (or a building) is in the way: never fire into it, move up.
		# An auto target gives way to one in range with a clear line.
		if not _target_ordered and _due_to_scan(delta):
			var other: Unit = _nearest_enemy_unit(fire_range())
			if other != null and other != target and _line_clear_to_unit(other):
				_begin_attack(other)
				return
		_in_melee = false
		_closing_in = true
		_approach(target.position, delta)
		_face_point(target.position)
		return
	_shoot_point(aim, delta, false, _track_time >= Balance.SIEGE_LEAD_MIN_TRACK, null, target.target_radius())


## Stands and fires at a fixed point; `approach` closes in on a point beyond
## the range (buildings). `may_fire` false: aim, but hold (lead not ready).
## `building`: the target building (its own footprint is no obstacle). `rim`: target radius of a big body, the
## range runs to its edge (bug found 2026-12-25: it stood in reach of a big golem and never fired).
func _shoot_point(target_pos: Vector3, delta: float, approach: bool,
		may_fire: bool = true, building = null, rim: float = 0.0) -> void:
	if _flat_dist(position, target_pos) - rim > fire_range():
		if not approach:
			return
		_in_melee = false
		_closing_in = true
		_approach(stand_off_point(position, target_pos, CLOSE_IN_RANGE - CLOSE_IN_MARGIN), delta)
		_face_point(target_pos)
		return
	if approach and _closing_in and _flat_dist(position, target_pos) > CLOSE_IN_RANGE:
		# Driving up: on to CLOSE_IN_RANGE before it sets down.
		_in_melee = false
		_approach(stand_off_point(position, target_pos, CLOSE_IN_RANGE - CLOSE_IN_MARGIN), delta)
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
	if not _frame_allows(target_pos):
		return   # beyond the turret's arc: the frame turns first
	if not _ready_to_fire():
		return   # setting down
	if _reload_left > 0.0 or ammo <= 0 or _shot_cooldown > 0.0:
		return
	if not may_fire or not _aimed_at(target_pos):
		return
	_fire(target_pos)


## Animals (plans/10p stage 3b): it sets down and shoots bolts at it (FlakBolt hits
## animals on its line); it packs up before it drives on. Like with units it closes in
## (0.9 of the range) only while driving up; standing it fires out to the full range
## (user spec 2026-12-28: at 13 m it packed up and drove closer first).
func _hunt_reach() -> float:
	return fire_range() * (0.9 if _closing_in and mode == Mode.PACKED else 1.0)


func _hunt_walk(dest: Vector3, delta: float) -> bool:
	_closing_in = true
	if not _ready_to_drive():
		_hunt_walking = false
		return true   # packing up first
	return super._hunt_walk(dest, delta)


func _hunt_in_reach(a: Animal, delta: float) -> void:
	_hunt_striking = true
	_shoot_point(a.position, delta, false)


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
	# Swing fire: the bolt leaves along the crossbow, not straight at the target
	# (_aimed_at lets it fire only when that line passes close enough).
	var head: Vector3 = turret_heading()
	var muzzle: Vector3 = _muzzle_along(head)
	var bolt: FlakBolt = FlakBolt.new()
	bolt.setup(self, muzzle, muzzle + head * maxf(_flat_dist(muzzle, target_pos), 1.0), bolt_range())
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


## Muzzle point for a shot at `aim` (the turret turns to it before firing).
func _muzzle_toward(aim: Vector3) -> Vector3:
	var pivot: Vector3 = _turret_pivot()
	var to: Vector3 = Vector3(aim.x - pivot.x, 0.0, aim.z - pivot.z)
	return _muzzle_along(to.normalized() if to.length_squared() > 0.000001 \
		else turret_heading())


## The turret axis on the ground (y = position.y).
## True when `point` stands so close to the turret axis that it is not ahead of
## the muzzle — a bolt could never reach it (MIN_RANGE, measured from the axis).
func too_close(point: Vector3) -> bool:
	return _flat_dist(_turret_pivot(), point) < MIN_RANGE


func _turret_pivot() -> Vector3:
	return position + _model_heading().normalized() * TURRET_PIVOT_OFFSET


## Muzzle point with the crossbow pointing along the flat direction `head`, at
## bolt height above the ground there.
func _muzzle_along(head: Vector3) -> Vector3:
	var muzzle: Vector3 = _turret_pivot() + head * (MUZZLE_OFFSET - TURRET_PIVOT_OFFSET)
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
	# The bolt starts at the muzzle in front of the turret (swing fire).
	var aim: Vector3 = lead_point(_muzzle_toward(target.position), target.position, _track_vel)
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
	var in_range: Array = []   # [dist, unit] within fire_range()
	var reach: float = fire_range()
	for u in cands:
		if u == null or not is_instance_valid(u) or u == self:
			continue
		if u.state == State.DEAD or u.tribe_id == tribe_id \
				or (u is CrewedVehicle and not (u as CrewedVehicle).has_hull_health()):
			continue
		if not u.is_targetable() or u.rides_airborne() or u.garrison_housed:
			continue
		if FogOfWar.veiled(tribe_id, u):
			continue
		if _storms_own_building(u):
			continue   # its bolts would only stick in our own walls (2026-12-13)
		var d: float = reach_dist_to(u)
		if d > max_range or too_close(u.position):
			continue
		if anchor_held and (d > reach or not _turret_reaches(u.position)):
			continue   # held anchored: only what it can hit from where it stands
		if d <= reach:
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
	# tools/fahrzeuge/bolzenwerfer_turm_bauen.py) when present; FlakRig moves its parts.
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
		_bow.rotation.y = _turret_yaw
		_bow.position.z = 0.1 - 0.12 * (1.0 - _recoil / RECOIL_TIME)


## Feeds the simulation state to the model's moving parts.
func _pose_rig(delta: float) -> void:
	_rig.pose_turret(_turret_yaw)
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
