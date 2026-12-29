class_name SteamTank extends GroundVehicle

## Dampfpanzer (Paket 3, user spec 2026-12-20 night): the steam tanks of the
## Dampfmaschinenhalle (SteamFactory). Two kinds share this class: the Bolzenpanzer
## (SteamTankCrossbow, a rapid-fire crossbow) and the Kanonenpanzer (SteamTankCannon,
## an iron-ball cannon). Unlike every other crewed vehicle the tank ITSELF is the target:
##
## - Crew: exactly STEAM_TANK_CREW (4) technicians, nobody else boards
##   (accepts_crew_unit). Without all four it neither drives nor fires. A boarded
##   technician is housed inside (removed from the world like a workshop worker,
##   houses_crew): it cannot be hit, converted or touched by spells. Every way out
##   (button "Techniker aussteigen", a new order, the vehicle changing hands) runs
##   through remove_crew, which puts it back beside the hull.
## - Hit points and three destruction stages like a building (has_hull_health): the
##   stage shows as flames like the fire ram's lives; at 0 HP it explodes
##   (CrewedVehicle._death_blast) and the crew is hurled out with lethal damage. Out of
##   combat a crewed tank repairs itself (_tick_regen, user spec 2026-12-21); its own
##   shots never hurt it (take_damage, take_stage_hit, ignite skip `self`).
## - Attackable like a golem by every unit (is_targetable), at most
##   STEAM_TANK_MAX_MELEE melee attackers at once. Firewarriors and bolts do half
##   damage; a fire-ram burst, a catapult stone or a cannon ball costs one stage
##   (one stage per impact, STAGE_SAME_IMPACT). A golem that crushes vehicles (the
##   giants, Golem.crushes_vehicle) costs it one stage with every blow and step and
##   no hit points on top (user spec 2026-12-29); smaller golems hit it with their
##   normal damage. Against golems the tank does double damage (Golem.take_damage).
## - Drives (STEAM_TANK_SPEED) and fires at the same time: the turret swings within
##   turret_arc of the hull and takes the nearest enemy in range while the tank
##   follows its route; standing, it turns the hull toward a target beyond the arc.
## - Tramples: STEAM_TANK_TRAMPLE_DPS to enemy foot units under the hull. It does
##   not collide with units (push-immune, units do not stop it), but with buildings
##   (vehicle grid) and other vehicles (big-body separation).
##
## The subclasses set the weapon numbers in _init and implement _fire_shot and the
## model's moving parts.

const CREW: int = Balance.STEAM_TANK_CREW
## Stage hits closer together than this (s) belong to one impact: a catapult stone's
## shockwave and its lava puddle, a fire-ram burst re-checked every 0.2 s.
const STAGE_SAME_IMPACT: float = 0.6
const STAGES: int = 3
## The turret fires once it points this close (rad) at the aim point.
const AIM_TOLERANCE: float = 0.07
## While driving up to a target it closes in this far inside its range (1.5 until
## 2026-12-21; since then range - 1 m like the attack-move rule).
const CLOSE_IN_MARGIN: float = Balance.ATTACK_MOVE_RANGE_MARGIN
## Sample distance along a straight line (m) and the angles (rad) tried when backing off.
const STRAIGHT_STEP: float = 0.5
const BACK_OFF_ANGLES: Array[float] = [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8]
## Line-of-fire checks are cached this long for the same target (s).
const LINE_CHECK_INTERVAL: float = 0.25
## Opportunistic targets (on the move) are re-picked at this interval (s).
const OPPORTUNITY_SCAN: float = 0.3
## Units the trample reaches: this far beyond the hull's half width / length.
const TRAMPLE_MARGIN: float = 0.2
## Dismounted crew stand this far beside the hull edge.
const DISMOUNT_GAP: float = 0.8
## Smoke: a shot keeps it black this long past the shot interval; heat eases in/out.
const SMOKE_FIRE_HOLD: float = 0.8
const SMOKE_HEAT_UP: float = 4.0
const SMOKE_HEAT_DOWN: float = 0.8

## Per-kind knobs (subclass _init).
## The cannon shoots at airships like the catapult (user spec 2026-12-20 spät): the
## hull is the target (deck crew is swapped for it, _hull_for), the shot bursts in
## the air at the hull (SiegeShot.air_shot).
var hits_airships: bool = false
## The cannon also bombards vehicles directly like the catapult (user spec 2026-12-21):
## catapults, rams, Bolzenwerfer — not just their crew. Manned ones only (an empty
## vehicle is neutral and capturable, CrewedVehicle.auto_attackable).
var hits_vehicles: bool = false
var turret_arc: float = PI
var fire_range_m: float = 13.0
## Extra range per full 10 m of a golem's height (the cannon only, user spec 2026-12-25).
var golem_reach_step: float = 0.0
var min_range: float = 0.5
var magazine: int = 1
var shot_interval_s: float = 1.0
var reload_time_s: float = 3.0
var board_cost: int = 4
## Turret axis this far ahead of the hull centre; muzzle this far ahead of the axis.
var turret_pivot_offset: float = 0.0
var muzzle_reach: float = 1.0
## Height of the muzzle above the ground (aim and elevation).
var muzzle_height: float = 1.6
## Flat speed of the projectile (lead).
var projectile_speed: float = 40.0
## Whether a shot needs a clear line (bolts fly flat; the cannon ball arcs).
var needs_line: bool = true
var model_path: String = ""

var ammo: int = 1
var _reload_left: float = 0.0
var _shot_cooldown: float = 0.0
var _since_shot: float = 100.0
## Smoke heat 0 (standing) .. 1 (driving/firing), eased (SteamTankParts.tick_smoke).
var _smoke_heat: float = 0.0
## Slewed hull heading (the model and the turret arc follow it); `facing` is the goal.
var _heading: Vector3 = Vector3.ZERO
## Turret yaw relative to the hull (+ = towards +x of the heading frame, FlakRig sign).
var _turret_yaw: float = 0.0
## Driving backwards (user spec 2026-12-21): the hull then points against the way it
## goes. Chosen per step in _slope_speed, held at least STEAM_TANK_DRIVE_HOLD seconds.
var reversing: bool = false
var _drive_hold: float = 0.0
var _drove: bool = false
## Gun elevation (rad, + = up), clamped to the model's -15 .. +10 deg.
var _elevation: float = 0.0
## Point the turret tracks this tick (INF = back to straight ahead).
var _gun_aim: Vector3 = Vector3.INF
## Target the gun engages this tick (unit or building; null = none).
var _gun_target = null
## Opportunistic target while not attacking (driving or standing idle).
var _opportunity: Unit = null
## Enemy building the gun takes on the way when no unit is in reach (untyped: freed).
var _opportunity_building = null
var _opportunity_timer: float = 0.0
var _closing_in: bool = false
## Attack-move: the current auto target was reached (stood in range) at least once.
var _hold_reached: bool = false
var _line_ok: bool = true
var _line_key: int = 0
var _line_timer: float = 0.0
var _track_unit: Unit = null
var _track_pos: Vector3 = Vector3.ZERO
var _track_vel: Vector3 = Vector3.ZERO
var _track_time: float = 0.0
var _trample_timer: float = 0.0
var _last_stage_hit: float = -100.0
var _clock: float = 0.0
var _seen_fire_keys: Dictionary = {}

