class_name Animal extends RefCounted

## One neutral animal of the world (user spec 2026-12-21): a hind, a stag or a monkey.
## Not a Unit and not in any tribe — combat scans, the AI, spells and the fog's sight only
## ever look at UnitManager.units, so no unit picks an animal as a target by itself and
## none of them sees. Damage only comes through AnimalManager.hurt (plans/10p); only plague
## animals (`plague`, spell Stampede, user spec 2026-12-22) fight back.
## AnimalManager moves and decides for them; AnimalRenderer draws them.

enum Kind { DEER, STAG, MONKEY }
## What the animal does. Thrown, tumbling and dead like the units (plans/10p stage 1b,
## user spec 2026-12-21): FLY, ROLL, DEAD with their own sheets (fly, roll, dead; eight
## views, drawn upright — the animals' cells are square). A further state needs its entry
## here, its animation in anim_name() and its handling in AnimalManager.
enum State {
	GRAZE,    ## eating on the spot (sheet "eat")
	WANDER,   ## walking a few metres on to the next spot (sheet "walk")
	FLEE,     ## running away from a unit, then calming down (sheet "walk", faster; after
	          ## Balance.ANIMAL_SPRINT_TIME of sprinting only at walking pace, see exhausted_left)
	FEED,     ## before a birth: walks to a tree next to its herd and eats one wood of it
	          ## (sheet "walk", then "eat"; AnimalManager.start_feeding, user spec 2026-12-21)
	FLY,      ## thrown (tornado, blast, kick): a ballistic arc over `lift`, then it lands,
	          ## takes its fall damage and tumbles on (sheet "fly"; AnimalManager.throw_animal)
	ROLL,     ## tumbling over the ground: momentum after a landing, a shove, downhill
	          ## (sheet "roll"; AnimalManager.start_roll)
	DEAD,     ## a corpse: lies Balance.CORPSE_DURATION, then sinks and leaves the world
	          ## (sheet "dead"; a drowned one sinks at once)
	FIGHT,    ## a plague animal goes for the unit that struck it and strikes (sheet "walk", in
	          ## reach "attack"; AnimalManager._tick_fight). Appended: stored numbers keep their meaning
}

## Animation names (sheet file names under assets/animals/<kind>/).
const ANIM_EAT: StringName = &"eat"
const ANIM_WALK: StringName = &"walk"
const ANIM_FLY: StringName = &"fly"
const ANIM_ROLL: StringName = &"roll"
const ANIM_DEAD: StringName = &"dead"
const ANIM_ATTACK: StringName = &"attack"   ## a plague animal's blow, one PLAGUE_FIGHT_COOLDOWN long

## Folder under assets/animals/ per kind (sheets from tools/einheiten/tiere.py).
const SPRITE_KINDS: Array[StringName] = [&"deer", &"stag", &"monkey"]
## German names (handbook, debug output).
const NAMES: Array[String] = ["Hirschkuh", "Hirsch", "Affe"]

