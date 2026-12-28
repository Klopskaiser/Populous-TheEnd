class_name TowerBallista extends RefCounted

## The Bolzenwerfer on the rotating platform of the verstärkter Wachturm (user spec
## 2026-12-28). Not a vehicle: the tower ticks it while somebody mans it (the first two sent
## in; one alone works it at half the pace, TOWER_BALLISTA_SINGLE_RATE). Rate of fire, magazine and reload are the
## Bolzenwerfer Ausf. B's; it reaches TOWER_BALLISTA_RANGE all around, from
## TOWER_BALLISTA_MIN_RANGE on, measured from the tower's axis, and tilts down to the foot
## of the wall. Its bolts are TowerBolt: they come down at a slant and burst where they
## strike steeply.
##
## Simulation only; TowerBallistaLook shows it.

## Mounting on the platform (model metres, tools/gebaeude/modelle/wachturm2.py): how far the
## tilt axis lies ahead of the tower's axis and how high above its base, and how far the
## bolt lies above that axis.
const PIVOT_AHEAD: float = 1.45
const PIVOT_Y: float = 6.55
const BOLT_LINE: float = 0.195
## The bolt leaves this far ahead of the tilt axis.
const MUZZLE_AHEAD: float = 0.6
## Tilt limits (rad, positive = down). 88 degrees reach the foot of the wall.
const TILT_DOWN_MAX: float = 1.5358897
const TILT_UP_MAX: float = 0.35
## A steep bolt aims this high above the ground at its target (it passes through the body
## and strikes right behind it), a flat one at the chest.
const STEEP_AIM_HEIGHT: float = 0.3
## It fires once the line passes the aim point by at most this much and the tilt is right.
const FIRE_OFFSET: float = 0.35
const FIRE_TILT_ERROR: float = 0.05
const SCAN_INTERVAL: float = 0.3
const SCAN_MAX_CANDIDATES: int = 24
const LINE_MAX_CANDIDATES: int = 6

const RANGE: float = Balance.TOWER_BALLISTA_RANGE
const MIN_RANGE: float = Balance.TOWER_BALLISTA_MIN_RANGE
const MAGAZINE: int = Balance.TOWER_BALLISTA_MAGAZINE
const SHOT_INTERVAL: float = Balance.TOWER_BALLISTA_SHOT_INTERVAL
const RELOAD_TIME: float = Balance.TOWER_BALLISTA_RELOAD_TIME

var ammo: int = MAGAZINE
var reload_left: float = 0.0
## World heading of the platform (rad, 0 = +z) and tilt of the crossbow (rad, down = +).
var yaw: float = 0.0
var tilt: float = 0.0
## Seconds since the last shot, at the gunners' pace (the look cocks the crossbow with it).
var since_shot: float = 1000.0
var target = null   # untyped: may be freed

var _tower: Watchtower = null
var _cooldown: float = 0.0
var _scan_timer: float = 0.0
var _track_unit = null
var _track_pos: Vector3 = Vector3.ZERO
var _track_vel: Vector3 = Vector3.ZERO
var _track_time: float = 0.0


func _init(tower: Watchtower) -> void:
	_tower = tower


## Magazine and aim for the savegame (GameSnapshot); older saves have none.
func to_save() -> Array:
	return [ammo, reload_left, _cooldown, yaw, tilt, since_shot]


func from_save(d: Array) -> void:
	if d.size() < 6:
		return
	ammo = clampi(int(d[0]), 0, MAGAZINE)
	reload_left = float(d[1])
	_cooldown = float(d[2])
	yaw = float(d[3])
	tilt = float(d[4])
	since_shot = float(d[5])


func heading() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func is_reloading() -> bool:
	return reload_left > 0.0


## Tilt axis in the world for a platform heading.
func pivot(head: Vector3) -> Vector3:
	return _tower.center_world() + head * PIVOT_AHEAD + Vector3.UP * PIVOT_Y


