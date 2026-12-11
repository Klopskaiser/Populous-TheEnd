class_name SwarmCloud extends Node3D

## The insect swarm entity: lives for LIFETIME seconds, flies toward the biggest
## crowd of people around it (any tribe, user spec 2026-12-11; random drift when
## there is none) and panics enemy units close to it (6 s each, refreshed while
## they stay near) while dealing light damage. The caster's shaman is panic-immune but not
## damage-immune (she belongs to the caster's tribe anyway); ENEMY shamans
## shrug off the panic too (Unit.is_panic_immune) but take the damage.
## Ticked via the UnitManager projectile list.

const LIFETIME: float = Balance.SWARM_LIFETIME
const RADIUS: float = Balance.SWARM_RADIUS
const DPS: int = Balance.SWARM_DPS  # light damage per second near the swarm
const DRIFT_SPEED: float = Balance.SWARM_SPEED   # 1,5 -> 3,0 (2026-12-11)
## Seconds between two course changes (plus up to REDIRECT_JITTER at random).
## Shorter than before (1,2 + 0,8 s) since 2026-12-11: at twice the speed the
## swarm would otherwise overshoot a crowd by several metres.
const REDIRECT_INTERVAL: float = 0.6
const REDIRECT_JITTER: float = 0.4
## Within this distance of the crowd's centre the pull fades out: the swarm
## circles over the crowd instead of homing onto a point.
const ARRIVE_DIST: float = 1.5
const EFFECT_INTERVAL: float = 0.4  # panic refresh cadence
const HOVER: float = 1.4

var done: bool = false
var tribe_id: int = 0
var unit_manager: UnitManager = null
var terrain_data: TerrainData = null

var _life: float = LIFETIME
var _drift: Vector3 = Vector3.ZERO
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
		var angle: float = randf() * TAU
		var heading: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		crowd_target = find_crowd(unit_manager, position)
		if crowd_target != Vector3.INF:
			var to: Vector3 = Vector3(crowd_target.x - position.x, 0.0, crowd_target.z - position.z)
			var pull: float = Balance.SWARM_SEEK_PULL * clampf(to.length() / ARRIVE_DIST, 0.0, 1.0)
			if to.length_squared() > 0.000001:
				heading = (to.normalized() * pull + heading * (1.0 - pull)).normalized()
		_drift = heading * DRIFT_SPEED
	position += _drift * delta
	var inside: Vector2 = TerrainData.clamp_into_world(
		terrain_data, position.x, position.z)
	position.x = inside.x
	position.z = inside.y
	if terrain_data != null:
		position.y = terrain_data.get_height(position.x, position.z) + HOVER


## Centre of the biggest crowd of people within SWARM_SEEK_RADIUS of `at`, or
## Vector3.INF when no crowd (SWARM_SEEK_MIN_UNITS in the sting radius) is there.
## Any tribe counts (user spec 2026-12-11). Up to SWARM_SEEK_SAMPLES of them
## (every n-th of the query's unordered result) are tried as crowd centres; the
## winner's neighbours in the sting radius give the centre. Static and free of
## side effects.
static func find_crowd(um: UnitManager, at: Vector3) -> Vector3:
	if um == null:
		return Vector3.INF
	var people: Array[Unit] = []
	for u in um.get_units_in_radius(at, Balance.SWARM_SEEK_RADIUS):
		if is_person(u):
			people.append(u)
	if people.size() < Balance.SWARM_SEEK_MIN_UNITS:
		return Vector3.INF
	var step: int = maxi(1, int(ceil(float(people.size()) / float(Balance.SWARM_SEEK_SAMPLES))))
	var best_count: int = 0
	var best_centre: Vector3 = Vector3.INF
	var r2: float = RADIUS * RADIUS
	for i in range(0, people.size(), step):
		var c: Vector3 = people[i].position
		var sum: Vector3 = Vector3.ZERO
		var n: int = 0
		for v in people:
			var dx: float = v.position.x - c.x
			var dz: float = v.position.z - c.z
			if dx * dx + dz * dz <= r2:
				sum += v.position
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


func _sting_nearby() -> void:
	if unit_manager == null:
		return
	for u in unit_manager.get_units_in_radius(position, RADIUS):
		if u.state == Unit.State.DEAD or u.tribe_id == tribe_id:
			continue
		u.note_harm(self)   # kill statistics: the sting counts for the caster
		u.take_damage(DPS)


func _ready() -> void:
	SpellAudio.play_effect(self, &"swarm", global_position)
	# Buzzing follows the cloud; released automatically when it is freed.
	SpellAudio.start_loop(self, &"spell_swarm_loop")
	# The look (2026-12-11, replaces seven placeholder spheres): see SwarmLook.
	_look = SwarmLook.create(RADIUS, HOVER, get_instance_id())
	add_child(_look)
	_look.step(position, _drift, _age, _life)
