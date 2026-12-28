class_name TowerBolt extends FlakBolt

## Bolt of the ballista on the verstärkter Wachturm (user spec 2026-12-28). It comes DOWN
## from the platform on a straight sloped line (FlakBolt.SPEED along the line). What it
## passes on the way takes the normal hits of a FlakBolt. Once it is down at chest height
## the angle to the ground decides:
## - flat (at most TOWER_BOLT_GLIDE_ANGLE): it levels out and glides on over the ground to
##   the end of the range, exactly like the Bolzenwerfer's bolt;
## - steeper: it strikes the ground where it was going and bursts there: BURST_DAMAGE to
##   everybody within BURST_RADIUS it has not hit yet, with the hit reaction of a direct
##   hit (_react), and that is its end.
##
## The own tower never stops it. Another building does when the bolt is below its top.
## `shooter` is the first gunner (a Unit: tribe, services and kill credit).

const GLIDE_ANGLE: float = Balance.TOWER_BOLT_GLIDE_ANGLE
const BURST_RADIUS: float = Balance.TOWER_BOLT_BURST_RADIUS
const BURST_DAMAGE: int = Balance.TOWER_BOLT_BURST_DAMAGE
## A line that never meets the ground (off the disc's edge) ends this far past the range.
const OVERSHOOT: float = 6.0

## Coming down on the sloped line; false = gliding (FlakBolt._advance).
var descending: bool = true
## Where it burst (Vector3.INF = it did not); for the tests.
var burst_at: Vector3 = Vector3.INF
## The tower it was fired from (untyped: may be freed mid-flight).
var home_tower = null

## Height change per metre of flat travel.
var _slope: float = 0.0
var _home_rect: Rect2i = Rect2i()


## `from` = the ballista (world), `aim` = the point the line goes through. `p_range` =
## flat length of the flight if it glides.
func setup_from_tower(tower, gunner, from: Vector3, aim: Vector3, p_range: float) -> void:
	setup(gunner, from, aim, p_range)
	home_tower = tower
	shooter_tribe = tower.tribe_id
	_home_rect = tower.footprint_rect()
	var flat: float = Vector2(aim.x - from.x, aim.z - from.z).length()
	_slope = (aim.y - from.y) / maxf(flat, 0.001)
	_pitch = atan(_slope)
	_orient()


func tick(delta: float) -> void:
	if done:
		return
	var remaining: float = SPEED * delta
	while remaining > 0.0 and not done:
		var step: float = minf(SAMPLE_STEP, remaining)
		remaining -= step
		# SPEED counts along the line: a steep bolt covers little ground.
		_advance(step * cos(atan(_slope)) if descending else step)


func _advance(step: float) -> void:
	if not descending:
		super._advance(step)
		return
	var was: Vector3 = position
	var ground_was: float = _ground(was)
	_travel += step
	position += Vector3(_dir.x * step, _slope * step, _dir.z * step)
	var ground: float = _ground(position)
	if _strikes_building():
		_hit_units(was, position)
		done = true
		return
	if position.y <= ground + FLY_HEIGHT and _slope <= 0.0:
		var rise: float = (ground - ground_was) / maxf(step, 0.001)
		if step > 0.0 and atan(rise) - atan(_slope) <= GLIDE_ANGLE:
			descending = false
			position.y = maxf(position.y, ground + FLY_HEIGHT)
			_glide_y = position.y
			_hit_units(was, position)
			if _mesh != null:
				_orient()
			return
	if position.y <= ground:
		# Back up the line to the ground, so the burst sits on it.
		var drop: float = was.y - ground_was
		var sink: float = drop - (position.y - ground)
		position = was.lerp(position, clampf(drop / maxf(sink, 0.0001), 0.0, 1.0))
		position.y = _ground(position)
		_hit_units(was, position)
		_burst()
		done = true
		return
	_hit_units(was, position)
	if _travel >= max_range + OVERSHOOT:
		done = true
	if _mesh != null:
		_orient()


func _ground(at: Vector3) -> float:
	return terrain_data.get_height(at.x, at.z) if terrain_data != null else 0.0


## A bolt high above a golem or a steam tank flies over it; the rest is FlakBolt's rule.
func _consider(u, a: Vector3, seg: Vector2, seg_len: float, radius: float, found: Array) -> void:
	if radius > 0.0 and is_instance_valid(u) and minf(a.y, position.y) > u.position.y + body_height(u):
		return
	super._consider(u, a, seg, seg_len, radius, found)


