class_name AnimalManager extends Node3D

## Neutral animals of the world (user spec 2026-12-21): hinds and stags, and monkeys, in
## small herds. They graze on the spot, now and then move a few metres on, keep close to
## trees and away from buildings, and run from every unit (of any tribe) that comes closer
## than their flight radius; once no unit has been near for Balance.ANIMAL_CALM_TIME they
## settle where they are. They are no Unit, so no combat scan or AI picks them as a target
## by itself; damage reaches them only through hurt() (plans/10p), only plague
## animals fight back.
## A fleeing animal tires (user spec 2026-12-21): after Balance.ANIMAL_SPRINT_TIME of
## sprinting it is exhausted for ANIMAL_EXHAUST_TIME and flees at walking pace only.
## Values in Balance (ANIMAL_*); how many herds a world has, WorldLook.animal_density.
##
## Deterministic: every decision draws from the manager's OWN generator, seeded from the
## match seed, never from the global randf() (the tests' RNG stream stays untouched).
## Movement is straight lines over walkable cells (NavGrid.is_cell_walkable: water,
## cliffs, buildings, trees and thorn thickets block), checked when a goal is chosen and
## again on every step.
##
## Reproduction (user spec 2026-12-21): a calm herd with two grown animals and no building
## near now and then sends its mother to a tree next to it (start_feeding); she eats one
## wood of it (the tree shrinks a stage, its last wood removes it) and then gives birth.
## Only while the world holds fewer animals than its trees feed (animal_cap: one per
## Balance.ANIMAL_TREES_PER_ANIMAL trees, user spec 2026-12-22), and only where a tree with wood stands within
## ANIMAL_FEED_RADIUS of the mother. The young grow up in Balance.ANIMAL_GROW_TIME. A herd grown past its largest size splits:
## half of its grown animals walk off to found a herd of their own nearby. New animals
## come only from births: when all are dead, they stay dead (user spec 2026-12-21). Only a
## match that asks for it (`immigration`, MatchConfig.animal_immigration, never a
## skirmish) lets a new small herd wander in, out of the player's sight, where hunting has
## thinned the world out to under ANIMAL_IMMIGRATION_BELOW of its capacity.
##
## Plague animals (spell Stampede, user spec 2026-12-22; Animal.plague, Balance.PLAGUE_*):
## four times the cap, seven times the birth rate and the growth, twice the hit points. They flee from
## nobody (only from their own fire), mind no buildings, eat from the nearest tree or wood
## pile (user spec 2026-12-28: any pile with logs, also a building's stock; never boards)
## wherever it is (a path leads them there) and bite back at who strikes them.
## Their herds split on the spot. A young one is plague when either parent is.
##
## Harm like the units' (plans/10p stage 1b, user spec 2026-12-21): animals burn (ignite,
## scorch: they run in panic until the fire is out or they are dead), are thrown (throw_
## animal: an arc, fall damage on landing, then a momentum roll; water drowns, over the
## rim they fall into space), tumble (start_roll: downhill while the ground is steep) and
## die as a corpse that lies Balance.CORPSE_DURATION, sinks and then leaves the world
## (animal_removed). Values as the units' (Balance, Unit constants).
##
## Saved with the match (save_state / load_state, GameSnapshot "animals"); a save without
## animals settles them anew from the seed (Main._setup_animals).

## A dead animal left the world: its corpse has sunk, it drowned out of sight or fell
## into space (the renderer frees its slot).
signal animal_removed(a: Animal)
## hurt() killed `a`; `killer` is the unit that struck the blow (null for spells, lava and
## other harm without a striker). Fires once per animal, in the tick it died. The hunt
## (plans/10p stage 3) reads it: meat only for a hunting brave's kill.
signal animal_killed(a: Animal, killer: Node)

## Physics layer 5 (value 16) of the animals' click bodies: 1 = terrain, 2 = buildings,
## 4 = trees and wood piles. Nothing queries it yet; it keeps animals out of those rays.
const COLLISION_LAYER: int = 16
## The click body: a box around the body (metres).
const BODY_SIZE_DEER: Vector3 = Vector3(0.7, 1.1, 0.7)
const BODY_SIZE_MONKEY: Vector3 = Vector3(0.5, 0.6, 0.5)
## Each animal decides every THINK_SLICES physics steps (staggered by index).
const THINK_SLICES: int = 8
## Sample spacing (metres) when testing a straight line for walkability.
const LINE_STEP: float = 0.5
## Candidate goals tried per wander decision, and flight directions (degrees off "away").
const WANDER_TRIES: int = 10
const FLEE_ANGLES: Array[float] = [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 115.0, -115.0]
## Spawn: tries per herd, and the least distance between two herds (metres).
const SPAWN_TRIES: int = 80
const HERD_SPACING: float = 24.0
## Trees and wood piles a plague mother tries to find a way to before she gives up until the next time.
const PLAGUE_TREE_TRIES: int = 4
## Distance between the clusters of a Stampede, where there is room.
const CLUSTER_SPACING: float = 8.0
## Salt mixed into the match seed for the animals' generator.
const RNG_SALT: int = 0x7A11A1
## Bucket size (metres) of the area queries (animals_near): one bucket holds a herd.
const HARM_CELL: float = 16.0

var terrain_data: TerrainData = null
var nav_grid: NavGrid = null
var unit_manager: UnitManager = null
var building_manager: BuildingManager = null
var tree_manager: TreeManager = null
## Its piles feed the plague animals (null: they eat from trees only).
var wood_pile_manager: WoodPileManager = null

var animals: Array[Animal] = []
## Per herd: its animals (Array of Array[Animal]). An index stays valid for the whole
## match; a herd that died out stays as an empty array.
var herds: Array = []
## >= 0: the world feeds exactly this many wild animals, whatever its trees (the debug
## battle, tests); -1: as many as its trees feed (animal_cap).
var fixed_capacity: int = -1
## Immigrants may come (immigrate) — only where the match asks for it
## (immigration_wanted); off by default, never in a skirmish.
var immigration: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _think_phase: int = 0
## Per herd (index as in `herds`): seconds until it tries for a young one.
var _birth_timers: Array[float] = []
var _immigration_timer: float = Balance.ANIMAL_IMMIGRATION_TIME
var _next_id: int = 0
## Living animals by HARM_CELL bucket (Vector2i -> Array[Animal]), rebuilt on the first
## area query after anything moved (_harm_dirty).
var _harm_buckets: Dictionary = {}
var _harm_dirty: bool = true


func setup(p_terrain_data: TerrainData, p_nav_grid: NavGrid, p_unit_manager: UnitManager,
		p_building_manager: BuildingManager, p_tree_manager: TreeManager, p_seed: int,
		p_wood_pile_manager: WoodPileManager = null) -> void:
	terrain_data = p_terrain_data
	nav_grid = p_nav_grid
	unit_manager = p_unit_manager
	building_manager = p_building_manager
	tree_manager = p_tree_manager
	wood_pile_manager = p_wood_pile_manager
	_rng.seed = p_seed ^ RNG_SALT
	if not Events.terrain_deformed.is_connected(_on_terrain_deformed):
		Events.terrain_deformed.connect(_on_terrain_deformed)
	AnimalHarm.register(self)   # area damage of every source reaches the animals here


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		AnimalHarm.unregister(self)


## Does a match of `config` on a world of `look` get animals? Missions whenever their
## world has a density; a skirmish with MatchConfig.animals (on by default, menu switch);
## no other mode, and never the battle behind the menu.
static func animals_wanted(config: MatchConfig, look: WorldLook, menu_mode: bool = false) -> bool:
	if menu_mode or config == null:
		return false
	if config.mode == MatchConfig.Mode.DEBUG_BATTLE:
		return true   # its animals stand in the battle, whatever the world (user request 2026-12-21)
	if look.animal_density <= 0.0:
		return false
	return config.mode == MatchConfig.Mode.MISSION \
		or (config.mode == MatchConfig.Mode.SKIRMISH and config.animals)


## Does a match of `config` let new herds wander in (user spec 2026-12-21)? Only with
## MatchConfig.animal_immigration, and never in a skirmish.
static func immigration_wanted(config: MatchConfig) -> bool:
	return config != null and config.animal_immigration \
		and config.mode != MatchConfig.Mode.SKIRMISH


## How many herds a map of this terrain gets for `density` (herds per cell of disc area).
static func herd_count(td: TerrainData, density: float) -> int:
	var r: float = float(td.size) * 0.5
	return int(round(density * PI * r * r))


## How many animals the world feeds: births, settling and immigration stop there; those
## alive stay. One per ANIMAL_TREES_PER_ANIMAL trees, at most ANIMAL_CAP_MAX, for plague births PLAGUE_CAP_FACTOR
## times as many. Costs nothing: the tree list knows its length.
func animal_cap(plague: bool = false) -> int:
	var cap: int = fixed_capacity
	if cap < 0:
		cap = mini(int(float(tree_manager.trees.size()) / Balance.ANIMAL_TREES_PER_ANIMAL),
			Balance.ANIMAL_CAP_MAX) if tree_manager != null else 0
	return int(float(cap) * Balance.PLAGUE_CAP_FACTOR) if plague else cap


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	_remove_dead()
	_harm_dirty = true
	for a in animals:
		if a.trample_left > 0.0:
			a.trample_left = maxf(0.0, a.trample_left - delta)
		if not a.is_alive() and not a.is_corpse() and not a.is_tumbling():
			_lay_corpse(a)   # killed past hurt() (Animal.take_damage): it lies down all the same
		if a.is_corpse():
			_tick_corpse(a, delta)
			continue
		a.timer -= delta
		if not a.is_grown():
			a.age += delta * (Balance.PLAGUE_GROWTH_FACTOR if a.plague else 1.0)
		_tick_burning(a, delta)
		if a.state == Animal.State.FLY:
			_tick_fly(a, delta)
			continue
		if a.state == Animal.State.ROLL:
			_tick_roll(a, delta)
			continue
		_tick_exhaustion(a, delta)
		if a.state == Animal.State.FIGHT:
			_tick_fight(a, delta)
		if a.is_moving():
			_move(a, delta)
	for i in range(_think_phase, animals.size(), THINK_SLICES):
		var b: Animal = animals[i]
		if b.is_alive() and not b.is_tumbling() and not b.is_corpse():
			_think(b)
	_think_phase = (_think_phase + 1) % THINK_SLICES
	_tick_population(delta)


# --- Spawning ----------------------------------------------------------------------------

## Settles `count` herds on the map (deterministic for the seed). A herd lives where at
## least Balance.ANIMAL_SPAWN_TREES_* trees stand within ANIMAL_TREE_RADIUS, away from
## buildings and units, and apart from the other herds, and only while the trees feed
## another herd (animal_cap). Returns the animals spawned.
func spawn_herds(count: int) -> int:
	var spawned: int = 0
	for h in range(count):
		var room: int = animal_cap() - animals.size()
		if room < Balance.ANIMAL_DEER_HERD_MIN:
			break
		var monkeys: bool = _rng.randf() < Balance.ANIMAL_MONKEY_SHARE
		var spot: Vector3 = _find_herd_spot(monkeys)
		if spot == Vector3.INF:
			continue
		var size: int = _rng.randi_range(Balance.ANIMAL_MONKEY_HERD_MIN, Balance.ANIMAL_MONKEY_HERD_MAX) \
			if monkeys else _rng.randi_range(Balance.ANIMAL_DEER_HERD_MIN, Balance.ANIMAL_DEER_HERD_MAX)
		spawned += _spawn_herd(monkeys, mini(size, room), spot)
	return spawned