## Model parts (both kinds): steam engine on the hull, turret and gun.
var _turret_node: Node3D = null
var _elevation_node: Node3D = null
var _elevation_rest_x: float = 0.0
var _turret_rest_y: float = 0.0
var _engine_angle: float = 0.0
var _engine_speed: float = 0.0
var _visual_last_pos: Vector3 = Vector3.ZERO
var _parts: SteamTankParts = null


func _init() -> void:
	super()
	speed = Balance.STEAM_TANK_SPEED
	base_speed = Balance.STEAM_TANK_SPEED
	max_crew = CREW
	min_move_crew = CREW
	min_fire_crew = CREW
	board_range = 3.0
	crew_rank_shift = 0.0


## The subclass sets its hit points through this (after super()).
func _set_hull_health(hp: int) -> void:
	max_health = hp
	health = hp


# --- Identity hooks ---------------------------------------------------------------

func has_hull_health() -> bool:
	return true


func houses_crew() -> bool:
	return true


func is_targetable() -> bool:
	return state != State.DEAD


## Attack-move and the idle scan (user spec 2026-12-21; until then it never stopped on
## the move): on an attack-move it drives up to range - 1 m of the nearest target, stands
## until the target is dead or out of range, then carries on along its route (_engage_point).
## On a plain move it does not stop; the gun takes the passing enemies (_tick_gun).
func _engage_on_sight(delta: float) -> bool:
	if state == State.MOVE and not move_aggressive:
		return false
	return super._engage_on_sight(delta)


## Attackable even while unmanned (it is a target like a golem, not a crew carrier).
func auto_attackable() -> bool:
	return state != State.DEAD


## Drives through foot units (user spec: no collision with units, only with buildings
## and vehicles — those stay with the vehicle grid and the big-body separation).
func passes_foot_units() -> bool:
	return true


func explodes_on_destruction() -> bool:
	return true


## The fire ram's blast distances, counted from the hull's edges instead of its centre (user spec
## 2026-12-21: before, the 2 / 4 / 1,5 m lay almost wholly inside the tank). Cannon tank: 3,85 m ahead,
## 5,85 m behind, 2,8 m to each side.
func blast_reach() -> Vector3:
	return Vector3(chassis_half_length + BLAST_FRONT, chassis_half_length + BLAST_BACK,
		chassis_half_width + BLAST_HALF_WIDTH)


## Another vehicle is hit as soon as its hull reaches into the blast, not only its centre: friendly fire
## and other tanks included (each takes one fire hit, CrewedVehicle._death_blast).
func _blast_body_margin(u: Unit) -> float:
	return CrewedVehicle.body_radius(u) if u is CrewedVehicle else 0.0


func _blast_widest_body() -> float:
	return Balance.SIEGE_SEPARATION   # the widest vehicle body (2,8 m), generous: it only widens the query


## A finished tank waits at the hall for its technicians: no self-destruction.
func destroys_when_uncrewed() -> bool:
	return false


func build_wood() -> int:
	return board_cost


func aggro_radius() -> float:
	return fire_range() + Balance.STEAM_TANK_AGGRO_MARGIN


func fire_range() -> float:
	return fire_range_m


## How far it fires at `u` (to the rim of a golem's target circle): farther at a big golem with the cannon.
func fire_range_vs(u) -> float:
	return fire_range() + _golem_bonus(u)


func _golem_bonus(u) -> float:
	return Golem.ranged_reach_bonus(u, golem_reach_step) if golem_reach_step > 0.0 else 0.0


func reload_time() -> float:
	return reload_time_s


func shot_interval() -> float:
	return shot_interval_s


func is_reloading() -> bool:
	return _reload_left > 0.0


func max_melee_attackers() -> int:
	return Balance.STEAM_TANK_MAX_MELEE


func melee_slot_count() -> int:
	return Balance.STEAM_TANK_MAX_MELEE


## Melee attackers stand at the hull edge, shots hit the hull.
func target_radius() -> float:
	return chassis_half_width + 0.3


func body_hit_radius() -> float:
	return chassis_half_width


func pick_size_m() -> Vector2:
	return Vector2(chassis_half_width * 2.0 + 0.4, 2.4)


## Only technicians board (user spec), and never the crew of an enemy tank that is manned.
func accepts_crew_unit(unit) -> bool:
	return unit != null and is_instance_valid(unit) and unit.unit_kind() == &"technician"


## Self-repair out of combat (user spec 2026-12-21; until then damage stayed like on a
## building): STEAM_TANK_REGEN_DELAY seconds without a hit, a shot of its own or a trample
## hit, then STEAM_TANK_REGEN_RATE HP per second — only with crew aboard (an empty tank
## does not mend itself). The fire stages go out on their own as the HP come back.
func _tick_regen(delta: float) -> void:
	if state == State.DEAD:
		return
	_no_combat_timer += delta
	if health >= max_health or health <= 0 or boarded_count() <= 0:
		_regen_frac = 0.0
		return
	if _no_combat_timer < Balance.STEAM_TANK_REGEN_DELAY:
		return
	# The dragon maid's tribe repairs twice as fast (user spec 2026-12-21, Tribe.tank_repair_mult).
	var mult: float = tribe.tank_repair_mult() if tribe != null else 1.0
	_regen_frac += Balance.STEAM_TANK_REGEN_RATE * mult * delta
	if _regen_frac >= 1.0:
		var heal: int = int(_regen_frac)
		_regen_frac -= float(heal)
		health = mini(health + heal, max_health)


func _model_heading() -> Vector3:
	return facing if _heading == Vector3.ZERO else _heading


# --- Damage --------------------------------------------------------------------------

## Hull hit. Firewarriors and bolts do half damage; catapult stones and cannon balls
## cost one stage per impact (whatever their shock damage); everything else lands as is.
## Never its own weapon (user spec 2026-12-21): a tank's own ball or bolt cannot hurt it;
## other own tanks and catapults still do (friendly fire).
func take_damage(amount: int, attacker = null) -> void:
	if state == State.DEAD or amount <= 0 or attacker == self:
		return
	if attacker != null and is_instance_valid(attacker):
		if attacker is SiegeEngine or attacker is SteamTankCannon:
			take_stage_hit(attacker)
			return
		if attacker is CrossbowFlak or attacker is SteamTankCrossbow \
				or (attacker is Unit and (attacker as Unit).unit_kind() == &"firewarrior"):
			amount = maxi(1, int(round(float(amount) * Balance.STEAM_TANK_RANGED_DAMAGE_MULT)))
	_apply_hull_damage(amount, attacker)


## Bolts already carry the armour-specific damage. Do not halve it again
## based on the shooter (a tower gunner can be any combat unit).
func take_bolt_hit(amount: int, attacker) -> void:
	if state != State.DEAD and amount > 0 and attacker != self:
		_apply_hull_damage(amount, attacker)


## One destruction stage (a third of the hit points), at most one per impact.
func take_stage_hit(attacker = null) -> void:
	if state == State.DEAD or attacker == self:
		return
	if _clock - _last_stage_hit < STAGE_SAME_IMPACT:
		return
	_last_stage_hit = _clock
	_apply_hull_damage(stage_health(), attacker)


