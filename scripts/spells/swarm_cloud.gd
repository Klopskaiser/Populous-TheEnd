class_name SwarmCloud extends Node3D

## The insect swarm entity: lives for LIFETIME seconds, flies toward the biggest
## crowd of people and animals around it (any tribe, user spec 2026-12-11; animals
## since 2026-12-22: they count as enemies; random drift when there is none) and panics
## enemy units close to it (6 s each, refreshed while they stay near) while dealing
## damage as long as they stay in it. Animals run from it, plague animals too. Vehicles
## (steam tanks included) are not stung, only their crews; a golem is stung at her body. The caster's shaman is panic-immune but not
## damage-immune (she belongs to the caster's tribe anyway); ENEMY shamans
## shrug off the panic too (Unit.is_panic_immune) but take the damage.
## Ticked via the UnitManager projectile list.

const LIFETIME: float = Balance.SWARM_LIFETIME
const RADIUS: float = Balance.SWARM_RADIUS
const DPS: int = Balance.SWARM_DPS  # damage per second near the swarm
const DRIFT_SPEED: float = Balance.SWARM_SPEED   # 1,5 -> 3,0 (2026-12-11)
## Seconds between two course changes (plus up to REDIRECT_JITTER at random).
## Shorter than before (1,2 + 0,8 s) since 2026-12-11: at twice the speed the
## swarm would otherwise overshoot a crowd by several metres.
const REDIRECT_INTERVAL: float = 0.6
const REDIRECT_JITTER: float = 0.4
## Within this distance of the crowd's centre the pull fades out: the swarm
## circles over the crowd instead of homing onto a point.
const ARRIVE_DIST: float = 1.5
## The random part of a course change: a swerve of up to this angle (rad) off the
## current heading, not a fresh direction (user report 2026-12-12: with a fresh
## random angle every 0,6-1 s the swarm zigzagged in short hops).
const WANDER_ANGLE: float = 1.2
## How fast the flight direction turns toward the wanted course (rad/s). The
## swarm keeps its speed and flies arcs: turning circle DRIFT_SPEED / TURN_RATE
## = 1,2 m, small enough to circle inside the sting radius over a crowd.
const TURN_RATE: float = 2.5
const EFFECT_INTERVAL: float = 0.4  # panic refresh cadence
const HOVER: float = 1.4

var done: bool = false
var tribe_id: int = 0
var unit_manager: UnitManager = null
var terrain_data: TerrainData = null

var _life: float = LIFETIME
var _drift: Vector3 = Vector3.ZERO
## The course the flight turns toward (unit vector; zero before the first pick).
var _heading_goal: Vector3 = Vector3.ZERO
var _redirect: float = 0.0
var _effect_timer: float = 0.0
var _damage_timer: float = 1.0
var _age: float = 0.0
var _look: SwarmLook = null
## Centre of the crowd it heads for (Vector3.INF: none, random drift).
var crowd_target: Vector3 = Vector3.INF


func setup(p_tribe_id: int, at: Vector3, p_unit_manager: UnitManager,
		p_terrain_data: TerrainData) -> void:
	tribe_id = p_tribe_id
	position = at
	unit_manager = p_unit_manager
	terrain_data = p_terrain_data


func tick(delta: float) -> void:
	if done:
		return
	_life -= delta
	_age += delta
	if _life <= 0.0:
		done = true
		return
	_tick_drift(delta)
	if _look != null:
		_look.step(position, _drift, _age, _life)
	_effect_timer -= delta
	if _effect_timer <= 0.0:
		_effect_timer = EFFECT_INTERVAL
		_panic_nearby()
	_damage_timer -= delta
	if _damage_timer <= 0.0:
		_damage_timer = 1.0
		_sting_nearby()


func _tick_drift(delta: float) -> void:
	_redirect -= delta
	if _redirect <= 0.0:
		_redirect = REDIRECT_INTERVAL + randf() * REDIRECT_JITTER
		# Same two randf() per course change as before: the test RNG stream stays put.
		var angle: float = randf() * TAU
		if _drift.length_squared() > 0.000001:
			angle = atan2(_drift.z, _drift.x) + (angle / TAU * 2.0 - 1.0) * WANDER_ANGLE
		var heading: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		crowd_target = find_crowd(unit_manager, position)
		if crowd_target != Vector3.INF:
			var to: Vector3 = Vector3(crowd_target.x - position.x, 0.0, crowd_target.z - position.z)
			var pull: float = Balance.SWARM_SEEK_PULL * clampf(to.length() / ARRIVE_DIST, 0.0, 1.0)
			if to.length_squared() > 0.000001:
				heading = (to.normalized() * pull + heading * (1.0 - pull)).normalized()
		_heading_goal = heading
		if _drift.length_squared() <= 0.000001:
			_drift = heading * DRIFT_SPEED   # first pick: straight off at full speed
	_drift = steer(_drift, _heading_goal, TURN_RATE * delta)
	position += _drift * delta
	var inside: Vector2 = TerrainData.clamp_into_world(
		terrain_data, position.x, position.z)
	# At the world's edge the course turns back inside (mirrored), the flight
	# follows in an arc instead of scraping along the rim.
	if inside.x != position.x and signf(_heading_goal.x) == signf(inside.x - position.x) * -1.0:
		_heading_goal.x = -_heading_goal.x
	if inside.y != position.z and signf(_heading_goal.z) == signf(inside.y - position.z) * -1.0:
		_heading_goal.z = -_heading_goal.z
	position.x = inside.x
	position.z = inside.y
	if terrain_data != null:
		position.y = terrain_data.get_height(position.x, position.z) + HOVER