var kind: Kind = Kind.DEER
## Index of its herd in AnimalManager.herds.
var herd: int = 0
## Running number (AnimalManager hands them out, never twice); seeds the animation phase.
var id: int = 0
## Seconds since birth (2026-12-21, reproduction). Animals of the world's first herds and
## immigrants come grown (Balance.ANIMAL_GROW_TIME); a young one grows from
## ANIMAL_YOUNG_SCALE to full size, cannot breed yet, and a young stag has no antlers.
var age: float = Balance.ANIMAL_GROW_TIME
var state: State = State.GRAZE
var position: Vector3 = Vector3.ZERO
## Flat walking direction (the renderer picks the view from it).
var facing: Vector3 = Vector3(0.0, 0.0, 1.0)
var target: Vector3 = Vector3.ZERO
## Where its herd settled (spawn spot, after a flight the spot it calmed down at):
## wandering stays within Balance.ANIMAL_ROAM_RADIUS of it.
var home: Vector3 = Vector3.ZERO
## GRAZE: seconds until it moves on. FLEE: seconds without a unit in its flight radius
## until it calms down. FEED (at the tree): seconds of eating left.
var timer: float = 0.0
## FEED: the tree it eats from (null otherwise).
var feed_tree: TreeResource = null
## FEED: the wood pile a plague animal eats from instead of a tree (user spec 2026-12-28;
## untyped: somebody else may use the pile up, then it is freed).
var feed_pile = null
## Current speed in m/s, 0 while standing.
var speed: float = 0.0
## Exhaustion (user spec 2026-12-21): seconds of sprinting left before it tires. Counts
## down only while it runs faster than its walking pace; full again once it calms down or
## its exhaustion ends.
var sprint_left: float = Balance.ANIMAL_SPRINT_TIME
## Seconds it is still exhausted (0 = fresh): it flees at walking pace only.
var exhausted_left: float = 0.0
## Drawn this far above (+) or below (-) the ground point: the height of a thrown animal
## (`position` stays on the ground under it, so its shadow stays there too), or the depth
## of a sinking corpse.
var lift: float = 0.0
## Burning (AnimalManager.ignite): seconds of fire left, the damage owed so far, where the
## fire came from (it runs away from there) and who lit it (the killer if it burns to
## death; not saved).
var burn_time: float = 0.0
var burn_frac: float = 0.0
var burn_from: Vector3 = Vector3.ZERO
var burn_source: Node = null
## FLY: world velocity (Y up), the fall damage it takes on landing, seconds in the air.
var velocity: Vector3 = Vector3.ZERO
## FLY: a tornado holds it on its wall and moves it (as Unit.throw_carrier; untyped: may be
## freed). null = it flies its own arc.
var carrier = null
var fall_damage: int = 0
var air_time: float = 0.0
## ROLL (as Unit.start_roll): direction, momentum speed that bleeds off (0 = a plain tumble),
## whether it is a momentum roll, time rolled, its least duration, roll damage owed, and
## the stall probe (a roll that makes no headway ends).
var roll_dir: Vector3 = Vector3.ZERO
var roll_speed: float = 0.0
var roll_momentum: bool = false
var roll_time: float = 0.0
var roll_min: float = 0.0
var roll_damage_frac: float = 0.0
var roll_probe_pos: Vector3 = Vector3.ZERO
var roll_probe_timer: float = 0.0
## DEAD: seconds as a corpse (it sinks after Balance.CORPSE_DURATION); a drowned one
## starts sinking at once.
var corpse_time: float = 0.0
var drowned: bool = false
## Hit points (user spec 2026-12-21), set from Balance.ANIMAL_HP_* at spawn. Damage comes
## through AnimalManager.hurt, which also knows who struck (animal_killed).
var max_health: int = 1
var health: int = 1
## The unit that struck it last (as Unit.last_attacker; untyped: may be freed): its kill, also
## when the animal dies later of the fire or the fall (Unit.on_animal_kill).
var last_attacker = null
## A plague animal (spell Stampede and all young with such a parent, user spec 2026-12-22):
## Balance.PLAGUE_*. Set it through AnimalManager.make_plague (hit points).
var plague: bool = false
## Leads the player through a mission (AnimalManager.make_guide): it fears nobody, nothing
## harms it, nobody hunts it, and it goes only where the mission sends it (guide_along).
var guide: bool = false
## FIGHT: the unit it goes for (untyped: units load this class, and it may be freed), where
## the fight began, seconds until the next bite and until the next path search.
var foe = null
## FIGHT: the vehicle that struck it, when the foe is one of its outside crew: the next member's
## turn once that one is gone (untyped as `foe`).
var foe_vehicle = null
var fight_from: Vector3 = Vector3.ZERO
var fight_cooldown: float = 0.0
var repath: float = 0.0
## Waypoints after `target` when the straight way is blocked (plague animals only).
var path: PackedVector3Array = PackedVector3Array()
## Click/ray body on AnimalManager.COLLISION_LAYER (meta "animal" = this animal).
var body: StaticBody3D = null
## Renderer bookkeeping: when the current animation started (ms) and the last written
## frame and position.
## Seconds until a trampling body may hurt it again (AnimalManager.trample, plans/10p stage 2).
var trample_left: float = 0.0
## Units hunting it right now (Unit.hunt_animal keeps the count): hunters spread over the
## animals, the AI leaves hunted ones alone.
var hunters: int = 0
var anim_start_ms: int = 0
var _render_slot: int = -1
## Sprite kind of the slot it holds (a young stag changes sheets once grown).
var _render_kind: StringName = &""
var _render_frame: int = -1
var _render_pos: Vector3 = Vector3.INF
var _render_hidden: bool = false
var _render_size: float = 1.0
var _render_tint: bool = false   ## drawn as plague
var _render_blob: float = -1.0   ## blob size drawn (0: a corpse has none)