## Hit points of one destruction stage.
func stage_health() -> int:
	return int(ceil(float(max_health) / float(STAGES)))


func _apply_hull_damage(amount: int, attacker) -> void:
	var stage_before: int = destruction_stage()
	health -= amount
	_no_combat_timer = 0.0
	if attacker != null and is_instance_valid(attacker):
		# Fire reaches the hull with its source as the attacker (lava, fireball, volcano:
		# spell nodes, not units; user report 2026-12-21): only a unit is remembered,
		# the tribe credit (note_harm) takes any source.
		if attacker is Unit:
			last_attacker = attacker
		note_harm(attacker)
	if health <= 0:
		health = 0
		_destroy_vehicle(true)
		return
	if destruction_stage() > stage_before:
		_play_sfx(&"siege_burning")


## 0 = whole, 1 / 2 = burning small / big, 3 = destroyed (0 HP).
func destruction_stage() -> int:
	if health <= 0:
		return STAGES
	var lost: float = 1.0 - float(health) / float(maxi(max_health, 1))
	return clampi(int(floor(lost * float(STAGES) + 0.0001)), 0, STAGES - 1)


## Fire spells, lava, fireball bolts and the fire ram's flames: one stage per source
## and attack (the fire ram's key per burst), and never twice for one impact.
func ignite(_source_pos: Vector3, source = null) -> void:
	if state == State.DEAD or source == self:
		return
	var key: String = _fire_key(source)
	if key != "":
		if _seen_fire_keys.has(key):
			return
		_seen_fire_keys[key] = true
		if _seen_fire_keys.size() > 64:
			_seen_fire_keys.clear()
	take_stage_hit(source)


## Throttle key of a fire source: per burst (fire ram) or per instance; "" for an anonymous one.
func _fire_key(source) -> String:
	if source == null or not is_instance_valid(source):
		return ""
	return source.fire_attack_key() if source.has_method("fire_attack_key") \
		else str(source.get_instance_id())


func takes_fire_from(source) -> bool:
	return source != self and not _seen_fire_keys.has(_fire_key(source))


func scorch(source_pos: Vector3, source = null) -> void:
	ignite(source_pos, source)


## A giant golem's blow or foot: one stage.
func take_crush_hit(_source_pos: Vector3 = Vector3.ZERO) -> void:
	take_stage_hit(null)


func is_burning() -> bool:
	return state != State.DEAD and destruction_stage() >= 1


func burn_fx_scale() -> float:
	return 1.4 if destruction_stage() <= 1 else 2.2


func burn_fx_height() -> float:
	return 1.6


## Destroyed (0 HP, burst, terrain): the housed crew is hurled out with lethal damage
## first, then the hull explodes (death blast).
func _destroy_vehicle(burst: bool) -> void:
	if state == State.DEAD:
		return
	_eject_crew_lethally()
	super._destroy_vehicle(burst)


func burst_into_wood() -> void:
	if state == State.DEAD:
		return
	_eject_crew_lethally()
	super.burst_into_wood()


func drown() -> void:
	if state == State.DEAD:
		return
	_eject_crew_lethally()
	super.drown()


func _eject_crew_lethally() -> void:
	var i: int = 0
	for m in crew.duplicate():
		if not is_instance_valid(m) or m.state == State.DEAD:
			continue
		m.leave_crew()   # remove_crew puts the housed member back beside the hull
		var a: float = TAU * float(i) / float(maxi(CREW, 1)) + float(get_instance_id() % 7)
		i += 1
		var away: Vector3 = Vector3(cos(a), 0.0, sin(a))
		m.take_damage(m.max_health * 10, null)
		if m.state != State.DEAD and m.state != State.THROWN:
			m.apply_lift(away, 3.0, 4.0)


# --- Crew (housed inside) -----------------------------------------------------------

func on_crew_boarded(unit) -> void:
	super.on_crew_boarded(unit)
	if not (unit in crew) or not unit.siege_boarded or not unit.in_world:
		return
	if path_service is UnitManager:
		(path_service as UnitManager).remove_from_world(unit)
	unit.position = position


## Every crew exit passes here (Unit.leave_crew): a housed member steps back into the
## world beside the hull.
func remove_crew(unit) -> void:
	super.remove_crew(unit)
	if unit == null or not is_instance_valid(unit) or unit.in_world:
		return
	if not (path_service is UnitManager):
		return
	var um: UnitManager = path_service as UnitManager
	unit.position = _dismount_spot(um)
	um.register(unit)
	unit._sync_soa_pos()


func _dismount_spot(_um: UnitManager) -> Vector3:
	var head: Vector3 = _model_heading()
	if head.length_squared() < 0.000001:
		head = Vector3(0, 0, 1)
	head = head.normalized()
	var right: Vector3 = Vector3(-head.z, 0.0, head.x)
	var k: int = crew.size()
	var side: float = -1.0 if k % 2 == 0 else 1.0
	var p: Vector3 = position + right * side * (chassis_half_width + DISMOUNT_GAP) \
		+ head * (float(k / 2) - 0.5) * 0.8
	if nav_grid != null and not nav_grid.is_cell_walkable(nav_grid.world_to_cell(p)):
		p = position - head * (chassis_half_length + DISMOUNT_GAP)
	if terrain_data != null:
		p.y = terrain_data.get_height(p.x, p.z)
	return p


## Button "Techniker aussteigen": every member steps out. Returns how many left.
func dismount_crew() -> int:
	var n: int = 0
	for m in crew.duplicate():
		if is_instance_valid(m) and m.state != State.DEAD:
			m.leave_crew()
			n += 1
	return n


## Housed members ride along: their position follows the hull (leash, saves).
func _sync_housed_crew() -> void:
	for m in crew:
		if is_instance_valid(m) and not m.in_world:
			m.position = position


## Technicians are the tank's crew, not a bonus (user spec 2026-12-21): no speed
## surcharge and no resistances for the crew inside, unlike the other vehicles.
func technician_speed_bonus() -> float:
	return 0.0


func crew_aura_for(_member) -> Vector2i:
	return Vector2i.ZERO


## Free technicians of the owner nearby that "Techniker auffüllen" would send.
func technician_fill_count() -> int:
	return technician_swap_count()


# --- Ticking --------------------------------------------------------------------------

func tick(delta: float) -> void:
	_clock += delta
	_sync_housed_crew()
	_tick_magazine(delta)
	_slew_heading(delta)
	_drive_hold = maxf(0.0, _drive_hold - delta)
	_drove = false
	super.tick(delta)
	if not _drove and _drive_hold <= 0.0 and reversing:
		# Standing again after backing up: keep the hull as it is (the way pointed
		# behind it), it does not turn round on the spot.
		reversing = false
		facing = _model_heading()
	if state != State.DEAD:
		_tick_gun(delta)
		_tick_trample(delta)