## Settles herds in the rectangle `center` ± `half_extent` (x, z in metres) until `total`
## animals stand — the debug battle (user request 2026-12-21). No tree, building or unit
## rules: the animals are meant to be in the way. Deterministic for the seed;
## fixed_capacity is `total`, so births refill the losses up to it. Returns the animals
## spawned.
func spawn_herds_in_area(center: Vector3, half_extent: Vector2, total: int) -> int:
	fixed_capacity = total
	var spawned: int = 0
	for t in range(total * 4):
		if spawned >= total:
			break
		var monkeys: bool = _rng.randf() < Balance.ANIMAL_MONKEY_SHARE
		var size: int = _rng.randi_range(Balance.ANIMAL_MONKEY_HERD_MIN, Balance.ANIMAL_MONKEY_HERD_MAX) \
			if monkeys else _rng.randi_range(Balance.ANIMAL_DEER_HERD_MIN, Balance.ANIMAL_DEER_HERD_MAX)
		var spot: Vector3 = center + Vector3(_rng.randf_range(-half_extent.x, half_extent.x), 0.0,
			_rng.randf_range(-half_extent.y, half_extent.y))
		var cell: Vector2i = nav_grid.world_to_cell(spot)
		if not terrain_data.in_disc(cell) or not nav_grid.is_cell_walkable(cell):
			continue
		spawned += _spawn_herd(monkeys, mini(size, total - spawned), spot)
	return spawned


## The spell Stampede (user spec 2026-12-22): `count` grown plague animals around `center`,
## half monkeys and half deer, in herds of their largest size; their first births are due
## at once. The herds stand scattered over STAMPEDE_RADIUS, each a cluster of its own, and
## every animal makes for the tree or wood pile nearest to it. The trees do not limit the number.
## Returns how many found room (0 over water).
func spawn_plague(center: Vector3, count: int) -> int:
	var spawned: int = 0
	var taken: Array[Vector3] = []
	for monkeys: bool in [true, false]:
		var left: int = count / 2 if monkeys else count - count / 2
		var largest: int = Balance.ANIMAL_MONKEY_HERD_MAX if monkeys else Balance.ANIMAL_DEER_HERD_MAX
		while left > 0:
			var spot: Vector3 = _cluster_spot(center, taken)
			if spot == Vector3.INF:
				break
			taken.append(spot)
			var size: int = mini(left, largest)
			if left - size == 1:
				size -= 1   # no animal alone: a pair is left for the last herd
			spawned += _spawn_herd(monkeys, size, spot)
			left -= size
			var h: int = herds.size() - 1
			for a: Animal in herds[h]:
				make_plague(a)
				if _to_nearest_food(a) != null:
					a.state = Animal.State.WANDER
					a.home = a.target if a.path.is_empty() else a.path[a.path.size() - 1]
			_birth_timers[h] = _rng.randf_range(0.0, Balance.PLAGUE_FIRST_BIRTH)
	return spawned


## A random spot for a cluster in the field around `center`, evenly over its area and apart
## from the clusters already `taken` while a few tries find one. INF when nothing is walkable.
func _cluster_spot(center: Vector3, taken: Array[Vector3]) -> Vector3:
	var fallback: Vector3 = Vector3.INF
	for t in range(24):
		var ang: float = _rng.randf() * TAU
		var d: float = sqrt(_rng.randf()) * Balance.STAMPEDE_RADIUS
		var p: Vector3 = center + Vector3(cos(ang) * d, 0.0, sin(ang) * d)
		var cell: Vector2i = nav_grid.world_to_cell(p)
		if not terrain_data.in_disc(cell) or not nav_grid.is_cell_walkable(cell):
			continue
		var apart: bool = true
		for q in taken:
			apart = apart and _flat(q - p).length() >= CLUSTER_SPACING
		if apart:
			return p
		fallback = p
	return fallback


## Turns `a` into a plague animal with full hit points (Balance.PLAGUE_*).
func make_plague(a: Animal) -> void:
	a.plague = true
	a.max_health = Animal.max_health_of(a.kind, true)
	a.health = a.max_health


## One herd of `size` grown animals around `spot` (a deer herd: a stag and hinds).
## Returns how many found room.
func _spawn_herd(monkeys: bool, size: int, spot: Vector3) -> int:
	var h: int = _new_herd()
	for k in range(size):
		var pos: Vector3 = _free_spot_near(spot, 4.0)
		if pos == Vector3.INF:
			continue
		var kind: Animal.Kind = Animal.Kind.MONKEY if monkeys \
			else (Animal.Kind.STAG if k == 0 else Animal.Kind.DEER)
		add_animal(kind, pos, h)
	return (herds[h] as Array).size()


## A new, empty herd; returns its index.
func _new_herd() -> int:
	herds.append([] as Array[Animal])
	_birth_timers.append(_rng.randf_range(Balance.ANIMAL_BIRTH_TIME_MIN, Balance.ANIMAL_BIRTH_TIME_MAX))
	return herds.size() - 1


## Adds one grown animal at `pos` to herd `herd_index` (-1 = a herd of its own; tests
## use it directly). Its home is where it stands.
func add_animal(kind: Animal.Kind, pos: Vector3, herd_index: int = -1) -> Animal:
	var a: Animal = _make_animal(kind, pos)
	var ang: float = _rng.randf() * TAU
	a.facing = Vector3(cos(ang), 0.0, sin(ang))
	a.timer = _rng.randf_range(0.0, Balance.ANIMAL_GRAZE_TIME_MAX)
	if herd_index < 0 or herd_index >= herds.size():
		herd_index = _new_herd()
	a.herd = herd_index
	(herds[herd_index] as Array).append(a)
	return a


## `a` leads the way in a mission from now on (Animal.guide): no herd, no young, no click body,
## nothing hurts, throws or scares it.
func make_guide(a: Animal) -> void:
	_leave_herd(a)
	_stop(a)
	a.guide = true
	a.clear_food()
	a.foe = null
	a.foe_vehicle = null
	a.state = Animal.State.GRAZE
	a.burn_time = 0.0
	if a.body != null:
		a.body.queue_free()
		a.body = null
	_harm_dirty = true


## Sends a guide along `way` (walkable in straight legs) at `speed`.
func guide_along(a: Animal, way: PackedVector3Array, speed: float) -> void:
	a.path = way.slice(1)
	_go(a, way[0], speed)
	a.state = Animal.State.WANDER


func remove_guide(a: Animal) -> void:
	animals.erase(a)
	_harm_dirty = true
	animal_removed.emit(a)


## A guide stops where it is and looks at `at`.
func guide_wait(a: Animal, at: Vector3) -> void:
	if a.is_moving():
		_stop(a)
	a.state = Animal.State.GRAZE
	var to: Vector3 = _flat(at - a.position)
	if to.length() > 0.01:
		a.facing = to.normalized()


## The animal itself, standing grazing at `pos`, in `animals` but in no herd yet. Draws
## nothing from the generator (load_state builds through it too).
func _make_animal(kind: Animal.Kind, pos: Vector3) -> Animal:
	var a: Animal = Animal.new()
	a.kind = kind
	a.id = _next_id
	_next_id += 1
	a.max_health = Animal.max_health_of(kind)
	a.health = a.max_health
	a.position = Vector3(pos.x, terrain_data.get_height(pos.x, pos.z), pos.z)
	a.home = a.position
	a.target = a.position
	a.state = Animal.State.GRAZE
	a.body = _make_body(a)
	animals.append(a)
	_harm_dirty = true
	return a


func _make_body(a: Animal) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Animal%d" % a.id
	body.collision_layer = COLLISION_LAYER
	body.collision_mask = 0
	body.set_meta("animal", a)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = BODY_SIZE_MONKEY if a.is_monkey() else BODY_SIZE_DEER
	shape.shape = box
	shape.position.y = box.size.y * 0.5
	body.add_child(shape)
	add_child(body)
	body.position = a.position
	return body


## A spot for a new herd: walkable, trees around, clear of buildings, units and the
## other herds. `hidden`: also out of the player's sight (immigrants).
func _find_herd_spot(monkeys: bool, hidden: bool = false) -> Vector3:
	var td: TerrainData = terrain_data
	var need: int = Balance.ANIMAL_SPAWN_TREES_MONKEY if monkeys else Balance.ANIMAL_SPAWN_TREES_DEER
	for t in range(SPAWN_TRIES):
		var cell: Vector2i = Vector2i(_rng.randi_range(0, td.size - 1), _rng.randi_range(0, td.size - 1))
		if not td.in_disc(cell) or not nav_grid.is_cell_walkable(cell):
			continue
		var pos: Vector3 = nav_grid.cell_to_world(cell)
		if _trees_near(pos) < need:
			continue
		if _building_within(pos, Balance.ANIMAL_SPAWN_BUILDING_CLEAR):
			continue
		if _unit_within(pos, Balance.ANIMAL_SPAWN_UNIT_CLEAR):
			continue
		if hidden and FogOfWar.active != null and FogOfWar.active.enabled \
				and FogOfWar.active.sees_animal(FogOfWar.active.player_tribe, pos):
			continue
		if not _crowded(pos, -1):
			return pos
	return Vector3.INF


## Is another herd (not `except`) living within HERD_SPACING of `pos`?
func _crowded(pos: Vector3, except: int) -> bool:
	for h in range(herds.size()):
		if h == except or (herds[h] as Array).is_empty():
			continue
		if _flat(herds[h][0].home - pos).length() < HERD_SPACING:
			return true
	return false


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _free_spot_near(center: Vector3, radius: float) -> Vector3:
	for t in range(12):
		var ang: float = _rng.randf() * TAU
		var d: float = _rng.randf() * radius
		var p: Vector3 = center + Vector3(cos(ang) * d, 0.0, sin(ang) * d)
		if nav_grid.is_cell_walkable(nav_grid.world_to_cell(p)):
			return p
	return center if nav_grid.is_cell_walkable(nav_grid.world_to_cell(center)) else Vector3.INF


# --- Deciding ------------------------------------------------------------------------------

func _think(a: Animal) -> void:
	if a.guide:
		return   # the mission's script sends it
	if a.is_burning():
		# Burning: it runs away from the fire, flat out, until it is out (or it is dead).
		if a.state != Animal.State.FLEE or not a.is_moving():
			_flee_from(a, a.burn_from)
		a.timer = Balance.ANIMAL_CALM_TIME
		return
	var away: Vector3 = Vector3.ZERO if a.plague else threat_away(a)
	if away != Vector3.ZERO:
		var fresh: bool = a.state != Animal.State.FLEE
		var dir: Vector3 = (a.target - a.position) * Vector3(1, 0, 1)
		# Keep running for the current goal unless it is nearly reached or leads back
		# toward the threat; a new goal every decision would make it zigzag.
		if fresh or not a.is_moving() or dir.length() < Balance.ANIMAL_FLEE_DISTANCE * 0.4 \
				or dir.normalized().dot(away) < 0.3:
			start_flee(a, away)
		a.timer = Balance.ANIMAL_CALM_TIME
		if fresh:
			_alarm_herd(a, away)
		return
	match a.state:
		Animal.State.FLEE:
			if not a.is_moving() and a.timer <= 0.0:
				_settle(a)
		Animal.State.GRAZE:
			if not a.plague and _building_within(a.position, Balance.ANIMAL_BUILDING_AVOID):
				_wander(a, true)
			elif a.timer <= 0.0:
				_wander(a, false)
		Animal.State.WANDER:
			pass   # _move ends it on arrival
		Animal.State.FEED:
			_tick_feeding(a)