## What it feeds on: its tree or its wood pile; null when it has none or that is gone.
func food() -> Node3D:
	if feed_tree != null and is_instance_valid(feed_tree):
		return feed_tree
	if feed_pile != null and is_instance_valid(feed_pile):
		return feed_pile
	return null


func set_food(source: Node3D) -> void:
	feed_tree = source as TreeResource
	feed_pile = source as WoodPile


func clear_food() -> void:
	feed_tree = null
	feed_pile = null


func is_monkey() -> bool:
	return kind == Kind.MONKEY


## Sheet set to draw: a young stag is drawn as a hind (no antlers yet).
func sprite_kind() -> StringName:
	if kind == Kind.STAG and not is_grown():
		return SPRITE_KINDS[Kind.DEER]
	return SPRITE_KINDS[kind]


func is_grown() -> bool:
	return age >= Balance.ANIMAL_GROW_TIME


## Drawn size relative to a grown animal: young ones grow linearly to 1.
func size_scale() -> float:
	if is_grown():
		return 1.0
	return lerpf(Balance.ANIMAL_YOUNG_SCALE, 1.0, clampf(age / Balance.ANIMAL_GROW_TIME, 0.0, 1.0))


func flee_radius() -> float:
	return Balance.ANIMAL_FLEE_RADIUS_MONKEY if is_monkey() else Balance.ANIMAL_FLEE_RADIUS_DEER


func walk_speed() -> float:
	return Balance.ANIMAL_WALK_SPEED_MONKEY if is_monkey() else Balance.ANIMAL_WALK_SPEED_DEER


func flee_speed() -> float:
	return Balance.ANIMAL_FLEE_SPEED_MONKEY if is_monkey() else Balance.ANIMAL_FLEE_SPEED_DEER


func is_exhausted() -> bool:
	return exhausted_left > 0.0


## The speed it flees at now: its sprint, or its walking pace while exhausted. A burning
## animal runs flat out, tired or not.
func flight_speed() -> float:
	if is_burning():
		return flee_speed()
	return walk_speed() if is_exhausted() else flee_speed()


func is_burning() -> bool:
	return burn_time > 0.0 and is_alive()


## Flying or tumbling: the manager moves it, it decides nothing.
func is_tumbling() -> bool:
	return state == State.FLY or state == State.ROLL


func is_corpse() -> bool:
	return state == State.DEAD


## A corpse that has lain and sunk: it leaves the world (AnimalManager).
func corpse_done() -> bool:
	return state == State.DEAD \
		and corpse_time >= Balance.CORPSE_DURATION + Balance.CORPSE_SINK_DURATION


func is_moving() -> bool:
	return speed > 0.0


static func max_health_of(p_kind: Kind, p_plague: bool = false) -> int:
	var hp: int = Balance.ANIMAL_HP_DEER
	match p_kind:
		Kind.STAG:
			hp = Balance.ANIMAL_HP_STAG
		Kind.MONKEY:
			hp = Balance.ANIMAL_HP_MONKEY
	return hp * Balance.PLAGUE_HEALTH_FACTOR if p_plague else hp


func is_alive() -> bool:
	return health > 0


## Takes `amount` hit points (never below 0) and returns true when that killed it. The
## game goes through AnimalManager.hurt (killer, flight); this is the bare bookkeeping.
## A dead animal becomes a corpse (State.DEAD) and leaves the world once it has sunk
## (AnimalManager.animal_removed).
func take_damage(amount: int) -> bool:
	if health <= 0 or amount <= 0:
		return false
	health = maxi(0, health - amount)
	return health == 0


## The animation the renderer plays now. A kind without that sheet falls back on "eat".
func anim_name() -> StringName:
	match state:
		State.DEAD:
			return ANIM_DEAD
		State.FLY:
			return ANIM_FLY
		State.ROLL:
			return ANIM_ROLL
		State.FIGHT:
			if not is_moving():
				return ANIM_ATTACK
	if guide:
		return ANIM_WALK   # standing: one frame of it, the head up (AnimalRenderer)
	if state == State.GRAZE or not is_moving():
		return ANIM_EAT
	return ANIM_WALK


## Playback speed of the animation: walking sheets are drawn for the walking pace, a
## fleeing animal runs them faster so the legs keep up with the ground.
func anim_rate() -> float:
	if is_tumbling() or is_corpse():
		return 1.0
	if is_moving() and walk_speed() > 0.0:
		return clampf(speed / walk_speed(), 1.0, 3.0)
	return 1.0