func _tick_magazine(delta: float) -> void:
	_since_shot += delta
	_shot_cooldown = maxf(_shot_cooldown - delta, 0.0)
	_line_timer -= delta
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_reload_left = 0.0
			ammo = magazine
			_on_reloaded()
	elif ammo < magazine and _since_shot >= reload_time():
		ammo = magazine   # a pause refills the magazine (like the Bolzenwerfer)


func _on_reloaded() -> void:
	pass


## The hull turns toward `facing` at STEAM_TANK_TURN_RATE; the turret follows the
## gun's aim point within the arc (straight ahead without one).
func _slew_heading(delta: float) -> void:
	var target: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if reversing:
		target = -target   # backing up: the rear points where it goes
	if target.length_squared() > 0.000001:
		target = target.normalized()
		if _heading == Vector3.ZERO:
			_heading = target
		else:
			var cur: float = atan2(_heading.x, _heading.z)
			var diff: float = wrapf(atan2(target.x, target.z) - cur, -PI, PI)
			var step: float = Balance.STEAM_TANK_TURN_RATE * delta
			if absf(diff) <= step:
				_heading = target
			else:
				var a: float = cur + signf(diff) * step
				_heading = Vector3(sin(a), 0.0, cos(a))
	var want: float = 0.0
	var want_elev: float = 0.0
	if _gun_aim != Vector3.INF:
		var pivot: Vector3 = _turret_pivot()
		var to: Vector3 = Vector3(_gun_aim.x - pivot.x, 0.0, _gun_aim.z - pivot.z)
		if to.length_squared() > 0.000001:
			want = clampf(_angle_off_hull(to.normalized()), -turret_arc, turret_arc)
			var muzzle_y: float = position.y + muzzle_height
			want_elev = clampf(atan2(_gun_aim.y - muzzle_y, to.length()),
				deg_to_rad(-15.0), deg_to_rad(10.0))
	var turret_step: float = Balance.STEAM_TANK_TURRET_TURN_RATE * delta
	_turret_yaw = move_toward(_turret_yaw, want, turret_step)
	_elevation = move_toward(_elevation, want_elev, turret_step * 0.5)


## Driving (user spec 2026-12-21): the tank only moves the way its hull points, forward
## or backward; turned across it first turns (speed x alignment), so the hull's turn
## rate STEAM_TANK_TURN_RATE really limits how fast it changes direction. The path
## step has just pointed `facing` where it goes.
func _slope_speed(slope: float) -> float:
	var move: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if move.length_squared() < 0.000001:
		return super._slope_speed(slope)
	move = move.normalized()
	_drove = true
	_pick_drive_direction(move)
	var head: Vector3 = _model_heading()
	head = Vector3(head.x, 0.0, head.z).normalized() if head.length_squared() > 0.000001 else move
	if reversing:
		head = -head
	var share: float = maxf(0.0, head.dot(move))
	if reversing:
		share *= Balance.STEAM_TANK_REVERSE_SPEED_SHARE
	return super._slope_speed(slope) * share


## Forward or backward for the way `move`. With a target for the gun: the way that keeps
## it within the turret's reach (backing off from it, the gun stays on it). Otherwise
## backward only for a short way behind the hull. Hysteresis: a choice holds a moment.
func _pick_drive_direction(move: Vector3) -> void:
	if _drive_hold > 0.0:
		return
	var head: Vector3 = _model_heading()
	if head.length_squared() < 0.000001:
		return
	head = Vector3(head.x, 0.0, head.z).normalized()
	var goal: Vector3 = _drive_goal()
	var dist: float = _flat_dist(position, goal)
	var want: bool = reversing
	var look: Vector3 = _gun_look_point()
	var decided: bool = false
	if look != Vector3.INF and dist <= Balance.STEAM_TANK_REVERSE_COMBAT_DIST:
		var to: Vector3 = Vector3(look.x - position.x, 0.0, look.z - position.z)
		if to.length_squared() > 0.01:
			to = to.normalized()
			var fwd_ok: bool = absf(_signed_angle(move, to)) <= turret_arc
			var rev_ok: bool = absf(_signed_angle(-move, to)) <= turret_arc
			if fwd_ok != rev_ok:
				want = rev_ok
				decided = true
	if not decided:
		var behind: float = head.dot(move) if not reversing else -head.dot(move)
		if behind < Balance.STEAM_TANK_REVERSE_BEHIND_DOT:
			# The way lies behind the way we drive now: turn the driving direction
			# round when the trip is short (backing), else drive forward.
			want = not reversing and dist <= Balance.STEAM_TANK_REVERSE_MAX_DIST
		elif reversing and dist > Balance.STEAM_TANK_REVERSE_MAX_DIST + 4.0:
			want = false   # a long way: no backing up across the map
	if want != reversing:
		reversing = want
		_drive_hold = Balance.STEAM_TANK_DRIVE_HOLD


## The end of the current way (path end, else the step target).
func _drive_goal() -> Vector3:
	if _path.size() > 0:
		return _path[_path.size() - 1]
	return position + Vector3(facing.x, 0.0, facing.z)


## Where the gun wants to look: its aim, else the attack target.
func _gun_look_point() -> Vector3:
	if _gun_aim != Vector3.INF:
		return _gun_aim
	if attack_target != null and is_instance_valid(attack_target) \
			and attack_target.state != State.DEAD:
		return attack_target.position
	if _building_target_valid():
		return _building_aim(attack_building)
	return Vector3.INF


static func _signed_angle(a: Vector3, b: Vector3) -> float:
	return wrapf(atan2(b.x, b.z) - atan2(a.x, a.z), -PI, PI)


func _angle_off_hull(dir: Vector3) -> float:
	var head: Vector3 = _model_heading()
	return wrapf(atan2(dir.x, dir.z) - atan2(head.x, head.z), -PI, PI)


func turret_heading() -> Vector3:
	var head: Vector3 = _model_heading()
	var a: float = atan2(head.x, head.z) + _turret_yaw
	return Vector3(sin(a), 0.0, cos(a))


func turret_yaw() -> float:
	return _turret_yaw


func _turret_pivot() -> Vector3:
	return position + _model_heading().normalized() * turret_pivot_offset


func _muzzle() -> Vector3:
	var p: Vector3 = _turret_pivot() + turret_heading() * muzzle_reach
	p.y = position.y + muzzle_height
	return p


## Can the turret point at `point` without turning the hull?
func turret_reaches(point: Vector3) -> bool:
	var to: Vector3 = Vector3(point.x - position.x, 0.0, point.z - position.z)
	if to.length_squared() < 0.000001:
		return true
	return absf(_angle_off_hull(to)) <= turret_arc


func _aimed_at(point: Vector3) -> bool:
	var pivot: Vector3 = _turret_pivot()
	var to: Vector3 = Vector3(point.x - pivot.x, 0.0, point.z - pivot.z)
	if to.length_squared() < 0.000001:
		return true
	var head: Vector3 = turret_heading()
	return absf(wrapf(atan2(to.x, to.z) - atan2(head.x, head.z), -PI, PI)) <= AIM_TOLERANCE


# --- Gun (fires on the move) ----------------------------------------------------------