## Flat unit vector away from the units inside the animal's flight radius (nearer ones
## weigh more), or ZERO when none is near. Units of every tribe count, also golems and
## vehicles; the dead do not.
func threat_away(a: Animal) -> Vector3:
	if unit_manager == null or unit_manager.units.is_empty():
		return Vector3.ZERO
	var away: Vector3 = Vector3.ZERO
	var found: bool = false
	for u in unit_manager.get_units_in_radius(a.position, a.flee_radius(), 8):
		if not is_instance_valid(u) or u.state == Unit.State.DEAD:
			continue
		var d: Vector3 = (a.position - u.position) * Vector3(1, 0, 1)
		var len: float = d.length()
		found = true
		if len < 0.01:
			d = a.facing
			len = 1.0
		away += d / maxf(len * len, 0.25)
	if not found:
		return Vector3.ZERO
	if away.length_squared() < 0.000001:
		away = -a.facing   # surrounded evenly: back off the way it came
	return away.normalized()


## `scared`: the insect swarm's panic, which drives plague animals off as well.
func start_flee(a: Animal, away: Vector3, scared: bool = false) -> void:
	if not a.is_alive() or a.is_tumbling():
		return   # in the air or tumbling it flees once it is up again (_end_roll)
	if a.plague and not a.is_burning() and not scared:
		return   # it fears nobody, only its own fire and the swarm
	a.clear_food()   # a flight ends any feeding: no young this time
	a.foe = null
	a.foe_vehicle = null
	a.path.clear()
	a.state = Animal.State.FLEE
	a.timer = Balance.ANIMAL_CALM_TIME
	var best_dir: Vector3 = Vector3.ZERO
	var best_reach: float = 0.0
	for off in FLEE_ANGLES:
		var dir: Vector3 = away.rotated(Vector3.UP, deg_to_rad(off))
		var reach: float = free_run(a.position, dir, Balance.ANIMAL_FLEE_DISTANCE)
		if reach > best_reach + 0.01:
			best_reach = reach
			best_dir = dir
		if reach >= Balance.ANIMAL_FLEE_DISTANCE * 0.75:
			break
	if best_reach < LINE_STEP:
		_stop(a)   # cornered: it stays and keeps watching
		return
	_go(a, a.position + best_dir * best_reach, a.flight_speed())


## Exhaustion (user spec 2026-12-21): sprinting faster than its walking pace uses up
## sprint_left; at 0 the animal is exhausted for ANIMAL_EXHAUST_TIME and runs on at
## walking pace. When that is over its sprint is full again (and a fleeing animal speeds
## up at once).
func _tick_exhaustion(a: Animal, delta: float) -> void:
	if not a.is_alive() or a.is_burning():
		return   # fire drives it on, tired or not
	if a.exhausted_left > 0.0:
		a.exhausted_left = maxf(0.0, a.exhausted_left - delta)
		if a.exhausted_left <= 0.0:
			a.sprint_left = Balance.ANIMAL_SPRINT_TIME
			if a.state == Animal.State.FLEE and a.is_moving():
				a.speed = a.flee_speed()
		return
	if (a.state != Animal.State.FLEE and a.state != Animal.State.FIGHT) or a.speed <= a.walk_speed():
		return
	a.sprint_left -= delta
	if a.sprint_left <= 0.0:
		a.sprint_left = 0.0
		a.exhausted_left = Balance.ANIMAL_EXHAUST_TIME
		a.speed = a.walk_speed()


## The rest of its herd nearby flees along (same direction).
func _alarm_herd(a: Animal, away: Vector3) -> void:
	if a.herd < 0 or a.herd >= herds.size():
		return
	for b: Animal in herds[a.herd]:
		if b == a or b.state == Animal.State.FLEE:
			continue
		if b.position.distance_to(a.position) <= Balance.ANIMAL_ALARM_RADIUS:
			start_flee(b, away)


func _settle(a: Animal) -> void:
	a.state = Animal.State.GRAZE
	if not a.is_exhausted():
		a.sprint_left = Balance.ANIMAL_SPRINT_TIME   # calm again: a full sprint for the next flight
	a.home = a.position
	a.timer = _rng.randf_range(Balance.ANIMAL_GRAZE_TIME_MIN, Balance.ANIMAL_GRAZE_TIME_MAX)


## Picks the next spot: a few metres on, over walkable ground in a straight line, never
## near a building, the more trees around it the better (monkeys care more), on grass a
## little better for the deer, and inside the roam radius around its home. `away_from_
## building`: a building stands too close — then the farther from it the better, and
## the home moves along.
func _wander(a: Animal, away_from_building: bool) -> void:
	var best: Vector3 = Vector3.INF
	var best_score: float = -INF
	var tree_weight: float = 1.0 if a.is_monkey() else 0.6
	var herd_centre: Vector3 = _herd_centre(a)
	for t in range(WANDER_TRIES):
		var ang: float = _rng.randf() * TAU
		var dist: float = _rng.randf_range(Balance.ANIMAL_ROAM_STEP_MIN, Balance.ANIMAL_ROAM_STEP_MAX)
		if away_from_building:
			dist = Balance.ANIMAL_ROAM_STEP_MAX
		var p: Vector3 = a.position + Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		var jitter: float = _rng.randf() * 0.5
		if not line_free(a.position, p):
			continue
		var score: float = jitter
		if away_from_building:
			score += _nearest_building_dist(p, Balance.ANIMAL_BUILDING_AVOID * 2.0)
		else:
			if not a.plague and _building_within(p, Balance.ANIMAL_BUILDING_AVOID):
				continue
			score += float(mini(_trees_near(p), Balance.ANIMAL_TREE_SCORE_CAP)) * tree_weight
			if not a.is_monkey() and terrain_data.is_grass(nav_grid.world_to_cell(p)):
				score += 1.0
			var from_home: float = (p - a.home).length()
			if from_home > Balance.ANIMAL_ROAM_RADIUS:
				score -= (from_home - Balance.ANIMAL_ROAM_RADIUS) * 0.5
			# The herd keeps together: a spot far from the others weighs less.
			if herd_centre != Vector3.INF:
				var from_herd: float = ((p - herd_centre) * Vector3(1, 0, 1)).length()
				if from_herd > Balance.ANIMAL_HERD_KEEP:
					score -= (from_herd - Balance.ANIMAL_HERD_KEEP) * 0.6
		if score > best_score:
			best_score = score
			best = p
	if best == Vector3.INF:
		a.timer = _rng.randf_range(Balance.ANIMAL_GRAZE_TIME_MIN, Balance.ANIMAL_GRAZE_TIME_MAX) * 0.5
		return
	if away_from_building:
		a.home = best
	a.state = Animal.State.WANDER
	_go(a, best, a.walk_speed())


## Mean position of the other living animals of `a`'s herd, INF when it is alone.
func _herd_centre(a: Animal) -> Vector3:
	if a.herd < 0 or a.herd >= herds.size():
		return Vector3.INF
	var sum: Vector3 = Vector3.ZERO
	var n: int = 0
	for b: Animal in herds[a.herd]:
		if b != a and b.is_alive():
			sum += b.position
			n += 1
	return sum / float(n) if n > 0 else Vector3.INF


func _go(a: Animal, goal: Vector3, speed: float) -> void:
	a.target = goal
	a.speed = speed
	var dir: Vector3 = (goal - a.position) * Vector3(1, 0, 1)
	if dir.length_squared() > 0.0001:
		a.facing = dir.normalized()
	a.anim_start_ms = Time.get_ticks_msec()


## Walks `a` to `goal`: straight when the line is free, else along a path (plague animals).
## False when no way leads there.
func _go_around(a: Animal, goal: Vector3, speed: float) -> bool:
	a.path.clear()
	if line_free(a.position, goal):
		_go(a, goal, speed)
		return true
	var way: PackedVector3Array = nav_grid.find_path(a.position, goal)
	if way.size() < 2:
		return false
	way.remove_at(0)   # the cell it stands in
	_go(a, way[0], speed)
	way.remove_at(0)
	a.path = way
	return true


func _stop(a: Animal) -> void:
	a.path.clear()
	a.speed = 0.0
	a.target = a.position
	a.anim_start_ms = Time.get_ticks_msec()


# --- Moving --------------------------------------------------------------------------------

func _move(a: Animal, delta: float) -> void:
	var to: Vector3 = (a.target - a.position) * Vector3(1, 0, 1)
	var d: float = to.length()
	if d < 0.05:
		_waypoint(a)
		return
	var step: float = minf(d, a.speed * delta)
	var next: Vector3 = a.position + to / d * step
	if not nav_grid.is_cell_walkable(nav_grid.world_to_cell(next)):
		_arrive(a)   # the ground changed under its feet (building, tree, spell): stop here
		return
	a.facing = to / d
	a.position = Vector3(next.x, terrain_data.get_height(next.x, next.z), next.z)
	if a.body != null:
		a.body.position = a.position
	if step >= d:
		_waypoint(a)


## At `target`: on to the next waypoint of its path (the animation runs on), else arrived.
func _waypoint(a: Animal) -> void:
	if a.path.is_empty():
		_arrive(a)
		return
	a.target = a.path[0]
	a.path.remove_at(0)


func _arrive(a: Animal) -> void:
	_stop(a)
	if a.state == Animal.State.WANDER:
		a.state = Animal.State.GRAZE
		a.timer = _rng.randf_range(Balance.ANIMAL_GRAZE_TIME_MIN, Balance.ANIMAL_GRAZE_TIME_MAX)
	elif a.state == Animal.State.FEED and a.food() != null:
		a.timer = Balance.ANIMAL_FEED_TIME   # at the tree or pile: eat
		var to_food: Vector3 = _flat(a.food().position - a.position)
		if to_food.length() > 0.01:
			a.facing = to_food.normalized()
	# FLEE: stands until _think sees it calm (timer) or flees on.


## The terrain changed: animals follow the new height; one whose cell became unwalkable
## is set on the nearest walkable one.
func _on_terrain_deformed(rect: Rect2i) -> void:
	_harm_dirty = true
	if terrain_data == null:
		return
	var grown: Rect2i = rect.grow(1)
	for a in animals:
		var cell: Vector2i = nav_grid.world_to_cell(a.position)
		if not grown.has_point(cell):
			continue
		if not nav_grid.is_cell_walkable(cell) and not a.is_tumbling() and not a.is_corpse():
			var free: Vector2i = nav_grid.nearest_walkable_cell(cell)
			if free.x >= 0:
				a.position = nav_grid.cell_to_world(free)
				_stop(a)
		a.position.y = terrain_data.get_height(a.position.x, a.position.z)
		if a.body != null:
			a.body.position = a.position


# --- Harm ------------------------------------------------------------------------------------