## `velocity` turned toward the direction `goal` by at most `max_turn` radians,
## at unchanged speed (zero goal: unchanged). Static and free of side effects.
static func steer(velocity: Vector3, goal: Vector3, max_turn: float) -> Vector3:
	if goal.length_squared() <= 0.000001 or velocity.length_squared() <= 0.000001:
		return velocity
	var now: float = atan2(velocity.z, velocity.x)
	var diff: float = wrapf(atan2(goal.z, goal.x) - now, -PI, PI)
	var a: float = now + clampf(diff, -max_turn, max_turn)
	var speed: float = Vector2(velocity.x, velocity.z).length()
	return Vector3(cos(a) * speed, 0.0, sin(a) * speed)


## Centre of the biggest crowd of people and animals within SWARM_SEEK_RADIUS of `at`, or
## Vector3.INF when no crowd (SWARM_SEEK_MIN_UNITS in the sting radius) is there.
## Any tribe counts (user spec 2026-12-11). Up to SWARM_SEEK_SAMPLES of them
## (every n-th of the query's unordered result) are tried as crowd centres; the
## winner's neighbours in the sting radius give the centre. Static and free of
## side effects.
static func find_crowd(um: UnitManager, at: Vector3) -> Vector3:
	if um == null:
		return Vector3.INF
	var people: PackedVector3Array = PackedVector3Array()
	for u in um.get_units_in_radius(at, Balance.SWARM_SEEK_RADIUS):
		if is_person(u):
			people.append(u.position)
	for a in AnimalHarm.near(at, Balance.SWARM_SEEK_RADIUS):
		people.append(a.position)
	if people.size() < Balance.SWARM_SEEK_MIN_UNITS:
		return Vector3.INF
	var step: int = maxi(1, int(ceil(float(people.size()) / float(Balance.SWARM_SEEK_SAMPLES))))
	var best_count: int = 0
	var best_centre: Vector3 = Vector3.INF
	var r2: float = RADIUS * RADIUS
	for i in range(0, people.size(), step):
		var c: Vector3 = people[i]
		var sum: Vector3 = Vector3.ZERO
		var n: int = 0
		for v in people:
			var dx: float = v.x - c.x
			var dz: float = v.z - c.z
			if dx * dx + dz * dz <= r2:
				sum += v
				n += 1
		if n > best_count:
			best_count = n
			best_centre = sum / float(n)
	if best_count < Balance.SWARM_SEEK_MIN_UNITS:
		return Vector3.INF
	return best_centre


## A person the swarm is drawn to: a living unit on foot — no golem, vehicle or flier.
static func is_person(u: Unit) -> bool:
	return u != null and u.state != Unit.State.DEAD and not u.flies \
		and not (u is Golem) and not (u is CrewedVehicle)


func _panic_nearby() -> void:
	if unit_manager == null:
		return
	for u in unit_manager.get_units_in_radius(position, RADIUS):
		if u.state == Unit.State.DEAD or u.tribe_id == tribe_id:
			continue
		u.start_panic(position)   # panic-immune units (shamans) ignore this
	AnimalHarm.scare_in_radius(position, RADIUS)


func _sting_nearby() -> void:
	if unit_manager == null:
		return
	for u in unit_manager.get_units_touching(position, RADIUS):
		if u.state == Unit.State.DEAD or u.tribe_id == tribe_id or u is CrewedVehicle:
			continue
		u.note_harm(self)   # kill statistics: the sting counts for the caster
		u.take_damage(DPS)
	AnimalHarm.damage_in_radius(position, RADIUS, DPS)   # animals are stung too (plans/10p stage 2)


func _ready() -> void:
	SpellAudio.play_effect(self, &"swarm", global_position)
	# Buzzing follows the cloud; released automatically when it is freed.
	SpellAudio.start_loop(self, &"spell_swarm_loop")
	# The look (2026-12-11, replaces seven placeholder spheres): see SwarmLook.
	_look = SwarmLook.create(RADIUS, HOVER, get_instance_id())
	add_child(_look)
	_look.step(position, _drift, _age, _life)