## Each tick: the attack target if there is one, otherwise the nearest enemy unit in
## range (re-picked every OPPORTUNITY_SCAN) — the turret tracks it and fires once it is
## aimed. This runs in every state, so the tank fires while it drives.
func _tick_gun(delta: float) -> void:
	_gun_target = null
	_gun_aim = Vector3.INF
	if active_crew_count() < CREW:
		return
	# Hunting an animal (plans/10p stage 3b): the turret takes it once it is in range.
	if state == State.HUNT and hunt_animal != null and hunt_animal.is_alive() \
			and not hunt_animal.is_corpse() \
			and _flat_dist(position, hunt_animal.position) <= fire_range():
		_fire_at_point(hunt_animal.position)
		return
	var aim: Vector3 = Vector3.INF
	if state == State.ATTACK and _unit_target_attackable(attack_target) \
			and attack_target.tribe_id != tribe_id \
			and reach_dist_to(attack_target) <= fire_range_vs(attack_target):
		_gun_target = attack_target
	elif state == State.ATTACK and attack_target == null and _building_target_valid() \
			and _flat_dist(position, _building_aim(attack_building)) <= fire_range():
		_gun_target = attack_building
	else:
		# No target in range (driving, or still closing in on a far attack target):
		# the gun takes whatever enemy unit it passes.
		_opportunity_timer -= delta
		if _opportunity_timer <= 0.0 or not (_opportunity_ok(_opportunity)
				or _opportunity_building_ok(_opportunity_building)):
			_opportunity_timer = OPPORTUNITY_SCAN
			# Only what the turret reaches: nothing turns the hull for a passing shot.
			_opportunity = _nearest_enemy_unit(fire_range(), true)
			# No unit: an enemy building in reach (user report 2026-12-21: on a move
			# order the gun ignored the buildings it drove past).
			_opportunity_building = null if _opportunity != null \
				else _nearest_enemy_building(fire_range(), true)
		if _opportunity_ok(_opportunity):
			_gun_target = _opportunity
		elif _opportunity_building_ok(_opportunity_building):
			_gun_target = _opportunity_building
	if _gun_target == null:
		if _animal_threat != null:
			_fire_at_threat()
		return
	if _gun_target is Unit:
		_track_target(_gun_target, delta)
		aim = _lead_aim(_gun_target)
	else:
		aim = _building_aim(_gun_target)
	_gun_aim = aim
	# To the rim of a golem, like the approach: measured to her middle the tank stopped in range and never
	# fired at one of 17 m or more (bug found 2026-12-25).
	var rim: float = (_gun_target as Unit).target_radius() if _gun_target is Unit else 0.0
	if _flat_dist(position, aim) - rim > fire_range_vs(_gun_target) \
			or _flat_dist(_turret_pivot(), aim) < min_range:
		return
	if not turret_reaches(aim) or not _aimed_at(aim):
		return
	if _reload_left > 0.0 or ammo <= 0 or _shot_cooldown > 0.0:
		return
	if needs_line and not _line_clear(aim, _gun_target):
		return
	_fire(aim)


## The gun at a bare point (an animal): turret, reach, magazine and line like any shot.
func _fire_at_point(aim: Vector3) -> void:
	_gun_aim = aim
	if _flat_dist(_turret_pivot(), aim) < min_range:
		return
	if not turret_reaches(aim) or not _aimed_at(aim):
		return
	if _reload_left > 0.0 or ammo <= 0 or _shot_cooldown > 0.0:
		return
	if needs_line and not _line_clear(aim, null):
		return
	_fire(aim)


## Animals: the hull drives into range and turns to it; the gun does the rest (_tick_gun).
func _hunt_reach() -> float:
	return fire_range() * 0.9


func _hunt_in_reach(a: Animal, delta: float) -> void:
	_hunt_striking = true
	if _flat_dist(_turret_pivot(), a.position) < min_range:
		_back_off_from(a.position, delta)   # as from a unit


## An animal biting the hull while the tank drives on: the gun takes it when no enemy unit or
## building is in range (user spec 2026-12-28).
var _animal_threat: Animal = null


func defend_against_animal(a: Animal, bitten: bool) -> void:
	super.defend_against_animal(a, bitten)
	if state != State.HUNT:
		_animal_threat = a


func _fire_at_threat() -> void:
	var a: Animal = _animal_threat
	if a.state != Animal.State.FIGHT or a.foe != self or not a.is_alive() or (tribe != null and tribe.holds_fire):
		_animal_threat = null
		return
	if _flat_dist(position, a.position) <= fire_range():
		_fire_at_point(a.position)


## `u` untyped on purpose: the kept opportunity may have been freed since the last scan,
## and a freed object fails a typed parameter before is_instance_valid can catch it
## (debug battle 2026-12-21).
func _opportunity_ok(u) -> bool:
	return u != null and is_instance_valid(u) and u.state != State.DEAD \
		and u.tribe_id != tribe_id \
		and ((u.is_targetable() and not u.rides_airborne()) or _airship_target_ok(u)
			or _vehicle_target_ok(u)) \
		and reach_dist_to(u) <= fire_range_vs(u)


func _opportunity_building_ok(b) -> bool:
	return b != null and is_instance_valid(b) and b.health > 0 and b.tribe_id != tribe_id \
		and b.is_attackable() and _flat_dist(position, _building_aim(b)) <= fire_range()


## Nearest enemy building whose nearest footprint point is within `max_range` (and, with
## `in_arc`, within the turret's reach without turning the hull).
func _nearest_enemy_building(max_range: float, in_arc: bool = false):
	if building_manager == null:
		return null
	var best = null
	var best_d: float = max_range
	for b in building_manager.buildings:
		if not is_instance_valid(b) or b.tribe_id == tribe_id or b.health <= 0 \
				or not b.is_attackable():
			continue
		var aim: Vector3 = _building_aim(b)
		var d: float = _flat_dist(position, aim)
		if d > best_d or _flat_dist(_turret_pivot(), aim) < min_range:
			continue
		if in_arc and not turret_reaches(aim):
			continue
		best_d = d
		best = b
	return best


func _fire(aim: Vector3) -> void:
	_no_combat_timer = 0.0   # firing is combat: no self-repair meanwhile
	ammo -= 1
	_since_shot = 0.0
	_shot_cooldown = shot_interval()
	if ammo <= 0:
		_reload_left = reload_time()
	_fire_shot(aim)


## Subclass: launches the projectile from the muzzle at `aim`.
func _fire_shot(_aim: Vector3) -> void:
	pass


## Aim point for a building: the nearest point of its footprint, half a metre inside.
func _building_aim(b) -> Vector3:
	var c: Vector3 = b.center_world()
	var half: Vector2 = Vector2(b.footprint) * TerrainData.CELL_SIZE * 0.5
	var x: float = clampf(position.x, c.x - half.x + 0.5, c.x + half.x - 0.5)
	var z: float = clampf(position.z, c.z - half.y + 0.5, c.z + half.y - 0.5)
	var y: float = terrain_data.get_height(x, z) if terrain_data != null else c.y
	return Vector3(x, y + 1.0, z)