## Deals `amount` damage to `a` — the one way the game harms an animal (plans/10p).
## `attacker`: the unit that struck (null for spells, lava, trampling without a striker);
## `from`: where the harm came from (INF = the attacker's position, or unknown). A survivor
## flees from it and alarms its herd, a plague animal bites back instead (_fight_back); a killed one stops,
## gives up a feeding (its tree keeps its wood) and is announced once through
## animal_killed. It leaves the world on the next tick. Returns true when this killed it.
func hurt(a: Animal, amount: int, attacker: Node = null, from: Vector3 = Vector3.INF) -> bool:
	if a == null or not a.is_alive() or amount <= 0 or a.guide:
		return false
	if from == Vector3.INF and attacker != null and is_instance_valid(attacker) and attacker is Node3D:
		from = (attacker as Node3D).position
	if attacker != null and is_instance_valid(attacker) and attacker is Unit:
		a.last_attacker = attacker
	if a.take_damage(amount):
		a.clear_food()
		a.burn_time = 0.0
		_leave_herd(a)
		if not a.is_tumbling():
			_lay_corpse(a)   # one in the air or tumbling becomes a corpse where it stops
		animal_killed.emit(a, attacker if attacker != null and is_instance_valid(attacker) else null)
		if a.last_attacker != null and is_instance_valid(a.last_attacker):
			a.last_attacker.on_animal_kill(a)
		return true
	if a.plague and not a.is_burning():
		_fight_back(a, attacker)
	elif from != Vector3.INF and not a.is_tumbling():
		_flee_from(a, from)
	return false


# --- Plague animals fight back (user spec 2026-12-22) ------------------------------------------

## Can a plague animal bite `u`? A living unit on the ground and in the open; nobody aloft,
## inside a building or in the air. Of the vehicles only a steam tank (its hull has hit
## points); the others through their crew (_foe_for, user spec 2026-12-28).
static func _can_bite(u) -> bool:
	if u == null or not is_instance_valid(u) or not (u is Unit):
		return false
	if u is CrewedVehicle and not (u.has_hull_health() and u.auto_attackable()):
		return false
	return u.state != Unit.State.DEAD and u.state != Unit.State.THROWN and u.in_world \
		and not u.garrison_housed and not u.rides_airborne()


## Whom a plague animal at `from` goes for when `attacker` struck it: himself, or for a vehicle
## with its crew outside (catapult, fire ram, Bolzenwerfer) the nearest member at it (user
## spec 2026-12-28). null: nobody it can bite (an airship and its passengers).
static func _foe_for(attacker, from: Vector3) -> Unit:
	if _can_bite(attacker):
		return attacker
	if attacker == null or not is_instance_valid(attacker) or not (attacker is CrewedVehicle):
		return null
	var best: Unit = null
	var best_d: float = INF
	for m in attacker.crew:
		if not _can_bite(m) or not m.siege_boarded:
			continue
		var d: float = _flat(m.position - from).length()
		if d < best_d:
			best_d = d
			best = m
	return best


## `a` was struck by `attacker` and goes for it (_foe_for); a feeding is given up. One already
## fighting stays with its foe, one in the air or tumbling starts once it is up (_end_roll).
func _fight_back(a: Animal, attacker) -> void:
	var foe: Unit = _foe_for(attacker, a.position)
	if foe == null:
		return
	if a.state == Animal.State.FIGHT and _can_bite(a.foe):
		a.timer = Balance.PLAGUE_FIGHT_TIME
		return
	a.foe = foe
	a.foe_vehicle = attacker if foe != attacker else null
	if not a.is_tumbling():
		_start_fight(a)


func _start_fight(a: Animal) -> void:
	a.clear_food()
	_stop(a)
	a.state = Animal.State.FIGHT
	a.fight_from = a.position
	a.fight_cooldown = 0.0
	a.repath = 0.0
	a.timer = Balance.PLAGUE_FIGHT_TIME


## In reach it bites like a brave that only punches (a monkey: only kicks); else it runs after its foe (tiring as in
## a flight). Over when the foe is gone (of a vehicle's crew: the last one), too far off, or
## no blow fell for PLAGUE_FIGHT_TIME. The foe learns of it on the way already, so whoever
## shoots can meet it with fire (Unit.defend_against_animal, user spec 2026-12-28).
func _tick_fight(a: Animal, delta: float) -> void:
	a.fight_cooldown = maxf(0.0, a.fight_cooldown - delta)
	a.repath -= delta
	if not _can_bite(a.foe) and a.foe_vehicle != null:
		a.foe = _foe_for(a.foe_vehicle, a.position)
	var foe = a.foe
	if a.timer <= 0.0 or not _can_bite(foe) \
			or _flat(a.position - a.fight_from).length() > Balance.PLAGUE_FIGHT_LEASH \
			or _flat(foe.position - a.position).length() > Balance.PLAGUE_FIGHT_LEASH:
		a.foe = null
		a.foe_vehicle = null
		_stop(a)
		_settle(a)
		return
	# To the hull of a steam tank, not to its middle.
	var to: Vector3 = _flat((foe.nearest_hull_point(a.position) if foe is CrewedVehicle else foe.position)
		- a.position)
	var reach: float = Balance.HUNT_MELEE_REACH
	if foe is Golem:
		reach += (foe as Golem).body_half_width()
	if to.length() > reach:
		if a.is_moving():
			a.speed = a.flight_speed()
		if a.repath <= 0.0:
			a.repath = Balance.PLAGUE_REPATH_INTERVAL
			_go_around(a, foe.position, a.flight_speed())
			foe.defend_against_animal(a, false)
		elif a.path.is_empty() and (a.is_moving() or line_free(a.position, foe.position)):
			a.target = foe.position   # keep on its heels between two path searches
			a.speed = a.flight_speed()
		return
	if a.is_moving():
		_stop(a)
	if to.length() > 0.01:
		a.facing = to.normalized()
	if a.fight_cooldown > 0.0:
		return
	a.fight_cooldown = Balance.PLAGUE_FIGHT_COOLDOWN
	a.timer = Balance.PLAGUE_FIGHT_TIME
	a.anim_start_ms = Time.get_ticks_msec()   # the sheet "attack" lasts one cooldown
	var victim: Unit = foe
	victim._emit_combat_hit(&"kick" if a.is_monkey() else &"punch")
	victim.take_damage(Balance.PLAGUE_DAMAGE_MONKEY if a.is_monkey() else Balance.PLAGUE_DAMAGE)
	# The victim takes it for an enemy (no unit picks an animal as a target by itself).
	if is_instance_valid(victim) and victim.state != Unit.State.DEAD:
		victim.defend_against_animal(a, true)


## Runs away from `from` (flat; straight back when standing on it) and warns its herd.
func _flee_from(a: Animal, from: Vector3, scared: bool = false) -> void:
	var away: Vector3 = _flat(a.position - from)
	away = away.normalized() if away.length() > 0.01 else -a.facing
	var fresh: bool = a.state != Animal.State.FLEE
	start_flee(a, away, scared)
	if fresh:
		_alarm_herd(a, away)


## The insect swarm (user spec 2026-12-22): every animal on the ground within `radius` of `at` runs
## from it, plague animals too (they give up a fight). One already running keeps its course.
func scare_in_radius(at: Vector3, radius: float) -> void:
	for a in animals_near(at, radius):
		if a.is_tumbling() or (a.state == Animal.State.FLEE and a.is_moving()):
			continue
		_flee_from(a, at, true)


## A dead animal is no longer part of its herd (births, splits and herd counts see only
## the living); its corpse stays in `animals` until it has sunk.
func _leave_herd(a: Animal) -> void:
	if a.herd >= 0 and a.herd < herds.size():
		(herds[a.herd] as Array).erase(a)
	a.herd = -1


## Burning (as Unit.ignite): the first touch costs Balance.LAVA_CONTACT_DAMAGE (not with
## `contact` false: the fire ram's scorch), then it burns Balance.BURN_DURATION (half in rain
## and storm, Weather.burn_duration) for
## BURN_TOTAL_DAMAGE in all — more than any animal has — and runs from `source_pos` in
## panic. Touching it again only refreshes the fire. `attacker` (who lit it) is the killer
## if it burns to death. A burning animal sets nothing alight.
func ignite(a: Animal, source_pos: Vector3, attacker: Node = null, contact: bool = true) -> void:
	if a == null or not a.is_alive() or a.guide:
		return
	var fresh: bool = not a.is_burning()
	a.burn_time = Weather.burn_duration()
	a.burn_from = source_pos
	if attacker != null and is_instance_valid(attacker):
		a.burn_source = attacker
	if fresh and contact and hurt(a, Balance.LAVA_CONTACT_DAMAGE, a.burn_source, source_pos):
		return
	if not a.is_tumbling():
		_flee_from(a, source_pos)


func _tick_burning(a: Animal, delta: float) -> void:
	if not a.is_burning():
		return
	a.burn_time = maxf(0.0, a.burn_time - delta)
	a.burn_frac += float(Balance.BURN_TOTAL_DAMAGE) / Balance.BURN_DURATION * delta
	var whole: int = int(a.burn_frac)
	if whole > 0:
		a.burn_frac -= float(whole)
		var source: Node = a.burn_source if a.burn_source != null and is_instance_valid(a.burn_source) else null
		hurt(a, whole, source, a.burn_from)
	if a.burn_time <= 0.0:
		a.burn_frac = 0.0
		a.burn_source = null


## Throws `a` (as Unit.throw_airborne): `velocity` is the world launch velocity (Y up), the
## landing costs `fall_damage`. Another throw in the air adds to its velocity. A corpse
## is not thrown; one that was killed in the air flies on and lies where it stops.
func throw_animal(a: Animal, velocity: Vector3, fall_damage: int = 0) -> void:
	if a == null or a.is_corpse() or a.guide:
		return
	if a.state == Animal.State.FLY:
		a.velocity += velocity
		a.fall_damage = maxi(a.fall_damage, fall_damage)
		return
	a.clear_food()
	_stop(a)
	a.state = Animal.State.FLY
	a.velocity = velocity
	a.fall_damage = fall_damage
	a.air_time = 0.0
	a.lift = maxf(a.lift, 0.0)
	a.carrier = null


## A tornado takes `a` onto its wall (as it takes the units, user spec 2026-12-22): thrown
## without a push, `carrier` moves it (carry_to) until fling_from_carry. False when it
## cannot be taken: a corpse, or one already in the air.
func carry(a: Animal, carrier: Object, fall_damage: int) -> bool:
	if a == null or a.is_corpse() or a.guide or a.state == Animal.State.FLY:
		return false
	throw_animal(a, Vector3.ZERO, fall_damage)
	a.carrier = carrier
	return true


## The carrier puts `a` at `at` (world), looking along `facing`.
func carry_to(a: Animal, at: Vector3, facing: Vector3) -> void:
	if terrain_data.has_ground(at.x, at.z):
		var ground: float = terrain_data.get_height(at.x, at.z)
		a.position = Vector3(at.x, ground, at.z)
		a.lift = at.y - ground
	a.facing = facing
	if a.body != null:
		a.body.position = a.position


## The carrier lets go: from here on it flies the normal arc.
func fling_from_carry(a: Animal, velocity: Vector3) -> void:
	a.carrier = null
	a.velocity = velocity


func _tick_fly(a: Animal, delta: float) -> void:
	a.air_time += delta
	if a.carrier != null and a.air_time < Unit.THROWN_MAX_DURATION:
		if is_instance_valid(a.carrier):
			return   # the tornado moves it
		a.carrier = null   # gone in mid-air: it falls from here
	if a.air_time >= Unit.THROWN_MAX_DURATION:
		a.lift = 0.0
		_land(a, terrain_data.get_height(a.position.x, a.position.z), true)
		return
	var y: float = a.position.y + a.lift
	var under: bool = a.lift <= Balance.LIFT_MAX_HEIGHT
	a.velocity.y -= Unit.THROW_GRAVITY * delta
	var nx: float = a.position.x + a.velocity.x * delta
	var nz: float = a.position.z + a.velocity.z * delta
	if not terrain_data.has_ground(nx, nz):
		a.position.x = nx
		a.position.z = nz
		_fall_into_void(a)
		return
	y += a.velocity.y * delta
	var ground: float = terrain_data.get_height(nx, nz)
	if y > ground + Balance.LIFT_MAX_HEIGHT:   # the throw ceiling, as for the units
		if under:   # one flung out above it (the Supertornado's tip) just falls from there
			y = ground + Balance.LIFT_MAX_HEIGHT
		a.velocity.y = minf(a.velocity.y, 0.0)
	var flat: Vector3 = _flat(a.velocity)
	if flat.length_squared() > 0.000001:
		a.facing = flat.normalized()
	a.position = Vector3(nx, ground, nz)
	if a.body != null:
		a.body.position = a.position
	var land_y: float = maxf(ground, TerrainData.SEA_LEVEL)
	if y > land_y:
		a.lift = y - ground
		return
	a.lift = 0.0
	_land(a, ground)