## Height of a big body above its feet.
static func body_height(u) -> float:
	return (u as Golem).height_m() if u is Golem else 2.6


## True when the descending bolt is inside a building (not the own tower) and below its top;
## an enemy building takes the bolt's building damage.
func _strikes_building() -> bool:
	var b = building_in_line(nav_grid, building_manager, position, _home_rect)
	if b == null:
		return false
	if b.tribe_id != shooter_tribe and b.is_attackable():
		b.take_damage(Weather.ranged_damage(BUILDING_DAMAGE), Building.DMG_RANGED)
	return true


## The building whose body holds the point `at`; the one on `home` does not count.
static func building_in_line(nav: NavGrid, manager, at: Vector3, home: Rect2i):
	if nav == null or manager == null:
		return null
	var cell: Vector2i = nav.world_to_cell(at)
	if home.has_point(cell) or not nav.is_cell_blocked_by_building(cell):
		return null
	for i in manager.building_indices_touching(at, 0.5):
		var b = manager.buildings[i]
		if is_instance_valid(b) and b.health > 0 and b.footprint_rect().has_point(cell) \
				and at.y < b.center_world().y + b.shot_height():
			return b
	return null


## Does a bolt from `from` come down to `aim` without meeting a slope or a building first?
## (The ballista asks before it fires.)
static func line_clear(td: TerrainData, nav: NavGrid, manager, from: Vector3, aim: Vector3,
		home: Rect2i) -> bool:
	var length: float = Vector2(aim.x - from.x, aim.z - from.z).length()
	var steps: int = maxi(int(ceil(length / 0.5)), 1)
	for i in range(1, steps):
		var p: Vector3 = from.lerp(aim, float(i) / float(steps))
		if td != null and p.y < td.get_height(p.x, p.z):
			return false
		if building_in_line(nav, manager, p, home) != null:
			return false
	return true


## The bolt strikes the ground: everybody within BURST_RADIUS takes BURST_DAMAGE and the
## reaction of a direct hit, away from the impact. Who was hit in flight is spared. Friendly
## fire is halved like every bolt's; a golem or a steam tank only takes the damage.
func _burst() -> void:
	burst_at = position
	ImpactBurst.spawn(self, position, ImpactBurst.Style.STONE, 0.4, terrain_data)
	if path_service == null:
		return
	var struck: Array = []
	for u in path_service.get_units_in_radius(position, BURST_RADIUS):
		if not (u is CrewedVehicle or u is Golem or u is SteamTank):
			struck.append(u)
	if path_service is UnitManager:
		for v in (path_service as UnitManager).vehicles:
			if is_instance_valid(v) and (v is Golem or v is SteamTank) \
					and UnitManager.rim_dist(position, v) <= BURST_RADIUS:
				struck.append(v)
	for u in struck:
		if not is_instance_valid(u) or u.state == Unit.State.DEAD or u.rides_airborne() \
				or u.garrison_housed or _touched.has(u.get_instance_id()):
			continue
		if absf(u.position.y - position.y) > FLY_HEIGHT + HIT_HEIGHT:
			continue   # whirled high above, or on another ledge
		_touched[u.get_instance_id()] = true
		var own: bool = u.tribe_id == shooter_tribe
		u.take_damage(_hull_damage(u, Unit.projectile_damage(Weather.ranged_damage(BURST_DAMAGE), own)),
			_attacker())
		if u is Golem or u is SteamTank or u.state == Unit.State.DEAD:
			continue
		var away: Vector3 = Vector3(u.position.x - position.x, 0.0, u.position.z - position.z)
		_react(u, away if away.length_squared() > 0.01 else _dir)
	for beast in AnimalHarm.near(position, BURST_RADIUS):
		if not _touched.has(beast.get_instance_id()):
			_touched[beast.get_instance_id()] = true
			AnimalHarm.hurt(beast, Weather.ranged_damage(BURST_DAMAGE), _attacker(), position)
	if not struck.is_empty():
		_emit_hit(position)


## A steam tank takes half from bolts. It tells by the attacker, and here that is a gunner:
## for a firewarrior it halves already.
func _hull_damage(u, amount: int) -> int:
	var by = _attacker()
	if not (u is SteamTank) or (by != null and by.unit_kind() == &"firewarrior"):
		return amount
	return maxi(1, int(round(float(amount) * Balance.STEAM_TANK_RANGED_DAMAGE_MULT)))


func _orient() -> void:
	if descending:
		rotation = Vector3(-_pitch, atan2(_dir.x, _dir.z), 0.0)
	else:
		super._orient()