func _lead_aim(target: Unit) -> Vector3:
	var from: Vector3 = _muzzle()
	var d: Vector2 = Vector2(target.position.x - from.x, target.position.z - from.z)
	var v: Vector2 = Vector2(_track_vel.x, _track_vel.z)
	var s: float = projectile_speed
	var t: float = d.length() / s
	var a: float = v.dot(v) - s * s
	if a < -0.0001:
		var b: float = 2.0 * d.dot(v)
		var c: float = d.dot(d)
		var disc: float = b * b - 4.0 * a * c
		if disc >= 0.0:
			var sq: float = sqrt(disc)
			t = maxf((-b - sq) / (2.0 * a), (-b + sq) / (2.0 * a))
	var p: Vector3 = target.position + Vector3(_track_vel.x * t, 0.0, _track_vel.z * t)
	if target is Airship:
		return p   # an airship keeps its own height (the hull is hit in flight)
	var ground: float = terrain_data.get_height(p.x, p.z) if terrain_data != null \
		else target.position.y
	p.y = ground + FlakBolt.FLY_HEIGHT
	return p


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


## Would a bolt reach `aim`? Cached per target for LINE_CHECK_INTERVAL.
func _line_clear(aim: Vector3, key_obj) -> bool:
	var key: int = key_obj.get_instance_id() if key_obj != null else 0
	if key == _line_key and _line_timer > 0.0:
		return _line_ok
	_line_key = key
	_line_timer = LINE_CHECK_INTERVAL
	var building = key_obj if key_obj is Building else null
	var from: Vector3 = _muzzle()
	from.y = (terrain_data.get_height(from.x, from.z) if terrain_data != null else from.y) \
		+ FlakBolt.FLY_HEIGHT
	_line_ok = FlakBolt.line_reaches(terrain_data, nav_grid, from, aim, building)
	return _line_ok


# --- Combat loop hooks (GroundVehicle) ----------------------------------------------

func _min_fire_crew() -> int:
	return CREW


func _min_move_crew() -> int:
	return CREW


func _unit_scan_radius() -> float:
	return aggro_radius()


func _building_scan_radius() -> float:
	return fire_range() + Balance.STEAM_TANK_AGGRO_MARGIN


## Attack target: drive up to the range (closing in CLOSE_IN_MARGIN inside it), stand
## there and let the gun do the rest; a target beyond the turret arc turns the hull.
func _fire_at_unit(target: Unit, delta: float) -> void:
	if not _target_ordered and reach_dist_to(target) > aggro_radius() + _golem_bonus(target):
		_end_attack()
		_retarget_or_idle()
		return
	_engage_point(target.position, delta, target)


func _fire_at_building(building, delta: float) -> void:
	_engage_point(_building_aim(building), delta, building)


func _engage_point(point: Vector3, delta: float, key_obj) -> void:
	var dist: float = _flat_dist(position, point)
	if key_obj is Unit:
		dist = reach_dist_to(key_obj)
	# Attack-move hold (user spec 2026-12-21): an auto target that was reached and then
	# left the range is let go — the tank drives on along its route, it does not chase.
	if _hold_reached and not _target_ordered and key_obj is Unit and attack_moving() \
			and dist > fire_range_vs(key_obj):
		_hold_reached = false
		ignore_fled_target(key_obj)
		_end_attack()
		_retarget_or_idle()
		return
	# Too close for the gun (the cannon's minimum range): back off until it can fire
	# (user spec 2026-12-21: it used to drive up and stand there stuck).
	if _flat_dist(_turret_pivot(), point) < min_range:
		_closing_in = false
		_back_off_from(point, delta)
		return
	var reach: float = fire_range_vs(key_obj) - (CLOSE_IN_MARGIN if _closing_in else 0.0)
	var blocked: bool = needs_line and dist <= fire_range_vs(key_obj) and not _line_clear(
		point if not (key_obj is Unit) else _lead_aim(key_obj), key_obj)
	if dist > reach or blocked:
		_closing_in = true
		_approach(point, delta)
		return
	_closing_in = false
	_hold_reached = true
	if _has_path():
		_clear_path()
	if not turret_reaches(point):
		_face_point(point)   # the hull turns (_slew_heading); the turret follows


## Drives away from `point` until it lies STEAM_TANK_MIN_RANGE_BACKOFF beyond the minimum
## range: straight away first, else a little to either side (a building behind). The
## drive direction logic keeps the gun on the target, so it backs up.
func _back_off_from(point: Vector3, delta: float) -> void:
	var away: Vector3 = Vector3(position.x - point.x, 0.0, position.z - point.z)
	if away.length_squared() < 0.0001:
		away = -_model_heading()
	away = Vector3(away.x, 0.0, away.z).normalized()
	var want: float = min_range + Balance.STEAM_TANK_MIN_RANGE_BACKOFF
	for a in BACK_OFF_ANGLES:
		var dir: Vector3 = away.rotated(Vector3.UP, a)
		var dest: Vector3 = point + dir * want
		if terrain_data != null:
			dest.y = terrain_data.get_height(dest.x, dest.z)
		if _straight_clear(position, dest):
			_approach(dest, delta)
			return


## Orders on an enemy crewed vehicle without hit points go to its crew (like the
## Bolzenwerfer); airships are out of reach — except for the cannon (hits_airships),
## which bombards the hull like the catapult.
func order_attack(enemy: Unit) -> void:
	attack_building = null
	if enemy == null or not is_instance_valid(enemy):
		return
	if enemy is Airship or enemy.rides_airborne():
		var hull: Unit = _hull_for(enemy)
		if hits_airships and hull is Airship and hull.tribe_id != tribe_id:
			super.order_attack(hull)
		return
	if enemy is CrewedVehicle and not (enemy as CrewedVehicle).has_hull_health():
		var v: CrewedVehicle = enemy as CrewedVehicle
		if v.tribe_id == tribe_id:
			return
		if hits_vehicles and v.auto_attackable():
			super.order_attack(v)   # the cannon shoots the machine itself
			return
		var m: Unit = v.nearest_crew_target(position, tribe_id)
		if m != null:
			super.order_attack(m)
		return
	super.order_attack(enemy)


## An airship (enemy, manned) may be the cannon's target although it is a crewed
## vehicle without hit points of its own.
func _may_target_vehicle(enemy: Unit) -> bool:
	return (hits_airships and enemy is Airship) or (hits_vehicles and enemy is CrewedVehicle)


## Every lock-on goes through here: the cannon swaps a deck passenger for its hull.
func _begin_attack(enemy: Unit) -> void:
	_hold_reached = false
	super._begin_attack(_hull_for(enemy))


## True for a manned enemy ground vehicle the cannon may shoot at (airships: above).
func _vehicle_target_ok(u: Unit) -> bool:
	return hits_vehicles and u is CrewedVehicle and not (u is Airship) \
		and u.state != State.DEAD and u.tribe_id != tribe_id and u.auto_attackable()


## The enemy airship `u` rides on (cannon only), else `u` itself.
func _hull_for(u: Unit) -> Unit:
	if not hits_airships or u == null or not is_instance_valid(u) or not u.rides_airborne():
		return u
	var ship = u.siege_engine
	if ship is Airship and ship.tribe_id != tribe_id and ship.state != State.DEAD:
		return ship
	return u


## True for an enemy airship the cannon may shoot at.
func _airship_target_ok(u: Unit) -> bool:
	return hits_airships and u is Airship and u.state != State.DEAD \
		and u.tribe_id != tribe_id and u.auto_attackable()