## Landing: water drowns it; off a building footprint; the fall damage; then it tumbles on
## with its horizontal speed (a momentum roll). `lost`: a throw that never came down (the
## time cap) — it dies where it is.
func _land(a: Animal, ground: float, lost: bool = false) -> void:
	var momentum: Vector3 = _flat(a.velocity)
	var damage: int = a.fall_damage
	a.velocity = Vector3.ZERO
	a.fall_damage = 0
	if ground <= TerrainData.SEA_LEVEL + Unit.WATER_EPS:
		_drown(a)
		return
	var cell: Vector2i = nav_grid.world_to_cell(a.position)
	if nav_grid.is_cell_blocked_by_building(cell):
		var near: Vector2i = nav_grid.nearest_walkable_cell(cell)
		if near.x >= 0:
			var w: Vector3 = nav_grid.cell_to_world(near)
			a.position = Vector3(w.x, terrain_data.get_height(w.x, w.z), w.z)
	if a.body != null:
		a.body.position = a.position
	if lost and a.is_alive():
		hurt(a, a.health)
	elif damage > 0:
		hurt(a, damage)
	a.state = Animal.State.GRAZE   # out of FLY, so that start_roll starts a fresh roll
	start_roll(a, momentum, Balance.MINI_ROLL_DURATION, momentum.length())


## Tumbles `a` along `dir` (as Unit.start_roll): on flat ground for `duration`, on steep
## ground down the fall line until it flattens; `initial_speed` > 0 is momentum that bleeds
## off (Unit.ROLL_FRICTION). Hit again while tumbling, the roll is extended. Rolling hurts
## (Balance.ROLL_DPS); one killed while rolling lies where it stops.
func start_roll(a: Animal, dir: Vector3, duration: float = Balance.MINI_ROLL_DURATION,
		initial_speed: float = 0.0) -> void:
	if a == null or a.is_corpse() or a.guide or a.state == Animal.State.FLY:
		return
	var flat: Vector3 = _flat(dir)
	if flat.length_squared() > 0.000001:
		a.roll_dir = flat.normalized()
	elif a.roll_dir == Vector3.ZERO:
		a.roll_dir = a.facing
	if a.state == Animal.State.ROLL:
		a.roll_min = maxf(a.roll_min, a.roll_time + duration)
		a.roll_speed = maxf(a.roll_speed, initial_speed)
		if initial_speed <= 0.0 and duration > 0.0:
			a.roll_momentum = false
		return
	a.clear_food()
	_stop(a)
	a.state = Animal.State.ROLL
	a.roll_time = 0.0
	a.roll_min = duration
	a.roll_damage_frac = 0.0
	a.roll_speed = initial_speed
	a.roll_momentum = initial_speed > 0.0
	a.roll_probe_pos = a.position
	a.roll_probe_timer = 0.0


func _tick_roll(a: Animal, delta: float) -> void:
	a.roll_time += delta
	if _water_at(a.position.x, a.position.z):
		_drown(a)
		return
	if a.roll_time >= Unit.ROLL_MAX_DURATION:
		_end_roll(a)
		return
	a.roll_probe_timer += delta
	if a.roll_probe_timer >= Unit.ROLL_PROBE_INTERVAL:
		if _flat(a.position - a.roll_probe_pos).length() < Unit.ROLL_PROBE_MIN_DIST:
			_end_roll(a)   # bouncing in a bowl: it gets up
			return
		a.roll_probe_timer = 0.0
		a.roll_probe_pos = a.position
	var down: Vector3 = _downhill(a.position)
	var slope: float = down.length()
	if slope > Unit.ROLL_END_SLOPE:
		a.roll_dir = down.normalized()
	var floor_speed: float = 0.0 if a.roll_momentum and slope <= Unit.ROLL_END_SLOPE else Balance.ROLL_SPEED
	var speed_now: float = maxf(a.roll_speed, floor_speed)
	if a.roll_speed > 0.0:
		a.roll_speed = maxf(a.roll_speed - Unit.ROLL_FRICTION * delta, 0.0)
	var step: float = speed_now * (1.0 + slope * 0.4) * delta
	var nx: float = a.position.x + a.roll_dir.x * step
	var nz: float = a.position.z + a.roll_dir.z * step
	if not terrain_data.has_ground(nx, nz):
		# Over the rim: the roll becomes a throw (and _tick_fly the fall into space).
		var v: Vector3 = a.roll_dir * maxf(speed_now, Balance.ROLL_SPEED)
		a.state = Animal.State.GRAZE
		throw_animal(a, v)
		return
	if nav_grid.is_cell_blocked_by_building(nav_grid.world_to_cell(Vector3(nx, 0.0, nz))):
		_end_roll(a)
		return
	a.position = Vector3(nx, terrain_data.get_height(nx, nz), nz)
	a.facing = a.roll_dir
	if a.body != null:
		a.body.position = a.position
	a.roll_damage_frac += Balance.ROLL_DPS * delta
	if a.roll_damage_frac >= 1.0:
		var dmg: int = int(a.roll_damage_frac)
		a.roll_damage_frac -= float(dmg)
		hurt(a, dmg)
	if slope <= Unit.ROLL_END_SLOPE and a.roll_time >= a.roll_min \
			and a.roll_speed <= Unit.ROLL_STOP_SPEED:
		_end_roll(a)


## The roll is over: off unwalkable ground, then it gets up and looks around (FLEE,
## standing: it runs on if a unit is near, else it calms down) — or lies there dead.
func _end_roll(a: Animal) -> void:
	if _water_at(a.position.x, a.position.z):
		_drown(a)
		return
	var cell: Vector2i = nav_grid.world_to_cell(a.position)
	if not nav_grid.is_cell_walkable(cell):
		var near: Vector2i = nav_grid.nearest_walkable_cell(cell)
		if near.x >= 0:
			var w: Vector3 = nav_grid.cell_to_world(near)
			a.position = Vector3(w.x, 0.0, w.z)
	a.position.y = terrain_data.get_height(a.position.x, a.position.z)
	if a.body != null:
		a.body.position = a.position
	a.roll_speed = 0.0
	a.roll_momentum = false
	a.roll_damage_frac = 0.0
	if not a.is_alive():
		_lay_corpse(a)
		return
	a.state = Animal.State.FLEE
	a.timer = Balance.ANIMAL_CALM_TIME
	a.home = a.position
	_stop(a)
	if a.plague and (_can_bite(a.foe) or _foe_for(a.foe_vehicle, a.position) != null):
		_start_fight(a)   # who threw it gets bitten


## Dies in the water (landing, rolling in): killed if still alive, and the corpse sinks at once.
func _drown(a: Animal) -> void:
	a.velocity = Vector3.ZERO
	a.lift = 0.0
	if a.is_alive():
		a.state = Animal.State.FLY   # keeps hurt() from laying the corpse before it is marked drowned
		hurt(a, a.health)
	_lay_corpse(a, true)


## Off the rim of the disc (phase 10j): gone at once, no corpse.
func _fall_into_void(a: Animal) -> void:
	if a.is_alive():
		hurt(a, a.health)
	_lay_corpse(a)
	a.corpse_time = Balance.CORPSE_DURATION + Balance.CORPSE_SINK_DURATION


## Turns `a` into a corpse where it is: it stops, loses its click body, lies
## Balance.CORPSE_DURATION and then sinks (a drowned one sinks at once).
func _lay_corpse(a: Animal, drowned: bool = false) -> void:
	_leave_herd(a)
	_stop(a)
	a.clear_food()
	a.burn_time = 0.0
	a.burn_source = null
	a.velocity = Vector3.ZERO
	if a.state != Animal.State.DEAD:
		a.state = Animal.State.DEAD
		a.corpse_time = 0.0
		a.lift = 0.0
	if drowned and not a.drowned:
		a.drowned = true
		a.corpse_time = maxf(a.corpse_time, Balance.CORPSE_DURATION)
	if a.body != null and is_instance_valid(a.body):
		a.body.queue_free()
	a.body = null


func _tick_corpse(a: Animal, delta: float) -> void:
	a.corpse_time += delta
	var sunk: float = clampf((a.corpse_time - Balance.CORPSE_DURATION) / Balance.CORPSE_SINK_DURATION, 0.0, 1.0)
	a.lift = -Balance.CORPSE_SINK_DEPTH * sunk


func _water_at(x: float, z: float) -> bool:
	return terrain_data.has_ground(x, z) \
		and terrain_data.get_height(x, z) <= TerrainData.SEA_LEVEL + Unit.WATER_EPS


## Flat vector down the slope at `pos` (its length is the steepness), as Unit._downhill_vector.
func _downhill(pos: Vector3) -> Vector3:
	var e: float = 0.5
	var dx: float = terrain_data.get_height(pos.x + e, pos.z) - terrain_data.get_height(pos.x - e, pos.z)
	var dz: float = terrain_data.get_height(pos.x, pos.z + e) - terrain_data.get_height(pos.x, pos.z - e)
	return Vector3(-dx / (2.0 * e), 0.0, -dz / (2.0 * e))


# --- Population ------------------------------------------------------------------------

## Living animals in the world.
func alive_count() -> int:
	var n: int = 0
	for a in animals:
		if a.is_alive():
			n += 1
	return n


## Corpses that have lain and sunk leave the world: the list, their herd, their click body.
func _remove_dead() -> void:
	for i in range(animals.size() - 1, -1, -1):
		var a: Animal = animals[i]
		if not a.corpse_done():
			continue
		animals.remove_at(i)
		if a.herd >= 0 and a.herd < herds.size():
			(herds[a.herd] as Array).erase(a)
		if a.body != null and is_instance_valid(a.body):
			a.body.queue_free()
		a.body = null
		a.foe = null
		a.foe_vehicle = null
		a.last_attacker = null
		animal_removed.emit(a)


func _tick_population(delta: float) -> void:
	for h in range(herds.size()):
		_birth_timers[h] -= delta
		if _birth_timers[h] <= 0.0:
			_birth_timers[h] = _rng.randf_range(Balance.ANIMAL_BIRTH_TIME_MIN, Balance.ANIMAL_BIRTH_TIME_MAX)
			var herd: Array = herds[h]
			var plague: bool = _has_plague(herd)
			if plague:
				_birth_timers[h] /= Balance.PLAGUE_BIRTH_FACTOR
			# Still too large: the split at the birth found no room, so it tries again.
			if not herd.is_empty() and herd.size() > _largest(herd[0] as Animal):
				if plague:
					_split_plague(h)
				else:
					split_herd(h)
			if start_feeding(h) != null and _rng.randf() < second_mother_chance(herd.size()) \
					and start_feeding(h, true) != null and _rng.randf() < third_mother_chance(herd.size()):
				start_feeding(h, true)
	if not immigration:
		return
	_immigration_timer -= delta
	if _immigration_timer <= 0.0:
		_immigration_timer = Balance.ANIMAL_IMMIGRATION_TIME
		if animal_cap() > 0 and float(alive_count()) < float(animal_cap()) * Balance.ANIMAL_IMMIGRATION_BELOW:
			immigrate()