## Where the bolt leaves at the present aim.
func muzzle() -> Vector3:
	var head: Vector3 = heading()
	var along: Vector3 = head * cos(tilt) + Vector3.DOWN * sin(tilt)
	var above: Vector3 = head * sin(tilt) + Vector3.UP * cos(tilt)
	return pivot(head) + above * BOLT_LINE + along * MUZZLE_AHEAD


## Pace of `gunners` people at the crossbow: firing, cocking and reloading. Pure.
static func work_rate(gunners: int) -> float:
	return 1.0 if gunners >= Balance.TOWER_BALLISTA_CREW else Balance.TOWER_BALLISTA_SINGLE_RATE


## One building tick, manned by `gunners` people; `gunner` fires (tribe, kill credit).
## The magazine's clocks run at their pace, so a second one joining speeds up at once.
func tick(gunner, delta: float, gunners: int = Balance.TOWER_BALLISTA_CREW) -> void:
	_tick_magazine(delta * work_rate(gunners))
	_scan_timer -= delta
	if _scan_timer <= 0.0 or not _target_ok(target):
		_scan_timer = SCAN_INTERVAL
		target = _pick_target()
	if target == null:
		_track_unit = null
		tilt = move_toward(tilt, 0.0, Balance.TOWER_BALLISTA_TILT_RATE * 0.5 * delta)
		return
	_track(target, delta)
	var aim: Vector3 = _lead(target)
	var c: Vector3 = _tower.center_world()
	var flat: Vector2 = Vector2(aim.x - c.x, aim.z - c.z)
	var dist: float = flat.length()
	var want_yaw: float = atan2(flat.x, flat.y) if dist > 0.05 else yaw
	yaw = wrapf(rotate_toward(yaw, want_yaw, Balance.TOWER_BALLISTA_TURN_RATE * delta), -PI, PI)
	var want_tilt: float = tilt_for(dist, aim.y - c.y)
	tilt = move_toward(tilt, want_tilt, Balance.TOWER_BALLISTA_TILT_RATE * delta)
	if reload_left > 0.0 or ammo <= 0 or _cooldown > 0.0:
		return
	var off: float = absf(angle_difference(yaw, want_yaw))
	if off > 0.5 or dist * sin(off) > FIRE_OFFSET or absf(tilt - want_tilt) > FIRE_TILT_ERROR:
		return
	_fire(gunner, c + heading() * dist + Vector3.UP * (aim.y - c.y))


## Tilt that lays the bolt's line through a point `dist` from the tower's axis and `height`
## above its base. Pure.
static func tilt_for(dist: float, height: float) -> float:
	var ahead: float = maxf(dist - PIVOT_AHEAD, 0.02)
	var down: float = PIVOT_Y - height
	var away: float = maxf(sqrt(ahead * ahead + down * down), BOLT_LINE * 2.0)
	return clampf(atan2(down, ahead) + asin(BOLT_LINE / away), -TILT_UP_MAX, TILT_DOWN_MAX)


func _tick_magazine(delta: float) -> void:
	since_shot += delta
	_cooldown = maxf(_cooldown - delta, 0.0)
	if reload_left > 0.0:
		reload_left = maxf(reload_left - delta, 0.0)
		if reload_left <= 0.0:
			ammo = MAGAZINE
			_tower._play_sfx(&"flak_reload_done")
	elif ammo < MAGAZINE and since_shot >= RELOAD_TIME:
		ammo = MAGAZINE   # a pause fills it up, like the tank's


func _fire(gunner, aim: Vector3) -> void:
	ammo -= 1
	since_shot = 0.0
	_cooldown = SHOT_INTERVAL
	if ammo <= 0:
		reload_left = RELOAD_TIME
	var from: Vector3 = muzzle()
	var bolt: TowerBolt = TowerBolt.new()
	var c: Vector3 = _tower.center_world()
	bolt.setup_from_tower(_tower, gunner, from, aim,
		RANGE - Vector2(from.x - c.x, from.z - c.z).length())
	_tower.unit_manager.register_projectile(bolt)
	_tower._play_sfx(&"flak_fire")
	if ammo <= 0:
		_tower._play_sfx(&"flak_reload")