## Nearest enemy unit in `max_range` (edge distance): foot units, golems and other
## tanks; not airship decks, tower crews or crewed vehicles without hit points.
## Units with a clear line win when the gun needs one; `in_arc` keeps only those the
## turret reaches without turning the hull.
func _nearest_enemy_unit(max_range: float, in_arc: bool = false) -> Unit:
	if path_service == null:
		return null
	var cands: Array[Unit] = path_service.get_enemy_candidates(
		position, max_range + 4.0, tribe_id, SCAN_MAX_CANDIDATES)
	if path_service is UnitManager:
		for v in (path_service as UnitManager).vehicles:
			if is_instance_valid(v) and (v is Golem or v is SteamTank
					or (hits_airships and v is Airship)
					or (hits_vehicles and v is CrewedVehicle)) and not (v in cands):
				cands.append(v)
	var best: Unit = null
	var best_d: float = INF
	var best_clear: bool = false
	for cand in cands:
		var u: Unit = _hull_for(cand)
		if u == null or not is_instance_valid(u) or u == self:
			continue
		if u.state == State.DEAD or u.tribe_id == tribe_id or FogOfWar.veiled(tribe_id, u):
			continue
		if _airship_target_ok(u) or _vehicle_target_ok(u):
			pass   # the cannon's air or vehicle target (checked below like any other)
		elif u is CrewedVehicle and not (u as CrewedVehicle).has_hull_health():
			continue
		elif not u.is_targetable() or u.rides_airborne() or u.garrison_housed:
			continue
		var d: float = reach_dist_to(u)
		if d > max_range + _golem_bonus(u) or _flat_dist(_turret_pivot(), u.position) < min_range:
			continue
		if in_arc and not turret_reaches(u.position):
			continue
		if not in_arc and is_fled_target(u):
			continue   # attack-move: it left the range, the tank drives on (the gun may still fire)
		var clear: bool = true
		if needs_line and d <= fire_range() and best_clear and d >= best_d:
			continue
		if needs_line and d <= fire_range():
			var aim: Vector3 = u.position
			aim.y = (terrain_data.get_height(aim.x, aim.z) if terrain_data != null else aim.y) \
				+ FlakBolt.FLY_HEIGHT
			var from: Vector3 = _muzzle()
			from.y = (terrain_data.get_height(from.x, from.z) if terrain_data != null else from.y) \
				+ FlakBolt.FLY_HEIGHT
			clear = FlakBolt.line_reaches(terrain_data, nav_grid, from, aim)
		if (clear and not best_clear) or (clear == best_clear and d < best_d):
			best = u
			best_d = d
			best_clear = clear
	return best


# --- Trample ----------------------------------------------------------------------------

## Flat STEAM_TANK_TRAMPLE_DPS to enemy foot units under the hull, in ticks of
## STEAM_TANK_TRAMPLE_TICK.
func _tick_trample(delta: float) -> void:
	_trample_timer -= delta
	if _trample_timer > 0.0:
		return
	_trample_timer = Balance.STEAM_TANK_TRAMPLE_TICK
	if path_service == null:
		return
	var dmg: int = maxi(1, int(round(Balance.STEAM_TANK_TRAMPLE_DPS * Balance.STEAM_TANK_TRAMPLE_TICK)))
	var head: Vector3 = _model_heading()
	if head.length_squared() < 0.000001:
		head = Vector3(0, 0, 1)
	head = head.normalized()
	var right: Vector3 = Vector3(-head.z, 0.0, head.x)
	var reach: float = Vector2(chassis_half_length, chassis_half_width).length() + TRAMPLE_MARGIN
	for u in path_service.get_units_in_radius(position, reach):
		if u == self or u.state == State.DEAD or u.tribe_id == tribe_id:
			continue
		if u is CrewedVehicle or u is Golem or u.is_airborne() or not u.is_targetable():
			continue
		var rel: Vector3 = u.position - position
		var along: float = rel.x * head.x + rel.z * head.z
		var side: float = rel.x * right.x + rel.z * right.z
		if absf(along) > chassis_half_length + TRAMPLE_MARGIN \
				or absf(side) > chassis_half_width + TRAMPLE_MARGIN:
			continue
		u.take_damage(dmg, self)
		_no_combat_timer = 0.0   # running enemies over is combat as well
	# Animals under the hull alike (plans/10p stage 2).
	for a in AnimalHarm.near(position, reach):
		if a.state == Animal.State.FLY:
			continue
		var rel_a: Vector3 = a.position - position
		if absf(rel_a.x * head.x + rel_a.z * head.z) <= chassis_half_length + TRAMPLE_MARGIN \
				and absf(rel_a.x * right.x + rel_a.z * right.z) <= chassis_half_width + TRAMPLE_MARGIN:
			AnimalHarm.hurt(a, dmg, self, position)


# --- Straight routes (user spec 2026-12-21, like the golem's) ---------------------------

## May the tank drive the straight line from `a` to `b`? Ground all the way, no water, no
## step of STEAM_TANK_STRAIGHT_MAX_STEP or more within a metre (Golem.giant_line_clear),
## and no building or parked vehicle under the hull — sampled along the centre line and
## both hull sides. Slopes the grid closes, trees and units do not stop it.
func _straight_clear(a: Vector3, b: Vector3) -> bool:
	if terrain_data == null or nav_grid == null:
		return false
	if not Golem.giant_line_clear(terrain_data, a, b, Balance.STEAM_TANK_STRAIGHT_MAX_STEP):
		return false
	var flat: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
	var dist: float = flat.length()
	var side: Vector3 = Vector3.ZERO
	if dist > 0.0001:
		side = Vector3(-flat.z, 0.0, flat.x) / dist * chassis_half_width
	var steps: int = maxi(1, int(ceil(dist / STRAIGHT_STEP)))
	# The cells under the start are never an obstacle: a tank that rolled out of the
	# factory onto its footprint, or was shoved against a wall, must drive away.
	var own: Dictionary = {}
	for off in [Vector3.ZERO, side, -side]:
		own[nav_grid.world_to_cell(a + off)] = true
	for i in range(1, steps + 1):
		var p: Vector3 = a.lerp(b, float(i) / float(steps))
		for off in [Vector3.ZERO, side, -side]:
			var cell: Vector2i = nav_grid.world_to_cell(p + off)
			if not own.has(cell) and nav_grid.is_cell_hard_blocked(cell):
				return false
	return true


## Vehicle body path: the straight line when it is clear, else the vehicle grid's path
## pulled straight (only the bends a building, the water or a cliff force are kept).
func _plan_path_to(target: Vector3, allow_partial: bool = false) -> bool:
	if _straight_clear(position, target):
		var goal: Vector3 = target
		if terrain_data != null:
			goal.y = terrain_data.get_height(goal.x, goal.z)
		_path = PackedVector3Array([goal])
		_path_index = 0
		return true
	if not super._plan_path_to(target, allow_partial):
		return false
	_path = _straighten(_path)
	_path_index = 0
	return true