## Chance that a second mother of a herd of `size` sets out along with the first (user spec
## 2026-12-22).
static func second_mother_chance(size: int) -> float:
	var table: Array[float] = Balance.ANIMAL_SECOND_MOTHER_CHANCE
	return table[clampi(size, 0, table.size() - 1)]


## Chance that a third mother sets out when the second one does (user spec 2026-12-22).
static func third_mother_chance(size: int) -> float:
	var table: Array[float] = Balance.ANIMAL_THIRD_MOTHER_CHANCE
	return table[clampi(size, 0, table.size() - 1)]


## Is a grown (or with `any_age` any) plague animal in `herd`, other than `except`?
static func _has_plague(herd: Array, any_age: bool = true, except: Animal = null) -> bool:
	for b: Animal in herd:
		if b.plague and b != except and (any_age or b.is_grown()):
			return true
	return false


## Will a young one of `mother` be plague (user spec 2026-12-22: one plague parent is
## enough)? She is, or a grown one of her herd is, or one of her species stands near.
func plague_birth(mother: Animal) -> bool:
	if mother.plague:
		return true
	if mother.herd >= 0 and mother.herd < herds.size() \
			and _has_plague(herds[mother.herd], false, mother):
		return true
	return _plague_mate_near(mother)


func _plague_mate_near(mother: Animal) -> bool:
	for b in animals_near(mother.position, Balance.PLAGUE_MATE_RADIUS):
		if b.plague and b != mother and b.is_grown() and b.is_monkey() == mother.is_monkey():
			return true
	return false


## The mother of herd `h` when it may have a young one now: the world has room
## (animal_cap), none of it is fleeing or already feeding, it counts two grown animals,
## it is not past its largest size, and no building stands near. null otherwise. A herd
## with plague animals minds neither the buildings nor its busy members (one feeding at a
## time), and a plague animal near stands in for a missing partner. `second`: one feeding
## already does not matter (start_feeding).
func birth_mother(h: int, second: bool = false) -> Animal:
	if h < 0 or h >= herds.size():
		return null
	var herd: Array = herds[h]
	if herd.is_empty() or herd.size() > _largest(herd[0] as Animal):
		return null
	var plague: bool = _has_plague(herd)
	var mother: Animal = null
	var grown: int = 0
	var centre: Vector3 = Vector3.ZERO
	for b: Animal in herd:
		centre += b.position
		if b.is_grown():
			grown += 1
		if b.state == Animal.State.FLEE or b.state == Animal.State.FEED or b.is_tumbling() \
				or b.is_burning() or b.state == Animal.State.FIGHT:
			if b.state == Animal.State.FEED:
				if not second:
					return null
			elif not plague:
				return null   # fleeing, feeding, thrown or tumbling: no young now
			continue
		if b.is_grown() and (mother == null
				or (mother.kind == Animal.Kind.STAG and b.kind != Animal.Kind.STAG)):
			mother = b
	centre /= float(herd.size())
	if mother == null or (grown < 2 and not _plague_mate_near(mother)):
		return null
	if not plague and _building_within(centre, Balance.ANIMAL_BUILDING_AVOID):
		return null
	return mother if alive_count() < animal_cap(plague_birth(mother)) else null


## Largest herd of `a`'s kind; a herd above it splits.
static func _largest(a: Animal) -> int:
	return Balance.ANIMAL_MONKEY_HERD_MAX if a.is_monkey() else Balance.ANIMAL_DEER_HERD_MAX


## A birth starts (user spec 2026-12-21: before a young one an animal eats one wood of a
## tree next to it): the mother of herd `h` (birth_mother) walks to the nearest tree with
## wood within ANIMAL_FEED_RADIUS that no woodcutter has claimed, to a free cell beside
## it reachable in a straight line, and eats there for ANIMAL_FEED_TIME (_tick_feeding).
## Returns the mother, or null when the herd may not or no such tree stands near. `second`:
## another mother besides the one already feeding, at a tree of her own (user spec 2026-12-22).
## A plague mother goes for the nearest tree or wood pile (_to_nearest_food).
func start_feeding(h: int, second: bool = false) -> Animal:
	var mother: Animal = birth_mother(h, second)
	if mother == null:
		return null
	var taken: Array[Node3D] = []
	for b: Animal in herds[h]:
		if b.food() != null:
			taken.append(b.food())
	if mother.plague:
		var found: Node3D = _to_nearest_food(mother, taken)
		if found == null:
			return null
		mother.state = Animal.State.FEED
		mother.set_food(found)
		mother.timer = Balance.ANIMAL_FEED_TIME
		if not mother.is_moving() or _flat(mother.target - mother.position).length() < 0.05:
			_arrive(mother)
		return mother
	var best: TreeResource = null
	var best_spot: Vector3 = Vector3.INF
	var best_d: float = INF
	for tree: TreeResource in _feed_trees_near(mother.position):
		if taken.has(tree):
			continue
		var spot: Vector3 = _spot_beside(tree, mother.position)
		if spot == Vector3.INF:
			continue
		var d: float = _flat(spot - mother.position).length()
		if d < best_d:
			best_d = d
			best = tree
			best_spot = spot
	if best == null:
		return null
	mother.state = Animal.State.FEED
	mother.feed_tree = best
	mother.timer = Balance.ANIMAL_FEED_TIME
	if best_d < 0.05:
		_arrive(mother)
	else:
		_go(mother, best_spot, mother.walk_speed())
	return mother


## Sends a plague animal (a mother, or one fresh from the spell) to the nearest tree or
## wood pile with wood (user spec 2026-12-28), whoever tends it, but none of `taken`: rings
## of PLAGUE_FEED_RINGS around it, then the whole map. A blocked straight way is walked
## around; the few nearest are tried until one can be reached. Returns that TreeResource
## or WoodPile, or null; the caller sets the state.
func _to_nearest_food(mother: Animal, taken: Array[Node3D] = []) -> Node3D:
	if tree_manager == null:
		return null
	var piles: Array = []   # [distance, pile]
	if wood_pile_manager != null:
		for pile: WoodPile in wood_pile_manager.piles:
			if _edible(pile) and not taken.has(pile):
				piles.append([_flat(pile.position - mother.position).length(), pile])
	var tries: int = PLAGUE_TREE_TRIES
	var seen: float = -1.0
	for ring in range(Balance.PLAGUE_FEED_RINGS.size() + 1):
		var whole: bool = ring >= Balance.PLAGUE_FEED_RINGS.size()
		var radius: float = INF if whole else Balance.PLAGUE_FEED_RINGS[ring]
		# [distance, tree or pile], those of the inner rings are done
		var found: Array = piles.filter(func(e: Array) -> bool: return e[0] > seen and e[0] <= radius)
		for tree: TreeResource in (tree_manager.trees if whole
				else tree_manager._trees_in_buckets(mother.position, radius)):
			if not _edible(tree) or taken.has(tree):
				continue
			var d: float = _flat(tree.position - mother.position).length()
			if d > seen and d <= radius:
				found.append([d, tree])
		seen = radius
		found.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		for entry: Array in found:
			var food: Node3D = entry[1]
			var spot: Vector3 = _spot_beside(food, mother.position, false)
			if spot == Vector3.INF or not nav_grid.same_island(mother.position, spot):
				continue
			if _go_around(mother, spot, mother.flee_speed() * Balance.PLAGUE_TROT):
				return food
			tries -= 1
			if tries <= 0:
				return null
	return null


## Has `food` (a tree or a wood pile, may be freed) wood to eat, and does not burn? Of a
## pile only the logs count: boards are no food.
static func _edible(food) -> bool:
	if not is_instance_valid(food) or food.is_queued_for_deletion() or food.is_burning():
		return false
	if food is WoodPile:
		return food.amount > 0
	return not food.felled_flag and food.wood_yield() > 0


## Trees within ANIMAL_FEED_RADIUS of `pos` with wood to eat: standing, not burning,
## not claimed by a woodcutter. Bucket order (deterministic).
func _feed_trees_near(pos: Vector3) -> Array[TreeResource]:
	var out: Array[TreeResource] = []
	if tree_manager == null:
		return out
	for tree: TreeResource in tree_manager._trees_in_buckets(pos, Balance.ANIMAL_FEED_RADIUS):
		if not is_instance_valid(tree) or tree.felled_flag or tree.is_burning() \
				or tree.wood_yield() <= 0 or _claimed(tree):
			continue
		if _flat(tree.position - pos).length() <= Balance.ANIMAL_FEED_RADIUS:
			out.append(tree)
	return out


## A living woodcutter holds `tree` (a dead one's claim does not count).
static func _claimed(tree: TreeResource) -> bool:
	for w: Variant in tree.claimers:
		if w != null and is_instance_valid(w):
			return true
	return false


## The walkable cell beside `food`, a tree or a wood pile (the ring just outside the cells a
## tree blocks, within _feed_reach: a thorn bush's far corners are too far) nearest to `from` and reachable
## from it in a straight line (`straight` false: whatever lies between); INF when there is
## none.
func _spot_beside(food: Node3D, from: Vector3, straight: bool = true) -> Vector3:
	var c: Vector2i = nav_grid.world_to_cell(food.position)
	var ring: int = 1 + ((food as TreeResource).blocked_cells() if food is TreeResource else 0)
	var reach: float = _feed_reach(food)
	var best: Vector3 = Vector3.INF
	var best_d: float = INF
	for dz in range(-ring, ring + 1):
		for dx in range(-ring, ring + 1):
			if maxi(absi(dx), absi(dz)) != ring:
				continue
			var n: Vector2i = c + Vector2i(dx, dz)
			if not terrain_data.in_disc(n) or not nav_grid.is_cell_walkable(n):
				continue
			var p: Vector3 = nav_grid.cell_to_world(n)
			if _flat(p - food.position).length() > reach:
				continue
			var d: float = _flat(p - from).length()
			if d < best_d and (not straight or line_free(from, p)):
				best_d = d
				best = p
	return best


## A feeding animal: on its way it waits for _move; at the tree (a plague animal: or wood
## pile) it eats until its timer runs out, then that loses one wood (PLAGUE_WOOD_PER_BIRTH)
## and the young is born. It gives up (grazes on, no young) when the tree or pile is gone, burns, has no wood left or a woodcutter claimed it,
## or when it stopped short of it.
func _tick_feeding(a: Animal) -> void:
	if a.is_moving():
		return
	var food: Node3D = a.food()
	if food == null or not _edible(food) \
			or (not a.plague and food is TreeResource and _claimed(food as TreeResource)) \
			or _flat(food.position - a.position).length() > _feed_reach(food) + 0.01:
		_end_feeding(a)
		return
	if a.timer > 0.0:
		return
	var bites: int = Balance.PLAGUE_WOOD_PER_BIRTH if a.plague else 1
	var eaten: int = wood_pile_manager.take_from_pile(food as WoodPile, bites) if food is WoodPile \
		else tree_manager.browse_tree(food as TreeResource, bites)
	_end_feeding(a)
	if eaten > 0:
		give_birth(a)


## How near (flat) an animal stands to eat from `food`: ANIMAL_FEED_REACH, at a tree from
## the edge of the cells it blocks.
static func _feed_reach(food: Node3D) -> float:
	return Balance.ANIMAL_FEED_REACH + ((food as TreeResource).reach_extra() if food is TreeResource else 0.0)