# --- Target ---------------------------------------------------------------------------

## Someone the bolts can hit: a living, visible enemy on the ground within range. Sitting
## converts are left alone like by the rest of the crew (Watchtower._nearest_enemy).
func _target_ok(u) -> bool:
	if u == null or not is_instance_valid(u) or u.state == Unit.State.DEAD \
			or u.state == Unit.State.SIT or u.tribe_id == _tower.tribe_id:
		return false
	if u is CrewedVehicle and not (u as CrewedVehicle).has_hull_health():
		return false
	if not u.is_targetable() or u.rides_airborne() or u.garrison_housed \
			or FogOfWar.veiled(_tower.tribe_id, u):
		return false
	var c: Vector3 = _tower.center_world()
	return UnitManager.rim_dist(c, u) <= RANGE \
		and Vector2(u.position.x - c.x, u.position.z - c.z).length() >= MIN_RANGE


## The nearest one a bolt reaches (the nearest LINE_MAX_CANDIDATES are checked).
func _pick_target():
	var um: UnitManager = _tower.unit_manager
	if um == null:
		return null
	var c: Vector3 = _tower.center_world()
	var cands: Array = []
	cands.append_array(um.get_enemy_candidates(c, RANGE, _tower.tribe_id, SCAN_MAX_CANDIDATES))
	for v in um.vehicles:
		if is_instance_valid(v) and (v is Golem or v is SteamTank) and not (v in cands):
			cands.append(v)
	var near: Array = []
	for u in cands:
		if _target_ok(u):
			near.append([UnitManager.rim_dist(c, u), u])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in range(mini(near.size(), LINE_MAX_CANDIDATES)):
		if _line_clear(near[i][1]):
			return near[i][1]
	return null


func _line_clear(u: Unit) -> bool:
	var c: Vector3 = _tower.center_world()
	var head: Vector3 = Vector3(u.position.x - c.x, 0.0, u.position.z - c.z).normalized()
	var aim: Vector3 = u.position + Vector3.UP * FlakBolt.FLY_HEIGHT
	return TowerBolt.line_clear(_tower.terrain_data, _tower.nav_grid, _tower.unit_manager.building_manager,
		pivot(head), aim, _tower.footprint_rect())


func _track(u: Unit, delta: float) -> void:
	if u != _track_unit:
		_track_unit = u
		_track_pos = u.position
		_track_vel = Vector3.ZERO
		_track_time = 0.0
		return
	if delta <= 0.0:
		return
	var step: Vector3 = u.position - _track_pos
	_track_pos = u.position
	_track_time += delta
	_track_vel = _track_vel.lerp((Vector3(step.x, 0.0, step.z) / delta).limit_length(
		Balance.SIEGE_LEAD_MAX_SPEED),
		clampf(delta / minf(_track_time, Balance.SIEGE_LEAD_SMOOTH_TIME), 0.0, 1.0))


## Where to send the bolt so that it meets `u` on the move: at the chest when the bolt will
## glide on, near the ground when it will strike.
func _lead(u: Unit) -> Vector3:
	var from: Vector3 = muzzle()
	var p: Vector3 = u.position
	for i in range(2):
		p = u.position + _track_vel * (from.distance_to(p) / FlakBolt.SPEED)
	var ground: float = _tower.terrain_data.get_height(p.x, p.z) \
		if _tower.terrain_data != null else u.position.y
	var flat: float = Vector2(p.x - from.x, p.z - from.z).length()
	var steep: bool = atan2(from.y - ground - STEEP_AIM_HEIGHT, flat) > TowerBolt.GLIDE_ANGLE
	p.y = ground + (STEEP_AIM_HEIGHT if steep else FlakBolt.FLY_HEIGHT)
	return p