## From each point on, every waypoint the tank reaches in one straight line is skipped
## (Golem._straighten with the tank's line test).
func _straighten(path: PackedVector3Array) -> PackedVector3Array:
	if path.size() < 2 or terrain_data == null:
		return path
	var out: PackedVector3Array = PackedVector3Array()
	var anchor: Vector3 = position
	var i: int = 0
	var last: int = path.size() - 1
	while i <= last:
		var far: int = i
		if _straight_clear(anchor, path[last]):
			far = last
		else:
			var lo: int = i
			var hi: int = last - 1
			while lo < hi:
				var mid: int = (lo + hi + 1) / 2
				if _straight_clear(anchor, path[mid]):
					lo = mid
				else:
					hi = mid - 1
			far = lo
		out.append(path[far])
		anchor = path[far]
		i = far + 1
	return out


## The last metres to a target (combat approach) by the same rule: a step is dropped only
## where the straight line is not clear (Unit._step_toward asks the walkability grid).
func _step_toward(point: Vector3, delta: float) -> void:
	if terrain_data == null or nav_grid == null:
		super._step_toward(point, delta)
		return
	var flat: Vector2 = Vector2(position.x, position.z)
	var to_target: Vector2 = Vector2(point.x, point.z) - flat
	if to_target.length_squared() > 0.000001:
		facing = Vector3(to_target.x, 0.0, to_target.y).normalized()
	var next: Vector2 = flat.move_toward(Vector2(point.x, point.z),
		_slope_speed(_slope_ahead(to_target)) * delta)
	var next3: Vector3 = Vector3(next.x, position.y, next.y)
	if not _straight_clear(position, next3):
		return
	position = next3
	_snap_to_ground()


# --- Visuals ---------------------------------------------------------------------------

func _create_model() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Model"
	add_child(root)
	_model = root
	var custom: Node3D = AssetLibrary.instantiate_model(model_path) if model_path != "" else null
	if custom != null:
		root.add_child(custom)
		_turret_node = custom.find_child("Turret", true, false) as Node3D
		_elevation_node = custom.find_child("Elevation", true, false) as Node3D
		if _turret_node != null:
			_turret_rest_y = _turret_node.rotation.y
		if _elevation_node != null:
			_elevation_rest_x = _elevation_node.rotation.x
		_flag_mesh = custom.find_child("Flag", true, false) as MeshInstance3D
		_parts = SteamTankParts.new()
		_parts.setup(custom, _pulley_share(), _belt_uv_per_turn(), _conrod_length())
		_setup_weapon_parts(custom)
	else:
		_build_placeholder(root)
	_finish_model(root)
	_visual_last_pos = position


## Contract numbers of the model (tools/fahrzeuge/LIESMICH.md, "Dampfpanzer").
func _pulley_share() -> float:
	return 0.5


func _belt_uv_per_turn() -> float:
	return 3.3


func _conrod_length() -> float:
	return 0.24


func _setup_weapon_parts(_custom: Node3D) -> void:
	pass


## Simple stand-in from primitives when the model file is missing.
func _build_placeholder(root: Node3D) -> void:
	var hull: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(chassis_half_width * 2.0, 1.0, chassis_half_length * 2.0)
	hull.mesh = box
	hull.material_override = _mat(C_WOOD)
	hull.position.y = 0.9
	root.add_child(hull)
	var i: int = 0
	for sx in [-1.0, 1.0]:
		for sz in [-0.6, 0.6]:
			var axle: Node3D = Node3D.new()
			axle.name = "Wheel%d" % i
			axle.position = Vector3(sx * chassis_half_width, 0.6, sz * chassis_half_length)
			root.add_child(axle)
			var wheel: MeshInstance3D = MeshInstance3D.new()
			var cyl: CylinderMesh = CylinderMesh.new()
			cyl.top_radius = 0.6
			cyl.bottom_radius = 0.6
			cyl.height = 0.2
			wheel.mesh = cyl
			wheel.material_override = _mat(C_METAL)
			wheel.rotation.z = PI * 0.5
			axle.add_child(wheel)
			i += 1
	_turret_node = Node3D.new()
	_turret_node.position = Vector3(0.0, 1.5, turret_pivot_offset)
	root.add_child(_turret_node)
	_elevation_node = Node3D.new()
	_turret_node.add_child(_elevation_node)
	var gun: MeshInstance3D = MeshInstance3D.new()
	var gun_box: BoxMesh = BoxMesh.new()
	gun_box.size = Vector3(0.25, 0.25, muzzle_reach + 0.4)
	gun.mesh = gun_box
	gun.material_override = _mat(C_METAL)
	gun.position.z = muzzle_reach * 0.5
	_elevation_node.add_child(gun)
	_flag_mesh = MeshInstance3D.new()
	var flag_box: BoxMesh = BoxMesh.new()
	flag_box.size = Vector3(0.5, 0.3, 0.03)
	_flag_mesh.mesh = flag_box
	_flag_mesh.position = Vector3(0.4, 2.4, -chassis_half_length * 0.8)
	root.add_child(_flag_mesh)


func _tick_visual(delta: float) -> void:
	super._tick_visual(delta)
	if not is_inside_tree() or state == State.DEAD:
		return
	if _turret_node != null:
		_turret_node.rotation.y = _turret_rest_y + _turret_yaw
	if _elevation_node != null:
		_elevation_node.rotation.x = _elevation_rest_x - _elevation
	_tick_engine_look(delta)
	_pose_weapon(delta)


## Engine and smoke (visual only): flywheel speed, then the chimney smoke.
func _tick_engine_look(delta: float) -> void:
	var moved: float = Vector2(position.x - _visual_last_pos.x,
		position.z - _visual_last_pos.z).length()
	_visual_last_pos = position
	# The engine runs only with the full crew aboard (it cannot drive or fire either).
	var manned: bool = not is_neutral() and active_crew_count() >= CREW
	var driving: bool = delta > 0.0 and moved / delta > 0.3
	var firing: bool = _since_shot < shot_interval() + SMOKE_FIRE_HOLD
	var want: float = 0.0
	if manned:
		want = 2.5
		if driving:
			want = -9.0 if reversing else 9.0
		if firing or _reload_left > 0.0:
			want = (-1.0 if want < 0.0 else 1.0) * maxf(absf(want), 12.0)
	_engine_speed = move_toward(_engine_speed, want,
		(18.0 if absf(want) > absf(_engine_speed) else 5.0) * delta)
	var turned: float = _engine_speed * delta
	_engine_angle = wrapf(_engine_angle + turned, 0.0, TAU * 64.0)
	# Smoke: calm while it stands manned, black and stronger driving or firing.
	var hot: float = 1.0 if manned and (driving or firing) else 0.0
	_smoke_heat = move_toward(_smoke_heat, hot,
		(SMOKE_HEAT_UP if hot > _smoke_heat else SMOKE_HEAT_DOWN) * delta)
	if _parts != null:
		_parts.pose_engine(_engine_angle)
		_parts.tick_smoke(self, delta, manned, _smoke_heat,
			visible and _model != null and _model.visible and is_inside_tree())


## Subclass: the gun's own moving parts (crossbow cycle, cannon recoil and magazine).
func _pose_weapon(_delta: float) -> void:
	pass
