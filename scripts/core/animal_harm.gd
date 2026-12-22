class_name AnimalHarm extends RefCounted

## Where area damage reaches the neutral animals (plans/10p stage 2, user spec 2026-12-21:
## animals take every area and trample damage, without being anyone's target). Each damage
## source calls one of these next to its own unit query; they forward to the running
## AnimalManager (its area functions: animals_near, damage_in_radius, ...). Without
## animals in the match every call is a no-op.
##
## The manager is held as a plain Object on purpose: unit and spell scripts load this
## class before the autoloads exist (scripts run with -s, the test runner), and a typed
## reference would compile AnimalManager (Events) along with them.

static var _manager: Object = null


## The AnimalManager registers itself here (setup); the last one set up wins.
static func register(manager: Object) -> void:
	_manager = manager


## The spell Stampede: `count` plague animals around `at` (AnimalManager.spawn_plague).
## Returns how many appeared; 0 without an AnimalManager.
static func spawn_plague(at: Vector3, count: int) -> int:
	var m: Object = manager()
	return 0 if m == null else m.spawn_plague(at, count)


## Drops `manager` again if it is the registered one (it is being freed).
static func unregister(manager: Object) -> void:
	if _manager == manager:
		_manager = null


## The running AnimalManager, or null (no animals in this match, or it is gone).
static func manager() -> Object:
	if _manager != null and not is_instance_valid(_manager):
		_manager = null
	return _manager


## Living animals within `radius` (flat) of `at`, flying and tumbling ones included.
static func near(at: Vector3, radius: float) -> Array[Animal]:
	var m: Object = manager()
	if m == null:
		return [] as Array[Animal]
	return m.animals_near(at, radius)


## `amount` to every living animal within `radius` of `at` (fliers too); they flee from
## `at`. Returns how many were hit.
static func damage_in_radius(at: Vector3, radius: float, amount: int, attacker: Node = null,
		skip: Animal = null) -> int:
	var m: Object = manager()
	return 0 if m == null else m.damage_in_radius(at, radius, amount, attacker, skip)


## Panics the animals on the ground within `radius` of `at` (the swarm): they run from it, plague
## animals too (AnimalManager.scare_in_radius).
static func scare_in_radius(at: Vector3, radius: float) -> void:
	var m: Object = manager()
	if m != null:
		m.scare_in_radius(at, radius)


## Sets the animals on the ground within `radius` of `at` alight (AnimalManager.ignite;
## `contact` false: no contact hit, like Unit.scorch). Returns how many.
static func ignite_in_radius(at: Vector3, radius: float, attacker: Node = null,
		contact: bool = true) -> int:
	var m: Object = manager()
	return 0 if m == null else m.ignite_in_radius(at, radius, attacker, contact)


## Hurts one animal (AnimalManager.hurt). True when that killed it.
static func hurt(a: Animal, amount: int, attacker: Node = null, from: Vector3 = Vector3.INF) -> bool:
	var m: Object = manager()
	return false if m == null else m.hurt(a, amount, attacker, from)


## Sets one animal alight (AnimalManager.ignite).
static func ignite(a: Animal, source_pos: Vector3, attacker: Node = null, contact: bool = true) -> void:
	var m: Object = manager()
	if m != null:
		m.ignite(a, source_pos, attacker, contact)


## Lifts one animal like Unit.apply_lift (AnimalManager.lift).
static func lift(a: Animal, dir: Vector3, horizontal: float, vertical: float,
		fall_damage: int = 0) -> void:
	var m: Object = manager()
	if m != null:
		m.lift(a, dir, horizontal, vertical, fall_damage)


## Throws one animal (AnimalManager.throw_animal).
static func throw(a: Animal, velocity: Vector3, fall_damage: int = 0) -> void:
	var m: Object = manager()
	if m != null:
		m.throw_animal(a, velocity, fall_damage)


## A tornado takes, moves and lets go of one animal (AnimalManager.carry, carry_to,
## fling_from_carry).
static func carry(a: Animal, carrier: Object, fall_damage: int) -> bool:
	var m: Object = manager()
	return m != null and m.carry(a, carrier, fall_damage)


static func carry_to(a: Animal, at: Vector3, facing: Vector3) -> void:
	var m: Object = manager()
	if m != null:
		m.carry_to(a, at, facing)


static func fling_from_carry(a: Animal, velocity: Vector3) -> void:
	var m: Object = manager()
	if m != null:
		m.fling_from_carry(a, velocity)


## Knocks one animal into a roll (AnimalManager.start_roll).
static func roll(a: Animal, dir: Vector3, duration: float = Balance.MINI_ROLL_DURATION,
		initial_speed: float = 0.0) -> void:
	var m: Object = manager()
	if m != null:
		m.start_roll(a, dir, duration, initial_speed)


## Trample damage under a moving body (AnimalManager.trample).
static func trample(attacker: Node, at: Vector3, radius: float, circles: PackedVector3Array,
		damage: int, interval: float) -> int:
	var m: Object = manager()
	return 0 if m == null else m.trample(attacker, at, radius, circles, damage, interval)


# --- Hunting (plans/10p stage 3) -------------------------------------------------------------

## Straight walk from `from` to `to` on walkable cells only (AnimalManager.line_free);
## false without animals.
static func line_free(from: Vector3, to: Vector3) -> bool:
	var m: Object = manager()
	return m != null and m.line_free(from, to)


## Next quarry of the same herd (AnimalManager.next_in_herd); null without animals.
static func next_in_herd(herd: int, from: Vector3, radius: float) -> Animal:
	var m: Object = manager()
	return null if m == null else m.next_in_herd(herd, from, radius)


## Does `tribe_id` see an animal at the spot (FogOfWar.sees_animal)? Always without fog of
## war. A hunter also keeps the trail beyond its sight (Balance.HUNT_TRACK_RADIUS).
static func visible_to(tribe_id: int, pos: Vector3) -> bool:
	var fog: FogOfWar = FogOfWar.active
	return fog == null or not is_instance_valid(fog) or fog.sees_animal(tribe_id, pos)


## Living grown animals of herd `herd` that nobody hunts; 0 without animals. The AI leaves
## every herd two of them, so it goes on breeding (plans/10p stage 5).
static func unhunted_grown(herd: int) -> int:
	var m: Object = manager()
	return 0 if m == null else m.unhunted_grown(herd)


## Does killing `a` bring meat (AnimalManager.yields_meat)?
static func yields_meat(a: Animal) -> bool:
	var m: Object = manager()
	return m != null and m.yields_meat(a)


## The animal with this id (save games); null without animals.
static func by_id(id: int) -> Animal:
	var m: Object = manager()
	return null if m == null else m.by_id(id)


## Animals `tribe_id` sees in a drawn area (AnimalManager.in_area).
static func in_area(area: Rect2, poly: PackedVector2Array, tribe_id: int) -> Array[Animal]:
	var m: Object = manager()
	return ([] as Array[Animal]) if m == null else m.in_area(area, poly, tribe_id)


## Next quarry of an area hunt (AnimalManager.next_in_area); null without animals.
static func next_in_area(area: Rect2, poly: PackedVector2Array, ordered: PackedInt32Array,
		from: Vector3, tribe_id: int, skip: Dictionary) -> Animal:
	var m: Object = manager()
	return null if m == null else m.next_in_area(area, poly, ordered, from, tribe_id, skip)