func _end_feeding(a: Animal) -> void:
	a.clear_food()
	a.state = Animal.State.GRAZE
	a.timer = _rng.randf_range(Balance.ANIMAL_GRAZE_TIME_MIN, Balance.ANIMAL_GRAZE_TIME_MAX)


## The young one of `mother` (after she ate): beside her, small, in her herd, which
## splits when it is now larger than its largest size (split_herd). Checks the room in
## the world and the herd size again (both may have changed while she ate; up to two over
## the largest size are fine, the young ones of the other mothers). Returns the young one, or null.
func give_birth(mother: Animal) -> Animal:
	var h: int = mother.herd
	if not mother.is_alive() or h < 0 or h >= herds.size():
		return null
	var plague: bool = plague_birth(mother)
	if alive_count() >= animal_cap(plague):
		return null
	if mother.plague:
		mother.home = mother.position   # the plague moves on with the trees
	var herd: Array = herds[h]
	var largest: int = _largest(mother)
	if herd.size() > largest + 2:
		return null
	var pos: Vector3 = _free_spot_near(mother.position, 1.5)
	if pos == Vector3.INF:
		return null
	var kind: Animal.Kind = Animal.Kind.MONKEY if mother.is_monkey() \
		else (Animal.Kind.STAG if _rng.randf() < 0.5 else Animal.Kind.DEER)
	var young: Animal = add_animal(kind, pos, h)
	young.age = 0.0
	young.home = mother.home
	young.facing = mother.facing
	if plague:
		make_plague(young)
	if herd.size() > largest:
		if _has_plague(herd):
			_split_plague(h)
		else:
			split_herd(h)
	return young


## A herd with plague animals splits where it stands: every second grown and every second
## young animal form the new herd. It needs four grown ones (both herds breed on), else it
## waits and tries again at its next birth time. Returns the new herd's index or -1.
func _split_plague(h: int) -> int:
	var herd: Array = herds[h]
	var grown: Array = herd.filter(func(b: Animal) -> bool: return b.is_grown())
	if grown.size() < 4:
		return -1
	var young: Array = herd.filter(func(b: Animal) -> bool: return not b.is_grown())
	var n: int = _new_herd()
	_birth_timers[n] /= Balance.PLAGUE_BIRTH_FACTOR
	for group: Array in [grown, young]:
		for i in range(1, group.size(), 2):
			var b: Animal = group[i]
			herd.erase(b)
			b.herd = n
			(herds[n] as Array).append(b)
	return n


## Half of the grown animals of herd `h` (at least two) found a herd of their own: they
## walk off together to a spot 30 to 60 m away with trees, clear of buildings and the
## other herds, reachable in a straight line. Returns the new herd's index, -1 when no
## spot was found: the herd stays as it is, bears no young and tries again at its next
## birth time (_tick_population, user spec 2026-12-22).
func split_herd(h: int) -> int:
	var herd: Array = herds[h]
	var movers: Array[Animal] = []
	var count: int = herd.size() / 2
	for i in range(herd.size() - 1, -1, -1):
		if movers.size() >= count:
			break
		var b: Animal = herd[i]
		if b.is_grown() and b.state != Animal.State.FLEE and b.state != Animal.State.FEED \
				and not b.is_tumbling():
			movers.append(b)
	if movers.size() < 2:
		return -1
	var centre: Vector3 = Vector3.ZERO
	for b: Animal in movers:
		centre += b.position
	centre /= float(movers.size())
	var monkeys: bool = movers[0].is_monkey()
	var need: int = Balance.ANIMAL_SPAWN_TREES_MONKEY if monkeys else Balance.ANIMAL_SPAWN_TREES_DEER
	var spot: Vector3 = Vector3.INF
	for t in range(SPAWN_TRIES / 2):
		var ang: float = _rng.randf() * TAU
		var d: float = _rng.randf_range(Balance.ANIMAL_SPLIT_DISTANCE_MIN, Balance.ANIMAL_SPLIT_DISTANCE_MAX)
		var p: Vector3 = centre + Vector3(cos(ang) * d, 0.0, sin(ang) * d)
		var cell: Vector2i = nav_grid.world_to_cell(p)
		if not terrain_data.in_disc(cell) or not nav_grid.is_cell_walkable(cell):
			continue
		if _trees_near(p) < need or _building_within(p, Balance.ANIMAL_BUILDING_AVOID):
			continue
		if _crowded(p, h) or not line_free(centre, p):
			continue
		spot = p
		break
	if spot == Vector3.INF:
		return -1
	var n: int = _new_herd()
	for b: Animal in movers:
		herd.erase(b)
		b.herd = n
		(herds[n] as Array).append(b)
		var goal: Vector3 = spot + (b.position - centre) * 0.5
		if not line_free(b.position, goal):
			goal = spot
		b.home = goal
		b.state = Animal.State.WANDER
		_go(b, goal, b.walk_speed())
	return n


## A small herd wanders in where no one sees it (the world was hunted out; only with
## `immigration`, the tick checks it). Returns the animals that came.
func immigrate() -> int:
	var monkeys: bool = _rng.randf() < Balance.ANIMAL_MONKEY_SHARE
	var spot: Vector3 = _find_herd_spot(monkeys, true)
	if spot == Vector3.INF:
		return 0
	var size: int = Balance.ANIMAL_MONKEY_HERD_MIN if monkeys else Balance.ANIMAL_DEER_HERD_MIN
	return _spawn_herd(monkeys, mini(size, animal_cap() - alive_count()), spot)


# --- Save game ---------------------------------------------------------------------------

## Plain data of every animal, herd and the generator (GameSnapshot "animals"). A fight of a
## plague animal is not saved: after loading it grazes until it is struck again.
func save_state() -> Dictionary:
	var index: Dictionary = {}
	var list: Array = []
	for i in range(animals.size()):
		var a: Animal = animals[i]
		index[a] = i
		var fights: bool = a.state == Animal.State.FIGHT
		list.append({"kind": int(a.kind), "id": a.id, "pos": a.position, "facing": a.facing,
			"target": a.position if fights else a.target, "home": a.home,
			"state": int(Animal.State.GRAZE) if fights else int(a.state), "timer": a.timer,
			"speed": 0.0 if fights else a.speed, "health": a.health, "age": a.age,
			"plague": a.plague, "path": PackedVector3Array() if fights else a.path.duplicate(),
			"sprint": a.sprint_left, "exhausted": a.exhausted_left, "lift": a.lift,
			"burn": a.burn_time, "burn_frac": a.burn_frac, "burn_from": a.burn_from,
			"velocity": a.velocity, "fall_damage": a.fall_damage, "air_time": a.air_time,
			"roll_dir": a.roll_dir, "roll_speed": a.roll_speed, "roll_momentum": a.roll_momentum,
			"roll_time": a.roll_time, "roll_min": a.roll_min, "roll_damage": a.roll_damage_frac,
			"roll_probe": a.roll_probe_pos, "roll_probe_timer": a.roll_probe_timer,
			"corpse": a.corpse_time, "drowned": a.drowned, "trampled": a.trample_left,
			"feed": tree_manager.tree_cell(a.feed_tree) if tree_manager != null
				and a.feed_tree != null and is_instance_valid(a.feed_tree) else Vector2i(-1, -1)})
		if _edible(a.feed_pile):
			list[i]["feed_pile"] = Vector2(a.feed_pile.position.x, a.feed_pile.position.z)
	var herd_list: Array = []
	for herd in herds:
		herd_list.append((herd as Array).map(func(a: Animal) -> int: return int(index[a])))
	return {"animals": list, "herds": herd_list, "birth_timers": _birth_timers.duplicate(),
		"fixed_capacity": fixed_capacity, "immigration": _immigration_timer, "think_phase": _think_phase,
		"next_id": _next_id, "rng_seed": _rng.seed, "rng_state": _rng.state}


## Rebuilds the animals of a save (after setup; replaces any there are).
func load_state(d: Dictionary) -> void:
	for a in animals:
		if a.body != null and is_instance_valid(a.body):
			a.body.queue_free()
	animals.clear()
	herds.clear()
	_birth_timers.clear()
	var built: Array[Animal] = []
	for e: Dictionary in d.get("animals", []):
		var a: Animal = _make_animal(int(e.get("kind", 0)) as Animal.Kind, e.get("pos", Vector3.ZERO))
		a.id = int(e.get("id", a.id))
		a.position = e.get("pos", a.position)
		a.body.position = a.position
		a.facing = e.get("facing", a.facing)
		a.target = e.get("target", a.position)
		a.home = e.get("home", a.position)
		a.state = int(e.get("state", 0)) as Animal.State
		a.timer = float(e.get("timer", 0.0))
		a.speed = float(e.get("speed", 0.0))
		a.path = e.get("path", PackedVector3Array())
		if bool(e.get("plague", false)):
			make_plague(a)
		a.health = mini(int(e.get("health", a.max_health)), a.max_health)   # saves from before the 2026-12-21 hit points
		a.age = float(e.get("age", Balance.ANIMAL_GROW_TIME))
		a.sprint_left = float(e.get("sprint", Balance.ANIMAL_SPRINT_TIME))
		a.exhausted_left = float(e.get("exhausted", 0.0))
		a.lift = float(e.get("lift", 0.0))
		a.burn_time = float(e.get("burn", 0.0))
		a.burn_frac = float(e.get("burn_frac", 0.0))
		a.burn_from = e.get("burn_from", a.position)
		a.velocity = e.get("velocity", Vector3.ZERO)
		a.fall_damage = int(e.get("fall_damage", 0))
		a.air_time = float(e.get("air_time", 0.0))
		a.roll_dir = e.get("roll_dir", Vector3.ZERO)
		a.roll_speed = float(e.get("roll_speed", 0.0))
		a.roll_momentum = bool(e.get("roll_momentum", false))
		a.roll_time = float(e.get("roll_time", 0.0))
		a.roll_min = float(e.get("roll_min", 0.0))
		a.roll_damage_frac = float(e.get("roll_damage", 0.0))
		a.roll_probe_pos = e.get("roll_probe", a.position)
		a.roll_probe_timer = float(e.get("roll_probe_timer", 0.0))
		a.corpse_time = float(e.get("corpse", 0.0))
		a.drowned = bool(e.get("drowned", false))
		a.trample_left = float(e.get("trampled", 0.0))
		a.herd = -1   # set below for the living (a corpse belongs to no herd)
		if a.is_corpse() and a.body != null:
			a.body.queue_free()   # corpses have no click body
			a.body = null
		var feed: Vector2i = e.get("feed", Vector2i(-1, -1))
		if feed.x >= 0 and tree_manager != null:
			a.feed_tree = tree_manager.tree_at(feed)
		if e.has("feed_pile") and wood_pile_manager != null:
			var spot: Vector2 = e["feed_pile"]
			for pile: WoodPile in wood_pile_manager.piles:
				if Vector2(pile.position.x, pile.position.z).distance_to(spot) < 0.01 and _edible(pile):
					a.feed_pile = pile
					break
		if a.state == Animal.State.FEED and a.food() == null:
			a.state = Animal.State.GRAZE   # its tree or pile is not in the save any more
		built.append(a)
	var timers: Array = d.get("birth_timers", [])
	var herd_list: Array = d.get("herds", [])
	for h in range(herd_list.size()):
		var herd: Array[Animal] = []
		for i in herd_list[h]:
			if int(i) >= 0 and int(i) < built.size():
				built[int(i)].herd = h
				herd.append(built[int(i)])
		herds.append(herd)
		_birth_timers.append(float(timers[h]) if h < timers.size() else Balance.ANIMAL_BIRTH_TIME_MAX)
	fixed_capacity = int(d.get("fixed_capacity", -1))
	_immigration_timer = float(d.get("immigration", Balance.ANIMAL_IMMIGRATION_TIME))
	_think_phase = int(d.get("think_phase", 0))
	_next_id = maxi(int(d.get("next_id", built.size())), built.size())
	_harm_dirty = true
	_rng.seed = int(d.get("rng_seed", _rng.seed))
	_rng.state = int(d.get("rng_state", _rng.state))


