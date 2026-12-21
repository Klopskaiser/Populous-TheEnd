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
static func damage_in_radius(at: Vector3, radius: float, amount: int, attacker: Node = null) -> int:
	var m: Object = manager()
	return 0 if m == null else m.damage_in_radius(at, radius, amount, attacker)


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