# --- Area damage (plans/10p stage 2) -------------------------------------------------------------
# Every area and trample damage of the game reaches the animals through these (callers go
# through AnimalHarm). Animals are no unit's target: these are the only ways they get hurt
# besides a hunt or an attack order (stages 3/4).

## Living animals within `radius` (flat) of `at`, flying and tumbling ones included, in a
## fixed order (bucket by bucket, each in list order). Corpses are not hit.
func animals_near(at: Vector3, radius: float) -> Array[Animal]:
	var out: Array[Animal] = []
	if animals.is_empty() or radius < 0.0:
		return out
	if _harm_dirty:
		_rebuild_harm_buckets()
	if _harm_buckets.is_empty():
		return out
	var lo: Vector2i = Vector2i(floori((at.x - radius) / HARM_CELL), floori((at.z - radius) / HARM_CELL))
	var hi: Vector2i = Vector2i(floori((at.x + radius) / HARM_CELL), floori((at.z + radius) / HARM_CELL))
	var r2: float = radius * radius
	for bz in range(lo.y, hi.y + 1):
		for bx in range(lo.x, hi.x + 1):
			var bucket: Variant = _harm_buckets.get(Vector2i(bx, bz))
			if bucket == null:
				continue
			for a: Animal in bucket:
				var dx: float = a.position.x - at.x
				var dz: float = a.position.z - at.z
				if dx * dx + dz * dz <= r2 and a.is_alive():
					out.append(a)
	return out


func _rebuild_harm_buckets() -> void:
	_harm_dirty = false
	_harm_buckets.clear()
	for a in animals:
		if not a.is_alive() or a.guide:
			continue
		var key: Vector2i = Vector2i(floori(a.position.x / HARM_CELL), floori(a.position.z / HARM_CELL))
		var bucket: Variant = _harm_buckets.get(key)
		if bucket == null:
			_harm_buckets[key] = [a]
		else:
			(bucket as Array).append(a)


## `amount` to every living animal within `radius` of `at` (fliers too); the survivors run
## from `at`. Returns how many were hit.
func damage_in_radius(at: Vector3, radius: float, amount: int, attacker: Node = null,
		skip: Animal = null) -> int:
	var hit: int = 0
	for a in animals_near(at, radius):
		if a == skip:
			continue   # the direct target of the blow took its own hit (a hunt's fireball)
		hurt(a, amount, attacker, at)
		hit += 1
	return hit


## Sets every animal on the ground within `radius` of `at` alight (fliers pass over the
## fire, as the units do). Returns how many.
func ignite_in_radius(at: Vector3, radius: float, attacker: Node = null, contact: bool = true) -> int:
	var hit: int = 0
	for a in animals_near(at, radius):
		if a.state == Animal.State.FLY:
			continue
		ignite(a, at, attacker, contact)
		hit += 1
	return hit


## Lifts `a` like Unit.apply_lift: `horizontal` along the flat `dir` (its own facing when
## `dir` is flat zero — no dice: the animals keep out of the global random stream),
## `vertical` up. One already in the air is pushed less sideways but higher, and never
## above the throw ceiling (what no longer fits goes sideways, as for the units).
func lift(a: Animal, dir: Vector3, horizontal: float, vertical: float, fall_damage: int = 0) -> void:
	if a == null or not a.is_alive():
		return
	var flat: Vector3 = _flat(dir)
	flat = flat.normalized() if flat.length_squared() > 0.000001 else a.facing
	var h: float = horizontal
	var v: float = vertical
	if a.state == Animal.State.FLY:
		h *= Balance.LIFT_AIRBORNE_PUSH_FACTOR
		v += Balance.LIFT_AIRBORNE_BONUS
		var room: float = Balance.LIFT_MAX_HEIGHT - a.lift
		var budget: float = sqrt(2.0 * Unit.THROW_GRAVITY * room) if room > 0.0 else 0.0
		budget = maxf(budget - a.velocity.y, 0.0)
		if v > budget:
			h += (v - budget) * Balance.LIFT_SIDEWAYS_TRANSFER
			v = budget
	throw_animal(a, flat * h + Vector3.UP * v, fall_damage)


## Trample damage of a moving body (golem, steam tank): every animal on the ground under
## it takes `damage`, then not again for `interval` seconds (Animal.trample_left). Under it
## means inside one of `circles` (x, radius, z: a golem's limbs) or, without circles,
## within `radius` of `at`. Animals are outside the body's target cap. Returns how many.
func trample(attacker: Node, at: Vector3, radius: float, circles: PackedVector3Array,
		damage: int, interval: float) -> int:
	if damage <= 0:
		return 0
	var reach: float = radius
	for c in circles:
		reach = maxf(reach, Vector2(c.x - at.x, c.z - at.z).length() + c.y)
	var hit: int = 0
	for a in animals_near(at, reach):
		if a.state == Animal.State.FLY or a.trample_left > 0.0:
			continue
		if not circles.is_empty():
			var under: bool = false
			for c in circles:
				if Vector2(a.position.x - c.x, a.position.z - c.z).length() <= c.y:
					under = true
					break
			if not under:
				continue
		a.trample_left = interval
		hurt(a, damage, attacker, at)
		hit += 1
	return hit


# --- Queries ---------------------------------------------------------------------------------

## Does killing `a` bring meat? A wild one always, a plague animal in one of ten cases.
func yields_meat(a: Animal) -> bool:
	return not a.plague or _rng.randf() < Balance.PLAGUE_MEAT_CHANCE


## Living grown animals of herd `herd` that nobody hunts.
func unhunted_grown(herd: int) -> int:
	if herd < 0 or herd >= herds.size():
		return 0
	var n: int = 0
	for a: Animal in herds[herd]:
		if a.is_alive() and a.is_grown() and a.hunters == 0:
			n += 1
	return n


## The animal with this id (save games), or null.
func by_id(id: int) -> Animal:
	for a in animals:
		if a.id == id:
			return a
	return null


## Living animals in a drawn area (Rect2 hull plus quad, as TreeManager.area_trees) that
## `tribe_id` sees.
func in_area(area: Rect2, poly: PackedVector2Array, tribe_id: int) -> Array[Animal]:
	var out: Array[Animal] = []
	for a in animals:
		if a.is_alive() and not a.is_corpse() and not a.guide \
				and TreeManager.point_in_area(Vector2(a.position.x, a.position.z), area, poly) \
				and AnimalHarm.visible_to(tribe_id, a.position):
			out.append(a)
	return out


## Next quarry of an area hunt (Brave.order_hunt_area) for a hunter at `from`: any animal the
## tribe sees inside the area, or one of the `ordered` herds up to HUNT_AREA_STRAY beyond it
## (seen or not: they were marked by the order and fled). The nearest, each hunter already on
## it counting as HUNT_SHARE_PENALTY metres; not those in `skip`; null when there is none.
func next_in_area(area: Rect2, poly: PackedVector2Array, ordered: PackedInt32Array, from: Vector3,
		tribe_id: int, skip: Dictionary) -> Animal:
	var best: Animal = null
	var best_d: float = INF
	var wide: Rect2 = area.grow(Balance.HUNT_AREA_STRAY)
	for a in animals:
		if not a.is_alive() or a.is_corpse() or a.guide or skip.has(a):
			continue
		var p: Vector2 = Vector2(a.position.x, a.position.z)
		if not wide.has_point(p):
			continue
		var d: float = _flat(a.position - from).length() \
			+ float(a.hunters) * Balance.HUNT_SHARE_PENALTY
		if d >= best_d:
			continue
		if not (a.herd >= 0 and ordered.has(a.herd)) \
				and not (TreeManager.point_in_area(p, area, poly)
					and AnimalHarm.visible_to(tribe_id, a.position)):
			continue
		if not nav_grid.same_island(from, a.position):
			continue
		best_d = d
		best = a
	return best


## The nearest living animal of herd `herd` (on the ground or in the air) within `radius`
## of `from`, or null — the next quarry for a hunter whose own was killed by someone else
## (plans/10p stage 3).
func next_in_herd(herd: int, from: Vector3, radius: float) -> Animal:
	if herd < 0 or herd >= herds.size():
		return null
	var best: Animal = null
	var best_d: float = radius * radius
	for a in herds[herd]:
		if not a.is_alive() or a.is_corpse():
			continue
		var d: float = _flat(a.position - from).length_squared()
		if d <= best_d:
			best_d = d
			best = a
	return best


## True when a straight walk from `from` to `to` stays on walkable cells.
func line_free(from: Vector3, to: Vector3) -> bool:
	var flat: Vector3 = (to - from) * Vector3(1, 0, 1)
	var len: float = flat.length()
	var steps: int = maxi(1, int(ceil(len / LINE_STEP)))
	for i in range(1, steps + 1):
		var p: Vector3 = from + flat * (float(i) / float(steps))
		if not nav_grid.is_cell_walkable(nav_grid.world_to_cell(p)):
			return false
	return true


## How far (metres, up to `max_dist`) a straight run from `from` along `dir` stays on
## walkable cells.
func free_run(from: Vector3, dir: Vector3, max_dist: float) -> float:
	var steps: int = int(max_dist / LINE_STEP)
	for i in range(1, steps + 1):
		var p: Vector3 = from + dir * (float(i) * LINE_STEP)
		if not terrain_data.in_disc(nav_grid.world_to_cell(p)) \
				or not nav_grid.is_cell_walkable(nav_grid.world_to_cell(p)):
			return float(i - 1) * LINE_STEP
	return float(steps) * LINE_STEP


func _trees_near(pos: Vector3) -> int:
	# Ferns count as trees for the animals: cover and food (user spec 2026-12-22).
	return tree_manager.count_trees_near(pos, Balance.ANIMAL_TREE_RADIUS, true) \
		if tree_manager != null else 0


func _building_within(pos: Vector3, radius: float) -> bool:
	return _nearest_building_dist(pos, radius) < radius


## Flat distance from `pos` to the centre of the nearest standing building, capped at `cap`.
func _nearest_building_dist(pos: Vector3, cap: float) -> float:
	if building_manager == null:
		return cap
	var best: float = cap
	for i in building_manager.building_indices_near(pos, cap):
		var b: Building = building_manager.buildings[i]
		if not is_instance_valid(b) or b._destroyed:
			continue
		var c: Vector2 = Vector2(
			(float(b.cell.x) + float(b.footprint.x) * 0.5) * TerrainData.CELL_SIZE,
			(float(b.cell.y) + float(b.footprint.y) * 0.5) * TerrainData.CELL_SIZE)
		best = minf(best, c.distance_to(Vector2(pos.x, pos.z)))
	return best


func _unit_within(pos: Vector3, radius: float) -> bool:
	if unit_manager == null:
		return false
	for u in unit_manager.units:
		if is_instance_valid(u) and u.state != Unit.State.DEAD \
				and Vector2(u.position.x - pos.x, u.position.z - pos.z).length() < radius:
			return true
	return false
