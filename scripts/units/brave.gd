class_name Brave extends Unit

## Basic follower unit. On top of Unit it implements the worker behaviour:
##
## - Construction job (State.BUILD, `job` set): the brave picks its own
##   sub-task at the site — FLATTEN a foundation cell (hopping on the spot),
##   CHOP a nearby tree / PICKUP a distant wood pile and DELIVER the wood to
##   the entrance, or CONSTRUCT once the foundation is level. Wood is only
##   gathered when a construction site needs it.
## - Loose chopping (State.GATHER, right-click on a tree): fell the tree,
##   drop the wood as a pile on the spot, continue with nearby trees.
##
## All logic runs in tick(delta) and works without the scene tree. References
## to trees/piles are kept untyped because they may be freed by other workers.

## UPGRADE (10f) is appended on purpose — new entries go at the end so the
## existing ordinals stay stable.
enum Task {NONE, FLATTEN, CHOP, PICKUP, DELIVER, CONSTRUCT, REPAIR, PRODUCE,
	DEMOLISH, UPGRADE}
## Sub-phase of the forester job (State.FORESTER, phase 7d): walking in to be
## housed, walking out to a plant spot, kneeling to plant, walking back in.
enum ForesterPhase {JOIN, PLANT_GO, KNEEL, RETURN}

## How long the brave kneels to plant a sapling.
const PLANT_KNEEL_TIME: float = 0.8
const FORESTER_RANGE: float = 1.2
const PLANT_RANGE: float = 0.8

## Wood (later boards) one worker carries per trip: Balance.WORKER_CARRY_CAPACITY, 2 since
## 2026-12-20 (was 3). Every gathering path fills it as far as source and demand allow.
const CARRY_CAPACITY: int = Balance.WORKER_CARRY_CAPACITY
## When delivering loose wood, prefer merging onto an existing pile within this
## radius of the target building instead of starting a new one.
const DROP_CONSOLIDATE_RADIUS: float = 5.0
const CHOP_RANGE: float = 1.5
const WORK_RANGE: float = 1.7       # flatten-spot range
const DELIVER_RANGE: float = 2.0
const PICKUP_RANGE: float = 1.2
const TRAIN_SLOT_RANGE: float = 0.7   # how close to a queue slot counts as "in it"
## If the nav path ends short of the goal but within this distance, walk the
## last stretch in a straight line (footprint cells are nav-solid).
const DIRECT_WALK_RANGE: float = 4.5
const FLATTEN_RATE: float = 0.5     # metres of vertex adjustment per second
## Progress per second a worker tears down (x DEMOLISH_RATE_FACTOR). Building no longer uses it
## (since 2026-12-15 worker-seconds per wood, Building.add_build_work).
const BUILD_RATE: float = 0.2
const REPAIR_RATE: float = 10.0     # building HP repaired per second per worker
const JOB_TREE_RADIUS: float = 40.0 # tree search radius around the site
const CHOP_CHAIN_RADIUS: float = 8.0
const TASK_RETRY: float = 0.6
## How often a worker out fetching wood checks whether the job still needs it (s), and how
## far from the building a worker whose job ended still walks back to it (m) — user bug
## 2026-11-21: they stood idle in the woods once others had supplied the wood.
const FETCH_CHECK_INTERVAL: float = 0.5
const JOB_RETURN_MIN_DIST: float = 4.0
## Consecutive seek failures double the retry delay up to this cap (a worker
## whose goals stay unreachable must not burn a full-map failing A* at the
## base cadence forever)...
const TASK_RETRY_MAX: float = 4.8
## ...and after this many consecutive failures the worker QUITS the job
## (goes IDLE like a wood-stalled site's crew). The BuildingManager re-drafts
## idle braves periodically, so a transiently blocked site self-heals while a
## truly unreachable one stops eating pathfinding time.
const SEEK_FAIL_QUIT_STREAK: int = 6
## A wood pile is only preferred over chopping when it lies within this radius
## of the construction site (otherwise fetching it is not worth it) AND no enemy
## is within WOOD_ENEMY_RADIUS of it — a pile guarded by enemies is skipped in
## favour of a tree in a safer spot.
const PILE_PREFER_RADIUS: float = 24.0
const WOOD_ENEMY_RADIUS: float = 8.0

## Area orders (key B, phase 10e) fill the load before delivering — a grove 50 m
## away with one-piece trips would be unplayable. The single-tree order keeps its
## one-piece-per-trip behaviour.
const DEPOT_PREFER_RADIUS: float = Balance.HARVEST_DEPOT_PREFER_RADIUS
## A walking Genesis golem drags his pile along: the hauler re-plans its walk only
## when the pile moved this far from the planned goal (an A* per tick otherwise).
const GOLEM_REAIM: float = 2.0
## Nothing claimable in the area right now (crewmates hold every slot): the order
## is HELD for TASK_RETRY and retried this often before the brave gives up.
const AREA_RETRY_MAX: int = 5

## Injected by UnitManager.spawn_unit() (or directly by tests).
var tree_manager: TreeManager = null
var wood_pile_manager: WoodPileManager = null

var job: Building = null
var task: Task = Task.NONE
## Pieces in the load (wood OR boards, see carries_boards).
var carried_wood: int = 0
## Bretter (Paket 2, user spec 2026-12-20): the load is either wood or boards,
## never mixed. True while `carried_wood` counts boards. Only meaningful while
## carried_wood > 0; every pickup sets it (_begin_load).
var carries_boards: bool = false
var task_cell: Vector2i = Vector2i(-1, -1)
var task_tree: Object = null   # untyped: may be freed by another worker
## The tree of the last single-tree chop order (untyped: may be freed). With Shift
## orders waiting, the brave finishes THIS tree instead of chaining (_next_loose_tree).
var _order_tree: Object = null
var task_pile: Object = null   # untyped: may be freed
## Where the manual pickup order pointed (the clicked pile; INF without one). The
## heap around it is what the order means (2026-12-21): a brave that finds its pile
## emptied by the others, or still has room in its hands, takes the next pile of
## that heap (pickup_heap) instead of giving up or felling a tree.
var _pickup_spot: Vector3 = Vector3.INF
var target_building: Building = null   # forester / training site
## Training building this brave queues at (State.TRAIN). The building assigns a
## queue slot each tick; train_reached_slot flips true once the brave stands in
## it, and the building admits the front brave when its bay is free.
var train_target: TrainingBuilding = null
var train_slot_pos: Vector3 = Vector3.INF
var train_reached_slot: bool = false
var _reached_slot: Vector3 = Vector3.INF
var _reached_from: Vector3 = Vector3.INF

## Forester assignment (State.FORESTER, phase 7d). `forester_home` is the
## forester whose worker slot this brave holds; `forester_inside` is true while
## it is housed (removed from the world); otherwise it is walking in/out.
var forester_home: Forester = null
var forester_inside: bool = false
## Workshop slot (phase 7f, forester-style): true while housed inside the
## workshop (removed from the world; `job` holds the workshop itself).
var workshop_inside: bool = false
var _forester_phase: ForesterPhase = ForesterPhase.JOIN
var _plant_target: Vector3 = Vector3.INF
var _kneel_timer: float = 0.0

var _chop_timer: float = 0.0
var _retry_timer: float = 0.0
## Throttle for the job reachability re-check (phase 10d): terrain deformation
## can cut a worker off from its site mid-job.
var _job_reach_timer: float = 0.0
## Throttle for the "is my wood fetch still needed?" check (_job_needs_my_wood).
var _fetch_check_timer: float = 0.0
## Consecutive unreachable-goal failures (escalating backoff, see
## _on_seek_failed); reset by any successfully completed sub-task.
var _seek_fail_streak: int = 0
var _working: bool = false
## Whether the continuous wood-chop sound loop is currently running for us
## (paired with AudioManager.start_loop/stop_loop, see _update_chop_loop).
var _chop_loop_on: bool = false
var _seek_goal: Vector3 = Vector3.INF
## Where the loose-chopping brave was working, to return after a delivery.
var _loose_return_pos: Vector3 = Vector3.INF
## Cached loose-delivery drop target (re-picked on a slow cadence with
## hysteresis — per-tick re-picking made carrying braves spin in place).
var _loose_deliver_goal: Vector3 = Vector3.INF
var _loose_deliver_recheck: float = 0.0
## Building the cached drop target belongs to (wood is stored INTO a depot).
var _loose_deliver_building: Building = null
## Depot haul (right-click on a wood depot / pile relay): fixed target depot;
## `_haul_source` additionally set for the depot->depot pendulum loop.
var _haul_source: WoodDepot = null
var _haul_target: WoodDepot = null
## Board haul out of a Sägewerk store (user spec 2026-12-20 spät): as its worker when
## the store filled up (Sawmill.emptying), or on the player's right-click on a full
## Sägewerk. Untyped: the sawmill may be freed. _board_goal = drop point of the load
## in hand, _board_depot the wood depot there (or null: a ground pile).
var _board_mill = null
var _board_goal: Vector3 = Vector3.INF
var _board_depot = null
## Golem->depot haul (2026-12-06, order_golem_haul): the Genesis golem whose pile is
## carried into _haul_target. Untyped: the golem may be freed mid-walk.
var _golem_source = null
## Walk goal toward his (moving) pile, re-aimed only once it drifted GOLEM_REAIM away.
var _golem_goal: Vector3 = Vector3.INF
## Pinned SUPPLY target (10g Teil 4): a specific own building this brave carries
## wood to. Deliberately a SECOND field next to _haul_target instead of widening
## that one: _haul_target is not merely typed as a depot, its semantics ARE depot
## semantics (_haul_valid and the fixed-target branch both gate on
## storage_left() > 0). A site or workshop has no storage_left(); its "full"
## predicate is wants_more_wood() / wants_more_stock_wood(). Widening the type
## would spread the depot-haul invariants across type tests inside the hot
## delivery path — the same number of branches, but with a regression risk in a
## feature the tests already pin down.
var _supply_target: Building = null
# AI supply runs draw from a shared stock list. Manual orders retain their fallback to chopping.
var _supply_source: Callable
var _retire_after_delivery: bool = false
## Carry-and-hold (10h): set by order_pickup. The brave keeps the wood in its hands
## and waits for a DROP order instead of delivering on its own — the second
## right-click decides where it goes. The automatic delivery is still what the
## standing area order (key B) does; only the single-pile right-click changed.
var carry_hold: bool = false
## Seconds the brave has been holding wood with no drop order. At
## Balance.BRAVE_CARRY_HOLD_TIMEOUT it puts the wood down where it stands, so a
## forgotten carrier does not walk around with it forever (user decision).
var _carry_hold_timer: float = 0.0
## Drop destination of the current hold order; INF while none is set.
var _carry_drop_goal: Vector3 = Vector3.INF
## Optional building the load goes INTO: a WoodDepot stores it in its rack, any
## other own building absorbs the dropped pile as usual. This replaces the old
## pile relay (a pile at a friendly building was carried to the nearest rack) —
## that only ever triggered on the single right-click, which now HOLDS the wood,
## so it had no trigger left at all.
var _carry_drop_into: Building = null

## Wood felled per tribe id, for the match diagnosis only (tests/diag_ai_match.gd).
static var dbg_wood_chopped: Dictionary = {}

## Standing area-harvest order (phase 10e, key B and the AI wood crews): while
## set, the brave keeps claiming trees inside this world-XZ rectangle, fills
## CARRY_CAPACITY and delivers, until the area is worked out. Any other order
## clears it through _interrupt_tasks -> one order at a time, for free.
var chop_area: Rect2 = Rect2()
## Optional convex quad (world XZ) narrowing the rectangle — the four raycast
## drag corners under a rotated camera. Empty = plain rectangle.
var chop_area_poly: PackedVector2Array = PackedVector2Array()
## Hold timer / attempt counter while the area has no free claim slot.
var _area_retry: float = 0.0
var _defer_grove_paths: bool = false
var _area_retries: int = 0
## Set only inside _job_wants_more_from_me(): claimed_tree_yield() reports 0.
var _claim_excluded: bool = false


func _init() -> void:
	max_health = Balance.BRAVE_HP
	health = max_health
	speed = Balance.BRAVE_SPEED
	idle_aggro = IDLE_AGGRO_RADIUS   # small village-guard radius (phase 7b)
	died.connect(func(_unit: Unit) -> void: _interrupt_tasks())


func unit_kind() -> StringName:
	return &"brave"


## Idle crowd may sit in the kernel (Unit._enter_soa_idle_hold, perf 2026-12-07).
func _idle_hold_ok() -> bool:
	return true


## May this worker fell trees, pick wood up and haul it around? The technician
## says no: he builds and repairs, but wood is not his job (user spec
## 2026-09-09). Guards every wood order below plus the automatic sourcing in
## _try_fetch_wood / _choose_supply_task.
func can_gather_wood() -> bool:
	return true


## Before the brave starts fighting (retaliation or an explicit attack order),
## release its worker claims / drop carried wood so nothing is left stranded.
func _on_combat_interrupt() -> void:
	if state == State.GATHER or state == State.BUILD \
			or state == State.TRAIN or state == State.FORESTER:
		_interrupt_tasks()


## Harmless downhill stumble (phase 8.2): the carrier drops its wood on the
## spot but KEEPS its task — resuming the fetch, the normal task selection
## finds the dropped pile right at its feet and picks it back up.
func _on_stumble() -> void:
	if carried_wood > 0 and wood_pile_manager != null:
		wood_pile_manager.deposit(position, carried_wood, carries_boards)
		carried_wood = 0


## Load of the given material (wood: false, boards: true).
func carried_of(boards: bool) -> int:
	return carried_wood if carried_wood > 0 and carries_boards == boards else 0


## Before adding `boards` (or wood) to the load: a load of the other kind is put
## down on the spot first (the load is never mixed), then the material is set.
func _begin_load(boards: bool) -> void:
	if carried_wood > 0 and carries_boards != boards:
		if wood_pile_manager != null:
			wood_pile_manager.deposit(position, carried_wood, carries_boards)
		carried_wood = 0
	carries_boards = boards


## Which kind a pickup from `pile` takes: the kind already in hand; for a board
## job or board supply boards; for any other job or order wood; a manual pickup
## takes wood first and boards from a pile that holds only boards.
func _pile_material(pile: WoodPile) -> bool:
	if carried_wood > 0:
		return carries_boards
	if _job_uses_boards():
		return true
	if has_supply_job():
		return _supply_target.builds_with_boards()
	if job != null or has_chop_area():
		return false
	return pile != null and is_instance_valid(pile) and pile.amount <= 0 and pile.boards > 0


## True while the job is a board building (construction/repair pay in boards).
func _job_uses_boards() -> bool:
	return job != null and is_instance_valid(job) and job.builds_with_boards()


## Wood this worker expects to take from its claimed tree, counted by the
## site as incoming (capped by what the brave can still carry). 0 while
## _job_wants_more_from_me() asks the site (it must not count our own claim).
func claimed_tree_yield() -> int:
	if _claim_excluded:
		return 0
	if task == Task.CHOP and _tree_valid(task_tree):
		return mini(task_tree.wood_yield(), CARRY_CAPACITY - carried_wood)
	return 0


# --- Orders --------------------------------------------------------------------

## Move orders interrupt any running task (claims are released, carried wood
## is dropped as a pile).
func order_move(target: Vector3, queue_up: bool = false, aggressive: bool = false) -> void:
	# FORESTER and TRAIN too (2026-11-23): a forester worker sitting INSIDE took the
	# move without leaving the building — state MOVE, still out of the world: the
	# invisible brave. _interrupt_tasks steps him out and frees his slot.
	# A Shift-move that waits behind the wood work (Unit._defers_queued_move) must
	# not break that work off — it only joins the queue.
	if (state == State.GATHER or state == State.BUILD or state == State.FORESTER \
			or state == State.TRAIN) and not (queue_up and _defers_queued_move()):
		_interrupt_tasks()
	super.order_move(target, queue_up, aggressive)


# --- Hunting (plans/10p stage 3) -------------------------------------------------------

## The brave whose blow killed the animal carries it to its own reincarnation site (no
## site: the nearest own hut). The prey is never put down: a new order, death, panic, a
## throw or a conversion loses it (meat never lies around). Shown with the meat-carry sheet.
var hunt_prey: bool = false
var hunt_prey_kind: int = -1
var _prey_goal: Building = null
## Takes the next animal of the herd when someone else killed its quarry (set by
## TribeCommands.order_attack_animal; the AI turns it off).
var hunt_follow_herd: bool = true


## A hunt order drops every task and any wood in hand first: a hunter carries no wood.
func order_attack_animal(a: Animal) -> bool:
	if a == null or not a.is_alive() or a.is_corpse() or a.guide or not can_take_orders():
		return false
	_interrupt_tasks()
	return super.order_attack_animal(a)


func _hunt_goes_on() -> bool:
	return hunt_prey or has_hunt_area()


func _on_hunt_cleared() -> void:
	hunt_prey = false
	hunt_prey_kind = -1
	_prey_goal = null
	hunt_area = Rect2()
	hunt_area_poly = PackedVector2Array()
	hunt_area_herds = PackedInt32Array()
	_hunt_area_skip.clear()


# --- Area hunt (key L "Tiere jagen", user request 2026-12-21) ----------------------------

## Standing hunt order over a drawn area (world XZ, optional quad — like chop_area): hunt an
## animal, carry it home, come back for the next, until none is left. The herds that stood in
## the area when the order was given stay its target although they flee out of it
## (Balance.HUNT_AREA_STRAY). Any other order ends it (Unit._set_state).
var hunt_area: Rect2 = Rect2()
var hunt_area_poly: PackedVector2Array = PackedVector2Array()
var hunt_area_herds: PackedInt32Array = PackedInt32Array()
## Animals this brave could not get at (lost, no way there): not tried again.
var _hunt_area_skip: Dictionary = {}
var _hunt_area_timer: float = 0.0


func has_hunt_area() -> bool:
	return hunt_area.size.x > 0.0 and hunt_area.size.y > 0.0


## Takes the area hunt. Accepted without an animal in sight as well: the brave walks into the
## area and looks around there. Technicians do not gather (like the fell rectangle).
func order_hunt_area(area: Rect2, poly: PackedVector2Array, herds: PackedInt32Array) -> bool:
	if not can_take_orders() or not can_gather_wood() \
			or area.size.x <= 0.0 or area.size.y <= 0.0:
		return false
	_interrupt_tasks()
	if not _clear_orders_for_hunt():
		return false
	set_hunt_area(area, poly, herds)
	_set_state(State.HUNT)
	_seek_area_quarry()   # at once, so a group spreads over the animals
	return true


func set_hunt_area(area: Rect2, poly: PackedVector2Array, herds: PackedInt32Array) -> void:
	hunt_area = area
	hunt_area_poly = poly
	hunt_area_herds = herds
	_hunt_area_skip.clear()
	_hunt_area_timer = 0.0


## Picks the next animal of the area; false when there is none.
func _seek_area_quarry() -> bool:
	_hunt_area_timer = Balance.HUNT_AREA_SEARCH
	var a: Animal = AnimalHarm.next_in_area(hunt_area, hunt_area_poly, hunt_area_herds,
		position, tribe_id, _hunt_area_skip)
	if a == null:
		return false
	_clear_path()
	_begin_hunt(a)
	return true


## Save game (GameSnapshot.restore_hunts): the quarry, the prey in hand and the area again.
func resume_hunt(a: Animal, prey_kind: int, area: Array, follow_herd: bool) -> void:
	if not can_take_orders():
		return
	hunt_follow_herd = follow_herd
	if area.size() == 3:
		set_hunt_area(area[0], area[1], area[2])
	if prey_kind >= 0:
		_prey_goal = _prey_drop_building()
		hunt_prey = _prey_goal != null
		hunt_prey_kind = prey_kind if hunt_prey else -1
	if a != null and a.is_alive() and not hunt_prey:
		_begin_hunt(a)
	elif _hunt_goes_on():
		_set_state(State.HUNT)


## Between two animals: look for the next while walking to the middle of the area; nothing
## there either: the area is hunted out. It never waits, whatever meat the tribe has (user spec
## 2026-12-22): more meat renews the hunt buffs (Tribe.deliver_hunt_meat).
func _tick_hunt_area(delta: float) -> void:
	_hunt_striking = false
	_hunt_area_timer -= delta
	if _hunt_area_timer <= 0.0 and _seek_area_quarry():
		return
	var c: Vector2 = hunt_area.get_center()
	var goal: Vector3 = Vector3(c.x, 0.0, c.y)
	if _flat_dist(position, goal) <= Balance.HUNT_DELIVER_RADIUS or not _hunt_walk(goal, delta) \
			or not _hunt_moves(delta):
		if not _seek_area_quarry():
			_end_hunt()


## False once the walk to the middle has stopped getting nearer (the middle lies in water or
## on a cliff: a partial path ends short of it).
func _hunt_moves(delta: float) -> bool:
	if _has_path() or _flat_dist(position, _hunt_stand_pos) > 0.01:
		_hunt_stand_pos = position
		_hunt_stand_time = 0.0
		return true
	_hunt_stand_time += delta
	return _hunt_stand_time < 1.0


var _hunt_stand_pos: Vector3 = Vector3.INF
var _hunt_stand_time: float = 0.0


func _on_hunt_lost() -> void:
	if not has_hunt_area():
		_end_hunt()
		return
	_hunt_area_skip[hunt_animal] = true
	hunt_animal = null
	_hunt_area_timer = 0.0
	_clear_path()


func _on_hunt_kill(a: Animal) -> void:
	if _hunt_defends or is_crew_seated():
		_end_hunt()   # it only defended itself: back to the march or the vehicle, no meat
		return
	if not AnimalHarm.yields_meat(a):
		_on_hunt_quarry_gone()   # a plague animal without meat: on to the next
		return
	_prey_goal = _prey_drop_building()
	if _prey_goal == null:
		_end_hunt()   # nowhere to bring it: lost
		return
	hunt_prey = true
	hunt_prey_kind = a.kind
	hunt_animal = null
	_hunt_striking = false
	_clear_path()


## Someone else (or fire, a fall) killed the quarry: take the next one of the same herd
## in sight; with none left, stand idle (like an area harvest that runs out). In an area
## hunt the next one of the area.
func _on_hunt_quarry_gone() -> void:
	if _hunt_defends or is_crew_seated():
		_end_hunt()
		return
	if has_hunt_area():
		hunt_animal = null
		_hunt_area_timer = 0.0
		_clear_path()
		return
	var next: Animal = AnimalHarm.next_in_herd(_hunt_herd, position, Balance.HUNT_NEXT_RADIUS) \
		if hunt_follow_herd else null
	if next != null and AnimalHarm.visible_to(tribe_id, next.position):
		hunt_animal = next
		_hunt_last_seen = next.position
		_hunt_repath = 0.0
		_clear_path()
		return
	_end_hunt()


func _tick_hunt(delta: float) -> void:
	if not hunt_prey:
		if hunt_animal == null and has_hunt_area():
			_tick_hunt_area(delta)
		else:
			super._tick_hunt(delta)
		return
	_hunt_striking = false
	if _prey_goal == null or not is_instance_valid(_prey_goal) or _prey_goal.health <= 0 \
			or _prey_goal.tribe_id != tribe_id:
		_prey_goal = _prey_drop_building()
		if _prey_goal == null:
			_end_hunt()   # the site and every hut are gone: the prey is lost
			return
		_clear_path()
	var dest: Vector3 = _prey_goal.delivery_point()
	if _flat_dist(position, dest) <= Balance.HUNT_DELIVER_RADIUS:
		_deliver_prey()
		return
	if not _hunt_walk(dest, delta):
		_end_hunt()


func _deliver_prey() -> void:
	if tribe != null:
		tribe.deliver_hunt_meat()
	if not has_hunt_area():
		_end_hunt()
		return
	hunt_prey = false   # on to the next animal of the area
	hunt_prey_kind = -1
	_prey_goal = null
	_hunt_area_timer = 0.0
	_clear_path()


## Where the prey goes: the own reincarnation site, else the nearest own hut.
func _prey_drop_building() -> Building:
	if building_manager == null:
		return null
	var best: Building = null
	var best_d: float = INF
	for b in building_manager.get_buildings_of_tribe(tribe_id):
		if not is_instance_valid(b) or b.health <= 0 or b.under_construction:
			continue
		if b is ReincarnationSite:
			return b
		if b is Hut:
			var d: float = _flat_dist(position, b.center_world())
			if d < best_d:
				best_d = d
				best = b
	return best


## Wood work a Shift order waits for (2026-11-26): every GATHER task — chopping,
## an area order, a pickup with its delivery — except the HELD load waiting for its
## drop order (the next click is that drop order, not a queued follow-up).
func _busy_with_task() -> bool:
	return (state == State.GATHER and not holds_wood_for_drop()) or super()


## Braves keep a small guard radius even while idling (phase 7b): enemies
## walking right into the village get attacked; farther ones are ignored.
## Applied to Unit.idle_aggro in _init (a field, not a virtual — hot path).
const IDLE_AGGRO_RADIUS: float = Balance.BRAVE_IDLE_AGGRO_RADIUS


## Manual pickup order (right-click on a wood pile, 10h): fetch the pile and HOLD
## it. The brave no longer delivers on its own — the next right-click says where the
## wood goes (order_drop_wood). Holding it without an order for
## BRAVE_CARRY_HOLD_TIMEOUT puts it down on the spot.
##
## The automatic "carry it to the nearest wood spot" behaviour is deliberately kept
## for the standing AREA order (key B): there the player asked for a whole patch to
## be cleared, not for a hand-placed load.
func order_pickup(pile: WoodPile) -> void:
	if not can_take_orders() or not can_gather_wood():
		return
	if pile == null or not is_instance_valid(pile) or pile.is_empty():
		return
	_interrupt_tasks()
	task_pile = pile
	_pickup_spot = pile.position
	task = Task.PICKUP
	# Held for a drop order — unless further Shift orders wait: then the load goes to
	# the nearest drop-off on its own (like the area order) and the queue moves on.
	carry_hold = order_queue.is_empty()
	_carry_hold_timer = 0.0
	_carry_drop_goal = Vector3.INF
	_loose_return_pos = Vector3.INF
	_set_state(State.GATHER)


## Drop order (second right-click while holding wood, 10h): walk to `point` and put
## the load down there. A point ON an own building uses its delivery_point, so the
## building absorbs the wood exactly as a worker delivery would.
func order_drop_wood(point: Vector3, into: Building = null) -> bool:
	if not can_take_orders() or not carry_hold or carried_wood <= 0:
		return false
	task_pile = null
	task_tree = null
	_carry_drop_into = into
	_carry_drop_goal = point
	_carry_hold_timer = 0.0
	task = Task.NONE
	_reset_seek()
	_set_state(State.GATHER)
	return true


## True while this brave holds wood and waits for a drop order — the predicate the
## UI needs to turn the next right-click into order_drop_wood.
func holds_wood_for_drop() -> bool:
	return carry_hold and carried_wood > 0


## Haul order (right-click on a wood depot): carry its stock to the nearest
## OTHER depot in a pendulum loop. Without a second depot (or with an empty
## source) the brave just walks there — a plain move (user decision).
func order_depot_haul(depot: WoodDepot) -> void:
	if not can_take_orders() or not can_gather_wood():
		return
	if depot == null or not is_instance_valid(depot) or not depot.is_usable():
		return
	var target: WoodDepot = _nearest_depot(depot.position, depot)
	if target == null or depot.stored_wood() <= 0:
		order_move(depot.center_world())
		return
	_interrupt_tasks()
	_haul_source = depot
	_haul_target = target
	task = Task.PICKUP
	_loose_return_pos = Vector3.INF
	_set_state(State.GATHER)


## Golem->depot haul (user spec 2026-12-06): an idle brave carries the wood of a
## Genesis golem standing within reach of a wood depot into that depot, trip after
## trip, until he runs dry, the depot is full, he walks out of reach or a real wood
## demand near him comes first (GenesisGolem.can_haul_to). Given only by
## BuildingManager._recruit_golem_haulers; the lowest-ranked work a brave has, so
## everything that recruits idle braves may take him (is_free_worker).
func order_golem_haul(golem: GenesisGolem, depot: WoodDepot) -> bool:
	if not can_take_orders() or not can_gather_wood():
		return false
	if golem == null or not is_instance_valid(golem) or not golem.can_haul_to(depot):
		return false
	if nav_grid != null and (not nav_grid.same_island(position, golem.wood_pile().position)
			or not nav_grid.same_island(position, depot.delivery_point())):
		return false
	_interrupt_tasks()
	_golem_source = golem
	_haul_target = depot
	task = Task.PICKUP
	_set_state(State.GATHER)
	return true


## True while this brave carries a Genesis golem's wood into a depot.
func has_golem_haul() -> bool:
	return _golem_source != null and is_instance_valid(_golem_source)


## The depot this brave hauls golem wood into (null without a golem haul).
func golem_haul_depot() -> WoodDepot:
	return _haul_target if has_golem_haul() else null


## Idle — or only hauling golem wood, which every real job outranks (2026-12-06).
## THE predicate for "may be recruited": BuildingManager and the AI's idle pool.
## A hauler with a load finishes that trip first (a recruit would drop it in the field).
static func is_free_worker(unit: Unit) -> bool:
	if unit == null or not is_instance_valid(unit):
		return false
	if unit.state == Unit.State.IDLE:
		return true
	return unit is Brave and (unit as Brave).has_golem_haul() \
		and (unit as Brave).carried_wood <= 0


func _golem_haul_valid() -> bool:
	return has_golem_haul() and _haul_target != null and is_instance_valid(_haul_target) \
		and (_golem_source as GenesisGolem).can_haul_to(_haul_target)


## Manual chop order (right-click on a tree): harvest it unit by unit, drop
## the wood on the spot, then continue with nearby trees. Player orders always
## count, even when the tree's harvest slots are full. Returns whether the order
## was taken — the UI only blinks its confirmation ring for an accepted one.
func order_chop(tree: TreeResource) -> bool:
	if not can_take_orders() or not can_gather_wood():
		return false
	if tree == null or not is_instance_valid(tree) or not tree.is_fellable():
		return false
	_interrupt_tasks()
	if tree_manager != null:
		tree = tree_manager.first_bush(tree, position)
	task_tree = tree
	_order_tree = tree
	tree.add_claimer(self)
	_chop_timer = tree.chop_time()
	task = Task.CHOP
	_loose_return_pos = Vector3.INF
	_set_state(State.GATHER)
	return true


## True while a standing area-harvest order is set.
func has_chop_area() -> bool:
	return chop_area.size.x > 0.0 and chop_area.size.y > 0.0


## True while this brave runs a depot->depot haul loop. The AI's crew
## bookkeeping needs an exact predicate here — State.IDLE would misfire on the
## tick the order was given (the brave has not ticked yet).
##
## The _supply_target clause keeps the two predicates DISJOINT: a supply job may
## source its wood from a rack and therefore also sets _haul_source, and
## AIController._tick_forward_haul prunes its crew with this predicate.
func has_depot_haul() -> bool:
	return _supply_target == null and _haul_source != null 		and is_instance_valid(_haul_source)


## True while a standing supply job is set (10g Teil 4). Exact predicate for the
## AI bookkeeping, NEVER State.IDLE — same trap as has_chop_area().
func has_supply_job() -> bool:
	return _supply_target != null and is_instance_valid(_supply_target)


## Standing supply order (AI wood logistics): carry wood to ONE specific own
## building until it no longer wants any. Source is picked per trip: the nearest
## rack, else a ground pile, else a tree.
func order_supply_wood(target: Building, source: Callable = Callable()) -> bool:
	if not can_take_orders() or not can_gather_wood():
		return false
	if target == null or not is_instance_valid(target) or target.health <= 0:
		return false
	if not _target_wants_wood(target):
		return false
	# Order matters: _interrupt_tasks CLEARS _supply_target.
	_interrupt_tasks()
	_supply_target = target
	_supply_source = source
	_loose_return_pos = Vector3.INF
	_set_state(State.GATHER)
	if not _choose_supply_task():
		_stop_all()
		return false
	return true


## Whether a pinned delivery target can still take wood. THE one place that knows
## the per-kind predicate.
func _target_wants_wood(target: Building) -> bool:
	if target == null or not is_instance_valid(target) or target.health <= 0:
		return false
	if target is WoodDepot and target.is_usable():
		return (target as WoodDepot).storage_left() > 0
	# Construction, upgrade and repair BEFORE the workshop stock (2026-12-21): a
	# workshop site is not usable yet, so the stock test alone refused every supply
	# carrier for it — the same order _choose_job_task uses.
	if target.under_construction:
		return target.wants_more_wood()
	if target.upgrading:
		return target.wants_upgrade_wood()
	if target is Workshop and target.health >= target.max_health:
		return target.is_usable() and (target as Workshop).wants_more_stock_wood()
	return target.wants_more_repair_wood()


## Wood `target` still needs beyond what its own workers bring (2026-12-21) — the
## share the supply carriers split among themselves. <= 0 = funded.
func _supply_open_demand(target: Building) -> int:
	if target is WoodDepot and target.is_usable():
		if _supply_source.is_valid():
			return mini(target.storage_left(), Balance.AI_HUT_RACK_STOCK - target.stored_wood())
		return target.storage_left()
	if target.under_construction:
		return target.wood_needed_total() - target.wood_incoming()
	if target.upgrading:
		return target.upgrade_wood_missing() - target.wood_incoming()
	if target is Workshop and target.health >= target.max_health:
		return (target as Workshop).stock_wood_missing()
	return target.repair_wood_missing() - target.wood_incoming()


## Picks the wood source for the current supply trip. Mirrors _try_fetch_wood, but
## measured around the TARGET instead of a job.
##
## Explicitly does NOT call target.mark_wood_stalled() on failure: that would make
## BuildingManager._recruit_workers skip a construction target for 30 s and
## suppress a workshop's own fetch cycle — punishing the TARGET for the SUPPLIER's
## failure. The AI notices via has_supply_job() == false instead.
func _choose_supply_task() -> bool:
	if not _target_wants_wood(_supply_target):
		return false
	# Crewmates' loads count too (2026-11-23): supply carriers are not in the
	# site's workers, so wood_incoming() cannot see them — without this each one
	# went for another load after the site was already paid for. Since 2026-12-21
	# for every target kind (upgrade, repair, workshop stock, rack): a right-click
	# with many braves turns the surplus over the worker slots into carriers, and
	# without this all of them hauled a load the target no longer wanted.
	if _supply_open_demand(_supply_target) <= _supply_peers_load(_supply_target):
		return false
	if _supply_source.is_valid():
		task_pile = _supply_source.call(self, _supply_target)
		if task_pile == null:
			return false
		task = Task.PICKUP
		_reset_seek()
		return true
	var drop: Vector3 = _supply_target.delivery_point()
	if _supply_target.builds_with_boards():
		# Board target (Paket 2): only a pile with boards will do — racks and the
		# sawmill keep theirs as real piles, so this finds them too.
		if wood_pile_manager == null:
			return false
		var bp: WoodPile = _board_pile_near(_supply_target.center_world(), drop)
		if bp == null:
			return false
		task_pile = bp
		task = Task.PICKUP
		_reset_seek()
		return true
	# 1) A rack with stock that does not already feed the target itself.
	var depot: WoodDepot = _nearest_depot_with_stock(drop)
	if depot != null:
		_haul_source = depot
		task = Task.PICKUP
		_reset_seek()
		return true
	# 2) A ground pile, outside the target's own absorb radius (that wood counts as
	#    delivered already).
	if wood_pile_manager != null:
		var pile: WoodPile = wood_pile_manager.nearest_pile(position, drop,
			Building.ABSORB_RADIUS)
		if pile != null and (nav_grid == null
				or nav_grid.same_island(position, pile.position)):
			task_pile = pile
			task = Task.PICKUP
			_reset_seek()
			return true
	# 3) Chop. 10e lesson A1: best_tree's `radius` steers the candidate filter AND
	#    the walk budget, so a tight radius kills every distant job.
	if tree_manager != null:
		var tree: TreeResource = tree_manager.best_tree(drop, position,
			JOB_TREE_RADIUS, true)
		if tree != null:
			tree.add_claimer(self)
			task_tree = tree
			_chop_timer = tree.chop_time()
			task = Task.CHOP
			_reset_seek()
			return true
	return false


## Wood the OTHER braves supplying `target` carry or have claimed on a tree.
func _supply_peers_load(target: Building) -> int:
	if tribe == null:
		return 0
	var total: int = 0
	for u in tribe.units:
		if u == self or not is_instance_valid(u) or not (u is Brave):
			continue
		var b: Brave = u as Brave
		if b._supply_target == target:
			if b._supply_source.is_valid() and is_instance_valid(b.task_pile):
				total += mini(CARRY_CAPACITY, b.task_pile.count_of(target.builds_with_boards()))
			total += b.carried_of(true) if target.builds_with_boards() \
				else b.carried_of(false) + b.claimed_tree_yield()
	return total


## Nearest own usable rack with stock, same island, that is not the target and does
## not already sit inside the target's absorb radius (relaying a rack onto itself
## would be a pointless walk).
func _nearest_depot_with_stock(drop: Vector3) -> WoodDepot:
	if tribe == null:
		return null
	var best: WoodDepot = null
	var best_d: float = INF
	for building in tribe.buildings:
		if building == _supply_target or not is_instance_valid(building):
			continue
		if not (building is WoodDepot) or not building.is_usable():
			continue
		var depot: WoodDepot = building as WoodDepot
		if depot.stored_wood() <= 0:
			continue
		if depot.footprint_distance_to(Vector2(drop.x, drop.z)) <= Building.ABSORB_RADIUS:
			continue
		var d: float = _flat_dist(position, depot.delivery_point())
		if d >= best_d:
			continue
		if nav_grid != null and not nav_grid.same_island(position, depot.delivery_point()):
			continue
		best_d = d
		best = depot
	return best


## Standing area order (key B / AI wood crew): keep felling trees inside `area`
## and deliver full loads until it is worked out. Accepted even when nothing is
## claimable right now — the area is a JOB, not a single target, and crewmates
## free claim slots as they deliver (see _area_retry_hold). Returns whether the
## order was taken. Only an AI crew supplies a non-negative delay, including
## zero for its first member. Manual orders select their first tree immediately.
func order_chop_area(area: Rect2,
		poly: PackedVector2Array = PackedVector2Array(), start_delay: float = -1.0) -> bool:
	if not can_take_orders() or not can_gather_wood():
		return false
	if area.size.x <= 0.0 or area.size.y <= 0.0:
		return false
	# Order matters: _interrupt_tasks CLEARS chop_area, so it has to run first.
	_interrupt_tasks()
	chop_area = area
	chop_area_poly = poly
	task = Task.CHOP
	_loose_return_pos = Vector3.INF
	_set_state(State.GATHER)
	_defer_grove_paths = start_delay >= 0.0
	if start_delay > 0.0:
		_area_retry = start_delay
		return true
	if not _next_area_source() and not _area_retry_hold():
		_stop_all()
		return false
	return true


## Next claimable tree inside the standing area (path-verified, island-checked —
## see TreeManager.claim_area_tree).
func _next_area_tree() -> bool:
	if tree_manager == null or not has_chop_area():
		return false
	var tree: TreeResource = tree_manager.claim_area_tree(
		chop_area, chop_area_poly, self, position, _defer_grove_paths)
	if tree == null:
		return false
	task_tree = tree
	task = Task.CHOP
	_chop_timer = tree.chop_time()
	_area_retry = 0.0
	_area_retries = 0
	_reset_seek()
	return true


## Next collectable wood pile inside the standing area (10g): lying wood counts
## as a wood source, gets picked up and goes to the drop-off like felled wood.
##
## Two guards keep this from becoming a loop, because the area order's own
## drop-off can lie inside the area:
##   * piles at a friendly building are DELIVERED wood, not loose wood (the same
##     test the manual pile relay uses) — that is exactly where this order drops
##     its own load;
##   * without any own building there is no drop-off at all, so nothing is
##     collected (the fallback would drop the load on the spot and re-collect it).
func _next_area_pile() -> bool:
	if wood_pile_manager == null or not has_chop_area():
		return false
	if carried_wood >= CARRY_CAPACITY:
		return false
	if _nearest_own_building() == null:
		return false
	var best: WoodPile = null
	var best_dist: float = INF
	for pile: WoodPile in wood_pile_manager.area_piles(chop_area, chop_area_poly, true):
		# A depot's own stock lies INSIDE its footprint and is not a collection
		# target (`clickable` is the same flag that keeps the depot's click body in
		# front of it). Without this filter two depots would relay their stock to
		# each other for ever, because each one's stock counts as "at a friendly
		# building" for the other.
		if not pile.clickable:
			continue
		if _pile_near_friendly_building(pile.position):
			# At a friendly building the wood already counts as delivered, so the
			# only useful move is a relay into a wood depot — the very behaviour the
			# single right-click had before 10h. `_tick_pickup` performs it; here we
			# only take the pile when such a depot actually exists (excluding one
			# that already "owns" this spot). WITHOUT a depot the pile is left
			# alone: hauling it to the building it already lies at would be a walk
			# in a circle. Re-checked at pickup time, so a depot that fills up in
			# between falls back to the normal delivery.
			if _nearest_depot(pile.position, null, pile.position) == null:
				continue
		if nav_grid != null and not nav_grid.same_island(position, pile.position):
			continue
		var d: float = _flat_dist(position, pile.position)
		if d < best_dist:
			best_dist = d
			best = pile
	if best == null:
		return false
	task_pile = best
	task = Task.PICKUP
	_area_retry = 0.0
	_area_retries = 0
	_reset_seek()
	return true


## Next source inside the area, trees first (they are the primary job and their
## claim slots keep a crew spread out), lying wood second.
func _next_area_source() -> bool:
	return _next_area_tree() or _next_area_pile()


## Area order with nothing claimable at this moment: hold the order and retry
## after TASK_RETRY instead of running the (pooled, but not free) search every
## sim tick. False once the area counts as worked out — the caller stops then.
## Without this hold a whole crew goes idle at the tail of a grove, while its
## members still hold the last claim slots.
func _area_retry_hold() -> bool:
	if not has_chop_area():
		return false
	# A hedge is worked from its edge: while the others cut there, the next row is to come.
	if tree_manager != null and tree_manager.is_hedge_worked(chop_area, chop_area_poly):
		_area_retries = 0
	_area_retries += 1
	if _area_retries > AREA_RETRY_MAX:
		return false
	_area_retry = TASK_RETRY
	return true


## True while this brave can still take a worker slot at `building`. Checked
## BEFORE _interrupt_tasks (10d): a brave refused by a full site used to have
## dropped its wood and left its old job already, and then sat in State.BUILD
## with job == null until the next tick healed it. Own slot counts as room —
## _interrupt_tasks only frees it afterwards.
func _can_take_worker_slot(building: Building) -> bool:
	return self in building.workers or building.has_worker_room()


## Join a construction site as a worker (fails silently when the site already
## has MAX_WORKERS helpers).
func order_build(building: Building) -> void:
	if not can_take_orders():
		return
	if building == null or not is_instance_valid(building) or not building.under_construction:
		return
	if not _can_take_worker_slot(building):
		return
	_interrupt_tasks()
	if not building.join(self):
		return
	job = building
	_retry_timer = 0.0
	_set_state(State.BUILD)


## Repair a damaged building: join it as a worker. Wood for the repair
## (floor(damage * wood_cost), see Building.repair) is fetched with the same
## CHOP/PICKUP/DELIVER pipeline as construction (State.BUILD job system).
func order_repair(building: Building) -> void:
	if not can_take_orders():
		return
	if building == null or not is_instance_valid(building) or building.under_construction:
		return
	if building.health <= 0 or building.health >= building.max_health:
		return
	if not _can_take_worker_slot(building):
		return
	_interrupt_tasks()
	if not building.join(self):
		return
	job = building
	_retry_timer = 0.0
	_set_state(State.BUILD)


## Tear a building down (phase 10d): join it as a worker. The demolition itself
## is started by TribeCommands.demolish_building — this only puts hands on it.
func order_demolish(building: Building) -> void:
	if not can_take_orders():
		return
	if building == null or not is_instance_valid(building) or not building.demolishing:
		return
	if not _can_take_worker_slot(building):
		return
	_interrupt_tasks()
	if not building.join(self):
		return
	job = building
	_retry_timer = 0.0
	_set_state(State.BUILD)


## Upgrade a finished building (phase 10f, hut stages): join it as a worker. The
## upgrade is started by the building itself (Hut.begin_upgrade), which puts its
## own ejected crew on the job; the player can send more braves via right-click.
## Wood is fetched with the same CHOP/PICKUP/DELIVER pipeline as a repair.
func order_upgrade(building: Building) -> void:
	if not can_take_orders():
		return
	if building == null or not is_instance_valid(building) or not building.upgrading:
		return
	if not _can_take_worker_slot(building):
		return
	_interrupt_tasks()
	if not building.join(self):
		return
	job = building
	_retry_timer = 0.0
	_set_state(State.BUILD)


## Take a worker slot in a finished workshop (forester pattern, max
## Workshop.WORKER_SLOTS — ignored when no slot is free, no queue). The brave
## walks in and is housed inside; it only steps out to fetch stock wood
## (dispatched by the workshop) and to deliver it at the entrance.
func order_workshop(workshop: Workshop) -> void:
	if not can_take_orders():
		return
	if workshop == null or not is_instance_valid(workshop) or not workshop.is_usable():
		return
	if not workshop.has_free_slot_for(self):
		return   # full, or not for us (the wharf takes technicians only)
	_interrupt_tasks()
	if not workshop.reserve_slot(self):
		return
	job = workshop
	workshop_inside = false
	task = Task.PRODUCE   # PRODUCE = walk to the entrance and be housed
	_retry_timer = 0.0
	_reset_seek()
	_set_state(State.BUILD)


## Housed inside the workshop: already removed from the world, just settle
## (it stops ticking; the WORKSHOP contributes its worker-seconds).
func enter_workshop() -> void:
	_clear_path()
	task = Task.PRODUCE
	_set_working(false)
	set_selected(false)


## Dispatched by the workshop to fetch stock wood: back in the world (the
## workshop re-registered it), re-choose a task (the fetch pipeline).
func begin_workshop_fetch() -> void:
	task = Task.NONE
	_retry_timer = 0.0
	_reset_seek()


## Released from the workshop (ejected, building lost, or a new order).
## _interrupt_tasks releases the slot (release_worker is idempotent).
func leave_workshop() -> void:
	workshop_inside = false
	_stop_all()


## Queue up at a training building to be trained into a combat unit. The building
## assigns a slot each tick and admits the front brave when its bay is free.
func order_train(building: TrainingBuilding) -> void:
	if not can_take_orders():
		return
	if building == null or not is_instance_valid(building) or not building.is_usable():
		return
	# A full line takes nobody else (user spec 2026-11-23): the brave keeps what
	# it was doing. Callers check train_target to see whether it was accepted.
	if not (self in building.incoming) and not building.has_queue_room():
		return
	_interrupt_tasks()
	building.add_trainee(self)
	train_target = building
	train_slot_pos = Vector3.INF
	train_reached_slot = false
	_set_state(State.TRAIN)


## Called by the building when the brave is admitted: it is already removed from
## the world, so just settle the state (it stops ticking after this).
func enter_training() -> void:
	_clear_path()
	train_reached_slot = true
	set_selected(false)


## Building gone / no longer trainable: leave the queue and go idle.
func cancel_training() -> void:
	train_target = null
	train_slot_pos = Vector3.INF
	train_reached_slot = false
	_stop_all()


# --- Forester assignment (phase 7d) ---------------------------------------------

## Assigns the brave to a forester's worker slot. It walks to the building and is
## housed inside (removed from the world, still counted as population). Ignored
## when no slot is free (no queue).
func order_forester(forester: Forester) -> void:
	if not can_take_orders():
		return
	if forester == null or not is_instance_valid(forester) or not forester.is_usable():
		return
	if not forester.has_free_slot():
		return
	_interrupt_tasks()
	if not forester.reserve_slot(self):
		return
	forester_home = forester
	forester_inside = false
	_forester_phase = ForesterPhase.JOIN
	_reset_seek()
	_set_state(State.FORESTER)


## Housed inside the forester: it is already removed from the world, so just
## settle the state (it stops ticking until dispatched to plant).
func enter_forester() -> void:
	_clear_path()
	_set_working(false)
	set_selected(false)


## Dispatched by the forester to plant a sapling at `target`: the brave steps
## back into the world (already re-registered by the forester) and walks out.
func begin_plant(target: Vector3) -> void:
	forester_inside = false
	_plant_target = target
	_forester_phase = ForesterPhase.PLANT_GO
	_reset_seek()
	if state != State.FORESTER:
		_set_state(State.FORESTER)


## Released from the forester (ejected, building lost, or a new order): drop the
## slot and go idle. forester_home is cleared FIRST so _interrupt_tasks does not
## call back into the forester.
func leave_forester() -> void:
	forester_home = null
	forester_inside = false
	_plant_target = Vector3.INF
	_stop_all()


# --- Tick ----------------------------------------------------------------------

## Worker-state dispatch; everything else (incl. the walk/idle/carry animation
## sync at the end of every tick) runs in the Unit base tick.
func _tick_state(delta: float) -> void:
	match state:
		State.GATHER:
			if _board_mill != null:
				_tick_board_haul(delta)
			elif carry_hold and carried_wood > 0:
				_tick_carry_hold(delta)
			elif task == Task.DELIVER:
				_tick_loose_deliver(delta)
			elif task == Task.PICKUP:
				_tick_pickup(delta)
			else:
				_tick_loose_chop(delta)
		State.BUILD:
			_tick_job(delta)
		State.TRAIN:
			_tick_train(delta)
		State.FORESTER:
			_tick_forester(delta)
		_:
			super._tick_state(delta)


# --- Construction job ---------------------------------------------------------------

func _tick_job(delta: float) -> void:
	if job == null or not is_instance_valid(job) or not _job_active():
		if _return_from_ended_job():
			return
		_interrupt_tasks()
		_set_state(State.IDLE)
		return
	# Wood brought by others (user bug 2026-11-21): a fetch nobody needs any more is
	# called off — on the way to the tree or pile she turns back to the site, with wood
	# in hand she brings it there. Throttled; the check is a few sums.
	_fetch_check_timer -= delta
	if _fetch_check_timer <= 0.0:
		_fetch_check_timer = FETCH_CHECK_INTERVAL
		if (task == Task.CHOP or task == Task.PICKUP) and not _job_needs_my_wood() \
				and not (task == Task.CHOP and _stands_on_job_plot(task_tree)):
			_call_off_fetch()   # (a tree on the plot is felled whether wood is needed or not)
	# Terrain deformation (landbridge, earthquake, sink) can cut a worker off
	# from its site. Checked once a second (O(1) island compare): the brave then
	# drops its wood where it stands and quits instead of walking forever
	# against an unreachable goal (phase 10d).
	_job_reach_timer -= delta
	if _job_reach_timer <= 0.0:
		_job_reach_timer = 1.0
		if not (job as Building).worker_can_reach(position):
			if carried_wood > 0 and wood_pile_manager != null:
				wood_pile_manager.deposit(position, carried_wood, carries_boards)
				carried_wood = 0
			_interrupt_tasks()
			_set_state(State.IDLE)
			return
	if _board_mill != null:
		_tick_board_haul(delta)
		return
	match task:
		Task.NONE:
			_retry_timer -= delta
			if _retry_timer <= 0.0:
				_retry_timer = TASK_RETRY
				_choose_job_task()
		Task.FLATTEN:
			_tick_flatten(delta)
		Task.CHOP:
			_tick_job_chop(delta)
		Task.PICKUP:
			_tick_pickup(delta)
		Task.DELIVER:
			_tick_deliver(delta)
		Task.CONSTRUCT:
			_tick_construct(delta)
		Task.REPAIR:
			_tick_repair(delta)
		Task.PRODUCE:
			_tick_produce(delta)
		Task.DEMOLISH:
			_tick_demolish(delta)
		Task.UPGRADE:
			_tick_upgrade(delta)


## A job binds its workers while the building is under construction or (for
## repair jobs) damaged; a finished/fully repaired building releases them.
## Workshop workers (7f) stay bound only while they HOLD one of the three
## slots — construction workers are released when the workshop finishes and
## never slide into production duty without an explicit order.
## An UPGRADE (10f) has to be listed explicitly: the building it runs on is
## finished, undamaged and not being torn down, so without this clause every
## upgrade worker would drop the job on its very next tick.
func _job_active() -> bool:
	return job.under_construction \
		or job.demolishing \
		or job.upgrading \
		or (job.health > 0 and job.health < job.max_health) \
		or (job is Workshop and job.is_usable() and self in (job as Workshop).occupants)


## Workers pick their own sensible sub-task: deliver carried wood first; then
## flatten cells nobody works on yet; spare hands fetch wood in parallel
## (nearby tree or distant pile); leftover workers pile onto the remaining
## flatten cells; once the foundation is level, everyone constructs.
func _choose_job_task() -> void:
	# A Sägewerk worker empties the full board store first (also with boards still
	# in hand after loading a game).
	if job is Sawmill and (carried_wood <= 0 or carries_boards) \
			and job.health >= job.max_health and (job as Sawmill).wants_board_hauler(self):
		_board_mill = job
		_board_goal = Vector3.INF
		_board_depot = null
		task = Task.DELIVER
		_reset_seek()
		return
	if carried_wood > 0:
		# Deliver first even while tearing the building down: the wood lands as a
		# ground pile at the same delivery point the refund goes to (the site's
		# absorption is off during a demolition), so nothing is eaten — and the
		# brave is not stuck carrying 1-3 wood through the whole teardown.
		task = Task.DELIVER
		_reset_seek()
		return
	if job.demolishing:
		task = Task.DEMOLISH
		_reset_seek()
		return
	if not job.under_construction:
		# An upgrade (10f) only ever runs on a fully healthy building, so it never
		# competes with the repair below — repair keeps its priority by definition.
		if job.upgrading:
			_choose_upgrade_task()
			return
		# A healthy workshop is production duty; a damaged one falls through
		# to the repair pipeline (and back once fixed).
		if job is Workshop and job.health >= job.max_health:
			_choose_workshop_task()
			return
		_choose_repair_task()
		return
	# Trees on the plot come down before anything else (user spec 2026-12-10):
	# the site cannot be graded while they stand. Who cannot fell (a technician)
	# or finds every remaining tree burning goes on to fetch wood below.
	if job.has_site_trees() and _claim_site_tree():
		return
	if job.needs_flatten() and job.has_unclaimed_flatten_cell():
		if _claim_flatten():
			return
	if job.wants_more_wood():
		if _try_fetch_wood():
			return
	if job.needs_flatten():
		if _claim_flatten():
			return
	# Wood is missing but no source was found above AND the progress cap is
	# reached: the site stalls (re-checked after WOOD_RECHECK_INTERVAL) and
	# this worker quits instead of hammering forever.
	if job.wants_more_wood() and job.build_progress >= job.progress_cap() - 0.0001:
		if not can_gather_wood():
			# Missing wood is not THIS worker's failure — a technician cannot
			# fetch it. Stalling here would freeze the site for 30 s and keep
			# the braves that CAN fetch it away (BuildingManager._recruit_workers
			# skips stalled sites). Wait and re-check instead.
			_end_subtask(TASK_RETRY)
			return
		job.mark_wood_stalled()
		_stop_all()
		return
	if job.foundation_done:
		task = Task.CONSTRUCT
		_reset_seek()
		return
	# Nothing to do right now: wait and re-check via the retry timer.


## Workshop duty OUTSIDE the building (7f; housed workers do not tick — the
## workshop contributes their worker-seconds itself): fetch stock wood while
## the entrance piles are short and production is idle, otherwise walk back
## in. Finding no reachable wood stalls the workshop's fetching for a while.
func _choose_workshop_task() -> void:
	var ws: Workshop = job as Workshop
	if ws.wants_outside_fetch():
		if _try_fetch_wood():
			return
		if can_gather_wood():
			ws.mark_wood_stalled()   # nothing reachable: re-checked on an interval
	task = Task.PRODUCE   # walk to the entrance and be housed again
	_reset_seek()


## Walks to the workshop entrance and is housed inside (the forester's JOIN
## walk, on the job system).
func _tick_produce(delta: float) -> void:
	if not (job is Workshop):
		_end_subtask()
		return
	var ws: Workshop = job as Workshop
	if _seek(ws.entrance_world(), FORESTER_RANGE, delta, true):
		ws.admit_worker(self)


## Repair job: fetch wood while the damage still owes some (delivered piles are
## absorbed into the building's repair buffer), hammer otherwise. No source at
## all -> the site stalls like a construction site out of wood.
func _choose_repair_task() -> void:
	if job.wants_more_repair_wood() and _try_fetch_wood():
		return
	if job.repair_wood > 0 or job.repair_wood_missing() == 0:
		task = Task.REPAIR
		_reset_seek()
		return
	# Repair wood is owed but none is banked yet. If usable wood already lies in
	# reach (a workshop banks its protected entrance stock into the repair buffer
	# only WHILE a worker is attached, and that absorb is throttled), stay on the
	# job and re-check — quitting here would detach the worker and stop the
	# absorption, deadlocking a lightly damaged workshop that still holds stock.
	# wood_incoming() and the absorb source share delivery_point()/ABSORB_RADIUS,
	# so counted wood is always bankable (no endless wait).
	if job.wood_incoming() > 0 or not can_gather_wood():
		_end_subtask(TASK_RETRY)   # see _choose_job_task: never stall for a non-fetcher
		return
	job.mark_wood_stalled()
	# A dispatched crew member keeps the slot when no repair wood is reachable.
	# The workshop retries fetching after its usual stall interval.
	if job is Workshop and self in (job as Workshop).occupants:
		task = Task.PRODUCE
		_reset_seek()
		return
	_stop_all()


## Upgrade job (10f): structurally the repair job — fetch wood while the upgrade
## still owes some, build otherwise. Unlike a repair this cannot deadlock on a
## protected stock, but the wood_incoming() wait is kept for the same reason:
## wood already lying at the entrance is about to be absorbed.
func _choose_upgrade_task() -> void:
	if job.wants_upgrade_wood() and _try_fetch_wood():
		return
	if job.upgrade_wood > 0 or job.upgrade_wood_missing() == 0:
		task = Task.UPGRADE
		_reset_seek()
		return
	if job.wood_incoming() > 0 or not can_gather_wood():
		_end_subtask(TASK_RETRY)   # see _choose_job_task: never stall for a non-fetcher
		return
	job.mark_wood_stalled()
	_stop_all()


## Chooses a wood source. A lying wood pile is used FIRST, but ONLY when it is
## close to the site AND enemy-free (see best_safe_pile). If the nearby piles
## are threatened by enemies, a tree in a safer spot is chopped instead
## (_claim_safe_tree prefers an enemy-free tree, falling back to any). Returns
## true when a fetch sub-task was set.
func _try_fetch_wood() -> bool:
	if _job_uses_boards():
		# Board building (Paket 2): boards only come from piles (a sawmill's or a
		# rack's stock, or loose boards) — there is no tree to fell for them.
		var board_pile: WoodPile = _best_board_pile()
		if board_pile == null:
			return false
		task_pile = board_pile
		task = Task.PICKUP
		_reset_seek()
		return true
	if wood_pile_manager != null:
		var pile: WoodPile = best_safe_pile()
		if pile != null:
			task_pile = pile
			task = Task.PICKUP
			_reset_seek()
			return true
	# Felling a tree for the site is still wood work: the technician takes what
	# already lies around (pile above) and otherwise waits for a brave.
	if tree_manager != null and can_gather_wood():
		var tree: TreeResource = _claim_safe_tree()
		if tree != null:
			task_tree = tree
			_chop_timer = tree.chop_time()
			task = Task.CHOP
			_reset_seek()
			return true
	return false


## Nearest wood pile (to the worker) that is close to the site, not already in
## the site's absorb radius (those get swallowed anyway) and has no enemy within
## WOOD_ENEMY_RADIUS. Null when no such safe, close pile exists.
func best_safe_pile() -> WoodPile:
	if wood_pile_manager == null or job == null or not is_instance_valid(job):
		return null
	var shop: Workshop = job as Workshop
	var site: Vector2 = Vector2(job.center_world().x, job.center_world().z)
	var drop: Vector3 = job.delivery_point()
	var entrance: Vector2 = Vector2(drop.x, drop.z)
	var worker: Vector2 = Vector2(position.x, position.z)
	var best: WoodPile = null
	var best_d: float = INF
	for pile in wood_pile_manager.piles:
		if not is_instance_valid(pile) or pile.amount <= 0:
			continue
		var pf: Vector2 = Vector2(pile.position.x, pile.position.z)
		if pf.distance_to(entrance) <= Building.ABSORB_RADIUS:
			continue   # the site absorbs these on its own
		if pf.distance_to(site) > PILE_PREFER_RADIUS:
			continue   # too far to be worth fetching over chopping
		var d: float = pf.distance_squared_to(worker)
		if d >= best_d:
			continue   # cannot beat the best so far — skip the costly checks (perf 2026-12-07)
		# Apply the same stock protection on foot as at the entrance. Otherwise
		# two farms below their stock target endlessly exchange the same logs.
		if shop != null and self in shop.occupants and shop.pile_reserved_by_peer(pile):
			continue
		if nav_grid != null and not nav_grid.same_island(position, pile.position):
			continue   # beeline-near but unreachable (below a cliff)
		if _enemies_near(pile.position, WOOD_ENEMY_RADIUS):
			continue   # guarded by enemies -> chop a tree instead
		best_d = d
		best = pile
	return best


## Nearest pile holding boards (to the worker) within BOARD_FETCH_RADIUS of the
## site, outside its absorb radius, on this island; an enemy-free one first.
## Sawmill and rack stock piles count (they are not clickable, but real piles).
func _best_board_pile() -> WoodPile:
	if wood_pile_manager == null or job == null or not is_instance_valid(job):
		return null
	return _board_pile_near(job.center_world(), job.delivery_point())


func _board_pile_near(site_pos: Vector3, drop: Vector3) -> WoodPile:
	var site: Vector2 = Vector2(site_pos.x, site_pos.z)
	var entrance: Vector2 = Vector2(drop.x, drop.z)
	var worker: Vector2 = Vector2(position.x, position.z)
	var best: WoodPile = null
	var best_d: float = INF
	var best_safe: bool = false
	for pile in wood_pile_manager.piles:
		if not is_instance_valid(pile) or pile.boards <= 0 or pile.is_burning():
			continue
		var pf: Vector2 = Vector2(pile.position.x, pile.position.z)
		if pf.distance_to(entrance) <= Building.ABSORB_RADIUS:
			continue
		if pf.distance_to(site) > Balance.BOARD_FETCH_RADIUS:
			continue
		var d: float = pf.distance_squared_to(worker)
		if best_safe and d >= best_d:
			continue
		if nav_grid != null and not nav_grid.same_island(position, pile.position):
			continue
		var safe: bool = not _enemies_near(pile.position, WOOD_ENEMY_RADIUS)
		if (safe and not best_safe) or (safe == best_safe and d < best_d):
			best = pile
			best_d = d
			best_safe = safe
	return best


## Claims the nearest chopable tree near the site, preferring one with no enemy
## within WOOD_ENEMY_RADIUS; if every reachable tree is contested, falls back to
## the nearest one anyway (better than stalling). Null when none is chopable.
func _claim_safe_tree() -> TreeResource:
	var tree: TreeResource = _nearest_claimable_tree(true)
	if tree == null:
		tree = _nearest_claimable_tree(false)
	if tree != null:
		tree.add_claimer(self)
	return tree


func _nearest_claimable_tree(require_safe: bool) -> TreeResource:
	if tree_manager == null or job == null or not is_instance_valid(job):
		return null
	# Central path-verified pick (bug backlog #4): ranked around the site,
	# walk distance checked from THIS worker — no more cliff detours.
	var filter: Callable = Callable()
	if require_safe:
		filter = func(tree: TreeResource) -> bool:
			return not _enemies_near(tree.position, WOOD_ENEMY_RADIUS)
	return tree_manager.best_tree(
		job.center_world(), position, JOB_TREE_RADIUS, true, filter)


## True when a living enemy of another tribe stands within `radius` of `pos`.
func _enemies_near(pos: Vector3, radius: float) -> bool:
	if path_service == null:
		return false
	for u in path_service.get_units_in_radius(pos, radius):
		if u.tribe_id != tribe_id and u.state != Unit.State.DEAD:
			return true
	return false


## Takes on a tree that stands on the site's own plot (Building.site_tree). It is
## an ordinary job chop — the wood is carried to the site — except that it goes on
## whether or not the site still wants wood: the tree has to go either way.
func _claim_site_tree() -> bool:
	if tree_manager == null or not can_gather_wood():
		return false
	var tree: TreeResource = job.site_tree(position)
	if tree == null:
		return false
	tree.add_claimer(self)
	task_tree = tree
	_chop_timer = tree.chop_time()
	task = Task.CHOP
	_reset_seek()
	return true


## True when `tree` stands on the plot of this worker's construction site.
## Untyped parameter: the tree may be freed (see _tree_valid).
func _stands_on_job_plot(tree) -> bool:
	if not _tree_valid(tree) or job == null or not is_instance_valid(job) \
			or not job.under_construction:
		return false
	return job.footprint_rect().has_point(Vector2i(
		int(floor(tree.position.x / TerrainData.CELL_SIZE)),
		int(floor(tree.position.z / TerrainData.CELL_SIZE))))


func _claim_flatten() -> bool:
	var c: Vector2i = job.claim_flatten_cell(position)
	if c.x < 0:
		return false
	task_cell = c
	task = Task.FLATTEN
	_reset_seek()
	return true


func _tick_flatten(delta: float) -> void:
	if not job.flatten_cell_pending(task_cell):
		_end_subtask()
		return
	if not _seek(_cell_world(task_cell), WORK_RANGE, delta, true):
		return
	_set_working(true)
	hop_visual = true
	if job.work_flatten(task_cell, FLATTEN_RATE * delta):
		job.release_flatten_cell(task_cell)
		_end_subtask()


## Harvests the claimed tree one wood at a time; keeps chopping the same tree
## until the carry capacity is full, the tree is gone or the site has enough
## incoming wood, then delivers.
func _tick_job_chop(delta: float) -> void:
	if not _tree_valid(task_tree):
		task_tree = null
		# Felled by somebody else while we already carry some: top up first.
		if carried_wood > 0 and not job.has_site_trees() and _top_up_for_job():
			return
		# A tree on the plot that fell to somebody else: straight on to the next.
		_end_subtask(0.0 if job.has_site_trees() else TASK_RETRY)
		return
	# A tree on the plot stands on nav-solid cells: the last stretch is walked
	# directly, like a grader's way to its cell.
	var site_chop: bool = _stands_on_job_plot(task_tree)
	if not _seek_tree(delta, site_chop):
		return
	_set_working(true)
	_face_toward(task_tree.position)
	_chop_timer -= delta
	if _chop_timer <= 0.0:
		if site_chop and task_tree.wood_yield() <= 0:
			# A young fern (or sapling) on the plot: it comes down in one go, without wood
			# (user spec 2026-12-22). Straight on to the next work of the site.
			tree_manager.clear_tree(task_tree)
			task_tree = null
			_end_subtask()
			return
		_begin_load(false)
		var chopped: int = tree_manager.harvest_tree(task_tree)
		carried_wood += chopped
		dbg_wood_chopped[tribe_id] = int(dbg_wood_chopped.get(tribe_id, 0)) + chopped
		# Full load (2026-12-20): keep chopping until the load is full or the site
		# needs no more than we already carry. The site used to count our OWN
		# remaining claim as incoming (_job_wants_wood), so with a few workers each
		# one stopped after a single piece — the "one wood per trip" builders.
		if carried_wood >= CARRY_CAPACITY or not _tree_valid(task_tree) \
				or (not site_chop and not _job_wants_more_from_me()):
			var spent: bool = not _tree_valid(task_tree)
			if tree_manager != null and _tree_valid(task_tree):
				tree_manager.release_claim(task_tree, self)
			task_tree = null
			_set_working(false)
			_reset_seek()
			# The tree ran out with room left: top the load up from the next
			# source near the site instead of walking a half load.
			if spent and not site_chop and _top_up_for_job():
				return
			task = Task.DELIVER
		else:
			_chop_timer = task_tree.chop_time()


func _tick_pickup(delta: float) -> void:
	if _golem_source != null:
		_tick_golem_pickup(delta)
		return
	if _haul_source != null:
		_tick_haul_pickup(delta)
		return
	if task_pile == null or not is_instance_valid(task_pile) \
			or task_pile.count_of(_pile_material(task_pile)) <= 0:
		task_pile = null
		if has_supply_job():
			if not _choose_supply_task():
				_stop_all()
			return
		# Emptied by the others (2026-12-21): the next pile of the clicked heap.
		if _next_heap_pile():
			return
		_end_subtask(TASK_RETRY)
		return
	if not _seek(task_pile.position, PICKUP_RANGE, delta):
		return
	var pile_pos: Vector3 = task_pile.position
	var boards: bool = _pile_material(task_pile)
	_begin_load(boards)
	carried_wood += wood_pile_manager.take_from_pile(task_pile, CARRY_CAPACITY - carried_wood,
		boards)
	task_pile = null
	# Manual pickup of a pile that already lies at a friendly building: relay
	# the wood to the nearest wood depot instead (skipping depots that already
	# "own" this spot), if one exists — otherwise deliver as before.
	# The `_supply_target == null` guard is mandatory: without it a supply job turns
	# SILENTLY into a depot->depot relay as soon as its source pile lies at a
	# friendly building — and a rack's own stock pile always does. This is the
	# nastiest interaction of the whole change.
	if state == State.GATHER and job == null and carried_wood > 0 \
			and _supply_target == null and not carry_hold \
			and _pile_near_friendly_building(pile_pos):
		var depot: WoodDepot = _nearest_depot(pile_pos, null, pile_pos)
		if depot != null:
			_haul_target = depot
			_start_loose_deliver()
			return
	# Standing area order (10g): fill the load from the next source in the area
	# before hauling, exactly like the tree path does.
	if _fills_full_load() and carried_wood < CARRY_CAPACITY and _next_area_source():
		return
	# Site/workshop worker (2026-12-20): a small pile does not end the trip either.
	if not carry_hold and _top_up_for_job():
		return
	# Manual pickup (2026-12-21): a half load is topped up from the clicked heap.
	if carried_wood < CARRY_CAPACITY and _next_heap_pile():
		return
	if carry_hold and carried_wood > 0:
		# Aufnehmen und HALTEN (10h): kein Task.DELIVER. Der naechste Rechtsklick
		# entscheidet, wohin — bis dahin laeuft der Ablege-Countdown.
		task = Task.NONE
		_carry_hold_timer = 0.0
		_reset_seek()
		return
	task = Task.DELIVER if carried_wood > 0 else Task.NONE
	_reset_seek()


## Piles of the heap around `spot` that a manual pickup may spread to (2026-12-21),
## nearest to `spot` first: within Balance.PILE_PICKUP_SPREAD_RADIUS, clickable (no
## rack stock, no sawmill store), not burning, holding the `boards` material (boards
## only from piles without wood — a pickup takes the wood first), on our island, and
## lying at an own building exactly when `spot` does: wood at a building is stock
## there and is never swept up because a heap next to it was clicked.
func pickup_heap(spot: Vector3, boards: bool) -> Array[WoodPile]:
	var out: Array[WoodPile] = []
	if wood_pile_manager == null or spot == Vector3.INF:
		return out
	var at_building: bool = _pile_near_friendly_building(spot)
	var scored: Array = []
	for pile in wood_pile_manager.piles_in_radius(spot, Balance.PILE_PICKUP_SPREAD_RADIUS):
		if not pile.clickable or pile.is_burning() or pile.count_of(boards) <= 0:
			continue
		if boards and pile.amount > 0:
			continue
		if _pile_near_friendly_building(pile.position) != at_building:
			continue
		if nav_grid != null and not nav_grid.same_island(position, pile.position):
			continue
		scored.append([_flat_dist(spot, pile.position), pile])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for pair in scored:
		out.append(pair[1])
	return out


## Manual pickup only (no job, area or supply order): the pile of the clicked heap
## nearest to this brave, of the material in hand (empty-handed: wood, else boards).
## False when the heap is used up or this is not a manual pickup.
func _next_heap_pile() -> bool:
	if _pickup_spot == Vector3.INF or job != null or has_chop_area() or has_supply_job() \
			or _haul_source != null or _golem_source != null or carried_wood >= CARRY_CAPACITY:
		return false
	var kinds: Array[bool] = []
	if carried_wood > 0:
		kinds.append(carries_boards)
	else:
		kinds.append_array([false, true])
	for boards in kinds:
		var best: WoodPile = null
		var best_d: float = INF
		for pile in pickup_heap(_pickup_spot, boards):
			var d: float = _flat_dist(position, pile.position)
			if d < best_d:
				best_d = d
				best = pile
		if best != null:
			task_pile = best
			task = Task.PICKUP
			_reset_seek()
			return true
	return false


## Depot->depot haul: fetch a load from the source depot's rack, then deliver
## it via the loose-deliver path (fixed `_haul_target`).
func _tick_haul_pickup(delta: float) -> void:
	# A supply job (10g) fetches from a rack WITHOUT a depot target: its target is
	# _supply_target. _haul_valid() demands a depot target and called every rack
	# pickup of a supply job off on the first tick (bug found 2026-11-23).
	var source_ok: bool = _haul_valid() or (has_supply_job()
		and is_instance_valid(_haul_source) and _haul_source.is_usable())
	if not source_ok or not is_instance_valid(_haul_source) \
			or _haul_source.stored_wood() <= 0:
		_stop_all()
		return
	if not _seek(_haul_source.delivery_point(), DELIVER_RANGE, delta, true):
		return
	_begin_load(false)
	carried_wood += _haul_source.take_stored(CARRY_CAPACITY - carried_wood)
	if carried_wood <= 0:
		_stop_all()
		return
	_start_loose_deliver()


## Golem->depot haul: walk to his pile (re-aimed only when it drifted), take a
## load, then deliver it into the fixed depot via the loose-deliver path.
func _tick_golem_pickup(delta: float) -> void:
	if not _golem_haul_valid():
		_stop_all()
		return
	var pile: WoodPile = (_golem_source as GenesisGolem).wood_pile()
	if _golem_goal == Vector3.INF or _flat_dist(_golem_goal, pile.position) > GOLEM_REAIM:
		_golem_goal = pile.position
	if not _seek(_golem_goal, PICKUP_RANGE, delta):
		return
	if _flat_dist(position, pile.position) > PICKUP_RANGE + GOLEM_REAIM:
		_golem_goal = Vector3.INF   # he walked on while we arrived: follow him
		return
	_golem_goal = Vector3.INF
	_begin_load(false)
	carried_wood += wood_pile_manager.take_from_pile(pile, CARRY_CAPACITY - carried_wood)
	if carried_wood <= 0:
		_stop_all()
		return
	_start_loose_deliver()


func _haul_valid() -> bool:
	return _haul_source != null and is_instance_valid(_haul_source) \
		and _haul_source.is_usable() and _haul_target != null \
		and is_instance_valid(_haul_target) and _haul_target.is_usable() \
		and _haul_target.storage_left() > 0


func _tick_deliver(delta: float) -> void:
	if carried_wood <= 0:
		_end_subtask()
		return
	# Deliver to a reachable spot at the site (entrance, or the nearest walkable
	# perimeter cell if the doorway is walled off) — not the raw entrance, which
	# may be unreachable (water/slope) and leave the worker stuck with the wood.
	var target: Vector3 = job.delivery_point()
	if not _seek(target, DELIVER_RANGE, delta, true):
		return
	if wood_pile_manager != null:
		wood_pile_manager.deposit(position, carried_wood, carries_boards)
		carried_wood = 0
	_end_subtask()


func _tick_construct(delta: float) -> void:
	if not job.foundation_done:
		_end_subtask()
		return
	if not _seek(job.center_world(), job.interact_range(), delta):
		return
	_set_working(true)
	_face_toward(job.center_world())
	job.add_build_work(delta)   # worker-seconds (Balance.BUILD_WORK_PER_WOOD, user spec 2026-12-15)
	# Periodically re-check whether wood ran short (then go chop instead of
	# hammering against the progress cap).
	_retry_timer -= delta
	if _retry_timer <= 0.0:
		_retry_timer = 2.0
		if job.wants_more_wood():
			_end_subtask()


## Tears the job building down (phase 10d): the mirror image of _tick_construct.
## build_progress runs backwards at the build rate; Building.work_demolish pays
## the refund out in portions and removes the building at zero. No wood re-check
## — a demolition never needs any.
func _tick_demolish(delta: float) -> void:
	if not job.demolishing:
		_end_subtask()
		return
	if not _seek(job.center_world(), job.interact_range(), delta):
		return
	_set_working(true)
	_face_toward(job.center_world())
	job.work_demolish(BUILD_RATE * Balance.DEMOLISH_RATE_FACTOR * delta)


## Hammers repair HP into the (damaged, finished) job building. Building.repair
## returns false when it runs dry of delivered wood — then re-choose (fetch
## more or stall). Full repair releases the worker via the _job_active guard.
func _tick_repair(delta: float) -> void:
	if job.under_construction or job.health <= 0 or job.health >= job.max_health:
		_end_subtask()
		return
	if not _seek(job.center_world(), job.interact_range(), delta):
		return
	_set_working(true)
	_face_toward(job.center_world())
	if not job.repair(REPAIR_RATE * delta):
		_end_subtask()


## Builds the next stage of the (finished, healthy) job building (phase 10f).
## Building.work_upgrade returns false when it runs dry of delivered wood — then
## re-choose (fetch more or stall). A finished upgrade clears `upgrading`, which
## releases the worker via the _job_active guard.
func _tick_upgrade(delta: float) -> void:
	if not job.upgrading:
		_end_subtask()
		return
	if not _seek(job.center_world(), job.interact_range(), delta):
		return
	_set_working(true)
	_face_toward(job.center_world())
	if not job.work_upgrade(Balance.HUT_UPGRADE_RATE_FACTOR * delta / job.upgrade_work_seconds()):
		# Work caught up with the delivered wood. upgrade_wood counts ALL wood so far
		# (not a buffer), so _choose_upgrade_task would send her straight back here
		# when no tree is in reach — a per-tick loop of two best_tree searches per
		# brave (Inselreich siege 2026-12-07). Re-choose after the usual retry pause.
		_end_subtask(TASK_RETRY if job.upgrading else 0.0)


## Does the job still need the wood THIS brave is fetching? Like _job_wants_wood, but
## without her own share (carried + claimed tree) in the incoming wood — counted in, her
## own claim would always make the fetch look needed. False when the wood the others
## bring (and what lies at the site) already covers the demand.
func _job_needs_my_wood() -> bool:
	if job == null or not is_instance_valid(job):
		return false
	var mine: int = carried_of(true) if _job_uses_boards() \
		else carried_of(false) + claimed_tree_yield()
	var others: int = job.wood_incoming() - mine
	if job.under_construction:
		return not job.demolishing and job.wood_needed_total() > others
	if job.upgrading:
		return job.upgrade_wood_missing() > others
	if job is Workshop and job.health >= job.max_health:
		# Workshop stock (Workshop.wants_more_stock_wood) counts the occupants' wood in
		# hand and claimed — hers taken out again, like `others` above.
		var ws: Workshop = job as Workshop
		if not ws.is_usable():
			return false
		var incoming: int = -(carried_of(false) + claimed_tree_yield())
		for b in ws.occupants:
			if is_instance_valid(b):
				incoming += b.carried_of(false) + b.claimed_tree_yield()
		return ws.stock_wood() + incoming < ws.stock_target()
	return not job.demolishing and job.health > 0 and job.health < job.max_health \
		and job.repair_wood_missing() > others


## Calls off a wood fetch the job no longer needs (user bug 2026-11-21): the claimed tree
## or pile is let go; wood already in hand goes to the site, else she re-chooses at once
## (and walks back to build, repair or upgrade).
func _call_off_fetch() -> void:
	if tree_manager != null and _tree_valid(task_tree):
		tree_manager.release_claim(task_tree, self)
	task_tree = null
	task_pile = null
	_set_working(false)
	if carried_wood > 0:
		task = Task.DELIVER
		_reset_seek()
		return
	_end_subtask()


## The job ended while she was out (user bug 2026-11-21: the site was finished or the
## upgrade done with wood others brought — before, she dropped her load on the spot and
## stood idle in the woods, too far for the hut to take her back in). She walks back to
## the building: with wood in hand she puts it down there (it absorbs it like any
## delivery), empty-handed she just returns — near the building the hut's growth control
## picks her up as crew again. False when there is nothing to return to or she is there.
func _return_from_ended_job() -> bool:
	if job == null or not is_instance_valid(job) or job.health <= 0 or job.demolishing \
			or job.tribe_id != tribe_id or not job.worker_can_reach(position):
		return false
	var home: Vector3 = job.delivery_point()
	var into: Building = job
	var wood: int = carried_wood
	if wood <= 0 and _flat_dist(position, home) <= JOB_RETURN_MIN_DIST:
		return false
	carried_wood = 0   # (kept out of _interrupt_tasks, which would drop it right here)
	_interrupt_tasks()
	carried_wood = wood
	if wood > 0:
		carry_hold = true
		_carry_hold_timer = 0.0
		_carry_drop_goal = home
		_carry_drop_into = into
		task = Task.NONE
		_reset_seek()
		_set_state(State.GATHER)
		return true
	_set_state(State.IDLE)
	order_move(home)
	return true


## Wood demand of the current job (construction vs. upgrade vs. repair vs.
## workshop stock). Without the upgrade branch a chopper would stop after its
## FIRST log, because a healthy building owes no repair wood.
func _job_wants_wood() -> bool:
	if job == null or not is_instance_valid(job):
		return false
	if job.under_construction:
		return job.wants_more_wood()
	if job.upgrading:
		return job.wants_upgrade_wood()
	if job is Workshop and job.health >= job.max_health:
		return (job as Workshop).wants_more_stock_wood()
	return job.wants_more_repair_wood()


## Whether the job still needs wood BEYOND what this worker already carries
## (2026-12-20). _job_wants_wood() counts our own remaining tree claim as
## incoming, which is right for everybody else's decision but made the claimer
## itself stop after one piece. Here the claim is left out, our carried wood stays in.
func _job_wants_more_from_me() -> bool:
	_claim_excluded = true
	var wants: bool = _job_wants_wood()
	_claim_excluded = false
	return wants


## Job worker with room in the load whose site still needs more: fetch the next
## pile or tree near the site before delivering. True when a new sub-task started.
func _top_up_for_job() -> bool:
	if job == null or not is_instance_valid(job) or carried_wood <= 0 \
			or carried_wood >= CARRY_CAPACITY or job.demolishing:
		return false
	if not _job_wants_more_from_me():
		return false
	return _try_fetch_wood()


## The job building just went into demolition (phase 10d): abandon whatever
## sub-task is running and re-choose. Without this a worker mid-flatten/chop/
## build/repair would never notice — _choose_job_task is only reached through the
## Task.NONE branch of _tick_job. Releases the claims _end_subtask does NOT
## release (flatten cell, claimed tree), same as _on_seek_failed.
func switch_to_demolish() -> void:
	if job != null and is_instance_valid(job):
		if task_cell.x >= 0:
			job.release_flatten_cell(task_cell)
	if tree_manager != null and _tree_valid(task_tree):
		tree_manager.release_claim(task_tree, self)
	task_tree = null
	task_pile = null
	_end_subtask()   # Task.NONE -> the next tick picks DEMOLISH


## Player order (right-click with braves on a Sägewerk whose store is full, or —
## since 2026-12-21 — that holds boards and has no free worker slot for this brave):
## carry its boards out to where the sawmill delivers them (Sawmill.board_drop_point)
## until the store is empty. False when this brave cannot.
func order_board_haul(mill: Sawmill) -> bool:
	if not can_take_orders() or not can_gather_wood():
		return false
	if mill == null or not is_instance_valid(mill) or not mill.is_usable() \
			or mill.stored_boards() <= 0:
		return false
	_interrupt_tasks()
	_board_mill = mill
	_board_goal = Vector3.INF
	_board_depot = null
	task = Task.DELIVER
	_reset_seek()
	_set_state(State.GATHER)
	return true


## Loading a game: back on the board haul of `mill` (the store may still be unlinked).
func resume_board_haul(mill: Sawmill) -> void:
	if mill == null or not is_instance_valid(mill):
		return
	_interrupt_tasks()
	_board_mill = mill
	_board_goal = Vector3.INF
	_board_depot = null
	task = Task.DELIVER
	_reset_seek()
	_set_state(State.GATHER)


## The Sägewerk whose boards this brave is carrying out (null: none).
func board_haul_mill():
	if _board_mill != null and is_instance_valid(_board_mill):
		return _board_mill
	return null


## One board-haul step: empty-handed walk to the sawmill's entrance and take a load
## from the store; loaded walk to the drop point and put it down (into the depot's
## rack, else onto the pile there). Ends when the store is empty — a worker then goes
## back in (and also once the emptying is over), anyone else stands idle.
func _tick_board_haul(delta: float) -> void:
	var mill = board_haul_mill()
	if mill == null or not mill.is_usable():
		_end_board_haul()
		return
	if carried_wood > 0 and not carries_boards:
		if wood_pile_manager != null:
			wood_pile_manager.deposit(position, carried_wood, false)
		carried_wood = 0
	task = Task.DELIVER   # (keeps the fetch call-off and the idle checks away)
	if carried_wood <= 0:
		if mill.stored_boards() <= 0 or (state == State.BUILD and not mill.emptying):
			_end_board_haul()
			return
		if not _seek(mill.delivery_point(), DELIVER_RANGE, delta, true):
			return
		_begin_load(true)
		carried_wood += mill.take_boards(CARRY_CAPACITY - carried_wood)
		_board_goal = Vector3.INF
		_reset_seek()
		if carried_wood <= 0:
			_end_board_haul()
		return
	if _board_goal == Vector3.INF:
		_board_goal = mill.board_drop_point()
		var target = mill.board_drop_target()
		_board_depot = target if target is WoodDepot else null
	if not _seek(_board_goal, DELIVER_RANGE, delta, true):
		return
	if wood_pile_manager != null:
		if _board_depot != null and is_instance_valid(_board_depot):
			carried_wood -= (_board_depot as WoodDepot).store_wood(carried_wood, true)
		if carried_wood > 0:
			wood_pile_manager.deposit(_board_goal, carried_wood, true)
	carried_wood = 0
	_board_goal = Vector3.INF
	_board_depot = null
	_reset_seek()


func _end_board_haul() -> void:
	_board_mill = null
	_board_goal = Vector3.INF
	_board_depot = null
	if carried_wood > 0 and wood_pile_manager != null:
		wood_pile_manager.deposit(position, carried_wood, carries_boards)
		carried_wood = 0
	if state == State.BUILD and job is Workshop:
		task = Task.PRODUCE   # back in to saw
		_reset_seek()
	else:
		_stop_all()


## Ends the current sub-task and re-chooses after `retry` seconds. Success
## paths pass 0.0 (immediate re-choose keeps workers responsive); FAILURE
## paths (unreachable goal, vanished tree/pile) pass TASK_RETRY — otherwise a
## stuck worker re-runs the expensive tree/pile search every sim tick (30 Hz)
## instead of at the nominal task cadence (phase 8 early-game lag).
func _end_subtask(retry: float = 0.0) -> void:
	task = Task.NONE
	task_cell = Vector2i(-1, -1)
	hop_visual = false
	_set_working(false)
	_reset_seek()
	_retry_timer = retry
	if retry <= 0.0:
		_seek_fail_streak = 0   # a successful sub-task ends the failure streak


# --- Loose chopping (manual order, no job) ----------------------------------------
## Chop a full load (CARRY_CAPACITY), carry it to the nearest own building
## (preferring an existing pile there), then return to the chopping spot. Until
## 2026-12-20 the single-tree order carried ONE piece per trip; now every loose
## order fills the load (user spec: same load size everywhere). An AREA order
## (has_chop_area, phase 10e) additionally chains to lying wood in the area.

func retire_area_order() -> void:
	if not has_chop_area():
		return
	if carried_wood <= 0:
		_stop_all()
	else:
		_retire_after_delivery = true
		if task != Task.DELIVER:
			if tree_manager != null and _tree_valid(task_tree):
				tree_manager.release_claim(task_tree, self)
			task_tree = null
			task_pile = null
			_start_loose_deliver()


func _tick_loose_chop(delta: float) -> void:
	if not _tree_valid(task_tree):
		task_tree = null
		if _area_retry > 0.0:
			# Holding an area order: wait out the retry delay without searching.
			_area_retry -= delta
			_set_working(false)
			return
		# No tree left: lying wood inside the area is the second source (10g).
		if not _next_loose_tree() and not _next_area_pile():
			if carried_wood > 0:
				_start_loose_deliver()
			elif not _area_retry_hold():
				_stop_all()
			return
		if task == Task.PICKUP:
			return   # switched to a pile: the PICKUP branch takes over next tick
	if not _seek_tree(delta):
		return
	_set_working(true)
	_face_toward(task_tree.position)
	_chop_timer -= delta
	if _chop_timer <= 0.0:
		var got: int = tree_manager.harvest_tree(task_tree) if tree_manager != null else 0
		_begin_load(false)
		carried_wood += got
		dbg_wood_chopped[tribe_id] = int(dbg_wood_chopped.get(tribe_id, 0)) + got
		_loose_return_pos = position
		# Keep filling the load, and prefer staying on the SAME tree (harvest_tree
		# only ever takes one piece and the claim is already ours, so the next piece
		# costs zero walking). Since 2026-12-20 for every loose order, the
		# single-tree right-click included (it used to carry one piece per trip).
		if carried_wood < CARRY_CAPACITY \
				and _tree_valid(task_tree) and task_tree.wood_yield() > 0:
			_chop_timer = task_tree.chop_time()
			return
		# Load full or tree spent: release the tree.
		if tree_manager != null and _tree_valid(task_tree):
			tree_manager.release_claim(task_tree, self)
		task_tree = null
		_set_working(false)
		# Load not full yet and the tree is spent: chain to the next source (area:
		# tree, else lying wood; single tree: its neighbour) instead of walking a
		# half-empty load home.
		if carried_wood < CARRY_CAPACITY and (_next_area_source() if _fills_full_load() \
				else _next_loose_tree()):
			return
		if carried_wood > 0:
			_start_loose_deliver()
		elif not _next_loose_tree() and not _area_retry_hold():
			_stop_all()


func _start_loose_deliver() -> void:
	task = Task.DELIVER
	_loose_deliver_goal = Vector3.INF
	_loose_deliver_recheck = 0.0
	_loose_deliver_building = null
	_set_working(false)
	_reset_seek()


func _tick_loose_deliver(delta: float) -> void:
	if carried_wood <= 0:
		task = Task.CHOP
		if not _next_loose_tree() and not _area_retry_hold():
			_stop_all()
		return
	# The drop target is picked ONCE per delivery and only re-evaluated on a
	# slow cadence with hysteresis. Recomputing building+pile every tick
	# flip-flopped between near-equidistant targets: the brave replanned each
	# tick and spun on the spot without moving (user bug report).
	_loose_deliver_recheck -= delta
	if _loose_deliver_goal == Vector3.INF or _loose_deliver_recheck <= 0.0:
		_loose_deliver_recheck = 1.5
		if has_supply_job():
			# Supply job: the load goes to exactly this target (2026-11-23). It used
			# to fall through to the neediest building within DEPOT_PREFER_RADIUS of
			# the carrier — i.e. next to the SOURCE, so wood fetched from the far side
			# of the base never reached the site it was fetched for.
			_loose_deliver_goal = _supply_target.delivery_point()
			_loose_deliver_building = _supply_target
		elif _haul_target != null and is_instance_valid(_haul_target) \
				and _haul_target.is_usable() and _haul_target.storage_left() > 0:
			# Fixed depot target (pile relay / depot haul): no nearest-building
			# re-pick — the wood goes into exactly this rack.
			_loose_deliver_goal = _haul_target.delivery_point()
			_loose_deliver_building = _haul_target
		else:
			if _haul_target != null:
				# Target depot vanished/filled up: drop the fixed target (and
				# any haul loop) and deliver like normal loose wood.
				_haul_target = null
				_haul_source = null
				_loose_deliver_goal = Vector3.INF
			# 10h Teil 3: NEED before proximity. Picking the nearest target left huge
			# piles at workshops while huts waited to upgrade (user report). The
			# consumer with the biggest OPEN demand in reach wins now.
			var building: Building = _neediest_target_in_reach()
			if building == null and has_chop_area():
				# Nothing needs wood: an area crew still prefers a rack within
				# DEPOT_PREFER_RADIUS over a merely nearer hut, so the load ends up in
				# storage and the crew keeps hauling to ONE spot instead of scattering
				# piles across the village.
				var depot: WoodDepot = _nearest_depot(position)
				if depot != null and _flat_dist(position, depot.delivery_point()) \
						<= DEPOT_PREFER_RADIUS:
					building = depot
			if building == null:
				building = _nearest_own_building()
			if building == null:
				# No building anywhere: drop the wood on the spot (old behaviour).
				if wood_pile_manager != null:
					wood_pile_manager.deposit(position, carried_wood, carries_boards)
					carried_wood = 0
				if _retire_after_delivery:
					_stop_all()
					return
				task = Task.CHOP
				if not _next_loose_tree() and not _area_retry_hold():
					_stop_all()
				return
			var goal: Vector3 = _loose_drop_target(building)
			# Switch only when the fresh target is clearly (2 m) closer.
			if _loose_deliver_goal == Vector3.INF \
					or _flat_dist(position, goal) + 2.0 < _flat_dist(position, _loose_deliver_goal):
				_loose_deliver_goal = goal
				_loose_deliver_building = building
	if not _seek(_loose_deliver_goal, DELIVER_RANGE, delta, true):
		return
	if wood_pile_manager != null:
		# Deliver INTO a wood depot's rack first; leftovers (rack full) and
		# non-depot targets drop as a normal ground pile.
		# Validity FIRST: the target may have been freed during the walk (demolished,
		# destroyed) and `is` on a freed instance is a script error (user bug 2026-11-21).
		if is_instance_valid(_loose_deliver_building) \
				and _loose_deliver_building is WoodDepot:
			carried_wood -= (_loose_deliver_building as WoodDepot).store_wood(carried_wood, carries_boards)
		if carried_wood > 0:
			wood_pile_manager.deposit(position, carried_wood, carries_boards)
		carried_wood = 0
	_loose_deliver_goal = Vector3.INF
	_loose_deliver_building = null
	if has_supply_job():
		# Standing supply job (10g): next trip, or done once the target is funded.
		_haul_source = null
		if not _choose_supply_task():
			_stop_all()
		return
	if _golem_source != null:
		# Golem->depot haul (2026-12-06): next trip while he still has wood, the
		# depot room and no real demand near him outranks it.
		if _golem_haul_valid():
			task = Task.PICKUP
			_reset_seek()
		else:
			_stop_all()
		return
	if _haul_source != null:
		# Depot->depot pendulum: keep hauling until the source runs dry or the
		# target fills up, then rest at the target.
		if _haul_valid() and _haul_source.stored_wood() > 0:
			task = Task.PICKUP
			_reset_seek()
		else:
			_stop_all()
		return
	if _retire_after_delivery:
		_stop_all()
		return
	_haul_target = null
	task = Task.CHOP
	# _area_retry_hold keeps a standing area order alive when every remaining
	# claim slot is held by a crewmate that is still walking home.
	if not _next_loose_tree() and not _area_retry_hold():
		_stop_all()


## Preferred drop-off near a building: an existing pile with space close to the
## entrance (so wood consolidates onto it), otherwise the entrance itself.
func _loose_drop_target(building: Building) -> Vector3:
	# Reachable drop spot (entrance or nearest walkable perimeter cell), so wood
	# is not stranded at the trees when the doorway itself cannot be reached.
	var drop: Vector3 = building.delivery_point()
	if wood_pile_manager != null:
		var pile: WoodPile = wood_pile_manager.pile_with_space_near(
			drop, DROP_CONSOLIDATE_RADIUS)
		if pile != null:
			return pile.position
	return drop


func _nearest_own_building() -> Building:
	if tribe == null:
		return null
	var best: Building = null
	var best_dist: float = INF
	var flat: Vector2 = Vector2(position.x, position.z)
	for building in tribe.buildings:
		if not is_instance_valid(building):
			continue
		var d: float = Vector2(building.position.x, building.position.z).distance_squared_to(flat)
		if d >= best_dist:
			continue
		if nav_grid != null and not nav_grid.same_island(position, building.delivery_point()):
			continue   # beeline-near but unreachable (below a cliff)
		best_dist = d
		best = building
	return best


## Nearest own, usable wood depot with free storage. `exclude` skips a specific
## depot (haul source); with `exclude_near` set, depots whose footprint lies
## within ABSORB_RADIUS of that spot are skipped too (relaying a pile to a
## depot that already "owns" it would be a no-op walk).
func _nearest_depot(from: Vector3, exclude: WoodDepot = null,
		exclude_near: Vector3 = Vector3.INF) -> WoodDepot:
	if tribe == null:
		return null
	var best: WoodDepot = null
	var best_dist: float = INF
	var flat: Vector2 = Vector2(from.x, from.z)
	for building in tribe.buildings:
		if building == exclude or not is_instance_valid(building):
			continue
		if not (building is WoodDepot) or not building.is_usable():
			continue
		var depot: WoodDepot = building as WoodDepot
		if depot.storage_left() <= 0:
			continue
		if exclude_near != Vector3.INF and depot.footprint_distance_to(
				Vector2(exclude_near.x, exclude_near.z)) <= Building.ABSORB_RADIUS:
			continue
		var d: float = Vector2(depot.position.x, depot.position.z).distance_squared_to(flat)
		if d >= best_dist:
			continue
		if nav_grid != null and not nav_grid.same_island(position, depot.delivery_point()):
			continue
		best_dist = d
		best = depot
	return best


## Whether `pos` lies at a friendly building (within ABSORB_RADIUS of any own
## building's footprint) — such wood is already "delivered".
func _pile_near_friendly_building(pos: Vector3) -> bool:
	if tribe == null:
		return false
	var flat: Vector2 = Vector2(pos.x, pos.z)
	for building in tribe.buildings:
		if not is_instance_valid(building):
			continue
		if building.footprint_distance_to(flat) <= Building.ABSORB_RADIUS:
			return true
	return false


## Next tree near the current chopping spot (after a delivery the brave
## returns to where it was working). A standing area order overrides the
## chain radius and searches its rectangle instead.
func _next_loose_tree() -> bool:
	if has_chop_area():
		return _next_area_tree()
	if tree_manager == null:
		return false
	if not order_queue.is_empty():
		# Shift orders wait: the single-tree order covers THAT tree only (piece by
		# piece) and does not chain on to its neighbours, so the queue moves on.
		if not _tree_valid(_order_tree) or _order_tree.wood_yield() <= 0:
			return false
		task_tree = _order_tree
		_order_tree.add_claimer(self)
		task = Task.CHOP
		_chop_timer = _order_tree.chop_time()
		_reset_seek()
		return true
	var search_from: Vector3 = _loose_return_pos if _loose_return_pos != Vector3.INF else position
	var tree: TreeResource = tree_manager.claim_nearest_tree(
		search_from, CHOP_CHAIN_RADIUS, self, position)
	if tree == null:
		return false
	task_tree = tree
	task = Task.CHOP
	_chop_timer = tree.chop_time()
	_reset_seek()
	return true


# --- Training ----------------------------------------------------------------------------

## Walks to the queue slot the building assigned; flags train_reached_slot while
## standing in it (recomputed each tick, so it drops when the slot shifts as the
## queue advances). The building admits the front brave on its own tick.
func _tick_train(delta: float) -> void:
	if not is_instance_valid(train_target) or not train_target.is_usable():
		cancel_training()
		return
	var slot: Vector3 = train_slot_pos
	if slot == Vector3.INF:
		slot = train_target.entrance_world()   # until the building assigns one
	if train_reached_slot and slot == _reached_slot and position == _reached_from:
		return
	train_reached_slot = _seek(slot, TRAIN_SLOT_RANGE, delta)
	if train_reached_slot:
		_reached_slot = slot
		_reached_from = position
		_face_toward(train_target.center_world())


# --- Forester work (phase 7d) ------------------------------------------------------

## Walks in to be housed, out to a plant spot (kneel, plant a sapling) and back
## in — one dispatched worker at a time (the forester drives the dispatching).
func _tick_forester(delta: float) -> void:
	if forester_home == null or not is_instance_valid(forester_home) \
			or not forester_home.is_usable():
		leave_forester()
		return
	match _forester_phase:
		ForesterPhase.JOIN:
			if _seek(forester_home.entrance_world(), FORESTER_RANGE, delta, true):
				forester_home.admit_worker(self)
		ForesterPhase.PLANT_GO:
			if _plant_target == Vector3.INF:
				_forester_phase = ForesterPhase.RETURN
				_reset_seek()
				return
			if _seek(_plant_target, PLANT_RANGE, delta, true):
				_face_toward(_plant_target)
				_set_working(true)
				_kneel_timer = PLANT_KNEEL_TIME
				_forester_phase = ForesterPhase.KNEEL
		ForesterPhase.KNEEL:
			_face_toward(_plant_target)
			_kneel_timer -= delta
			if _kneel_timer <= 0.0:
				_set_working(false)
				forester_home.on_worker_planted(self)
				_plant_target = Vector3.INF
				_forester_phase = ForesterPhase.RETURN
				_reset_seek()
		ForesterPhase.RETURN:
			if _seek(forester_home.entrance_world(), FORESTER_RANGE, delta, true):
				forester_home.reabsorb_worker(self)


# --- Task bookkeeping --------------------------------------------------------------------

## Unit.is_held_out_of_world plus the brave's own holders: a workshop or forester
## it is housed in, the training building it is being trained in.
func is_held_out_of_world() -> bool:
	if super():
		return true
	if workshop_inside and job != null and is_instance_valid(job) and job is Workshop \
			and (job as Workshop).occupants.has(self):
		return true
	if forester_inside and forester_home != null and is_instance_valid(forester_home) \
			and forester_home.occupants.has(self):
		return true
	return train_target != null and is_instance_valid(train_target) \
		and train_target.holds_trainee(self)


func reset_after_orphaned() -> void:
	# The stale "inside" flags first: _interrupt_tasks would otherwise try to step
	# out of a building that no longer holds this brave.
	workshop_inside = false
	forester_inside = false
	_interrupt_tasks()
	super.reset_after_orphaned()


## Releases all claims, drops carried wood as a pile and leaves the job.
## Called before any new order and on death.
func _interrupt_tasks() -> void:
	# Housed inside a workshop / forester (removed from the world): step back out
	# at the door BEFORE the slot is released. Without this the brave lost its
	# building but stayed out of the world — never ticked, never drawn, never
	# attackable, yet alive in tribe.units: the tribe could not be defeated and its
	# reincarnation circle never sank (user report 2026-11-23: "an invisible brave
	# that turned up after loading"). The training queue had this safety net since
	# the vanished-trainee fix (TrainingBuilding.remove_trainee).
	if forester_inside and forester_home != null and is_instance_valid(forester_home):
		forester_home._return_to_world(self)
	if workshop_inside and job != null and is_instance_valid(job) and job is Workshop:
		(job as Workshop)._return_to_world(self)
	if task_cell.x >= 0 and job != null and is_instance_valid(job):
		job.release_flatten_cell(task_cell)
	if tree_manager != null and _tree_valid(task_tree):
		tree_manager.release_claim(task_tree, self)
	if job != null and is_instance_valid(job):
		job.leave(self)
	if train_target != null and is_instance_valid(train_target):
		train_target.remove_trainee(self)
	if forester_home != null and is_instance_valid(forester_home):
		forester_home.release_worker(self)
	if job != null and is_instance_valid(job) and job is Workshop:
		(job as Workshop).release_worker(self)
	workshop_inside = false
	job = null
	_board_mill = null
	_board_goal = Vector3.INF
	_board_depot = null
	task = Task.NONE
	task_cell = Vector2i(-1, -1)
	task_tree = null
	task_pile = null
	_pickup_spot = Vector3.INF
	target_building = null
	# One-order principle for the standing area harvest (10e): clearing it here
	# means EVERY other order (move, build, train, pray, ...) cancels it, and the
	# AI's crew bookkeeping sees the brave leave the crew for free.
	chop_area = Rect2()
	_defer_grove_paths = false
	chop_area_poly = PackedVector2Array()
	_area_retry = 0.0
	_area_retries = 0
	route_end_action = Callable()   # a fresh task cancels a queued follow-up order
	clear_order_queue()   # ... and the Shift queue (not when the task just ran out, _stop_all)
	_order_tree = null
	train_target = null
	train_slot_pos = Vector3.INF
	train_reached_slot = false
	forester_home = null
	forester_inside = false
	_plant_target = Vector3.INF
	hop_visual = false
	_loose_return_pos = Vector3.INF
	_loose_deliver_building = null
	_haul_source = null
	_haul_target = null
	_golem_source = null
	_golem_goal = Vector3.INF
	# Any other order cancels the supply job — the one-order principle, for free.
	_supply_target = null
	_supply_source = Callable()
	_retire_after_delivery = false
	carry_hold = false
	_carry_hold_timer = 0.0
	_carry_drop_goal = Vector3.INF
	_carry_drop_into = null
	_set_working(false)
	if carried_wood > 0 and wood_pile_manager != null:
		wood_pile_manager.deposit(position, carried_wood, carries_boards)
		carried_wood = 0
	# Starting a worker task cancels any pending MOVE intent: a brave recruited
	# mid-walk (or one that just finished a job and drops to IDLE through here)
	# must not keep a stale destination — it left a phantom route marker on the
	# finished worker even though nobody walks there (bug, purely visual).
	waypoint_queue.clear()
	_reset_seek()


## The current task is over (worked out, refused, dropped): back to IDLE. The Shift
## queue survives — its next entry is exactly what comes now (Unit.tick fires it).
func _stop_all() -> void:
	_keep_order_queue = true
	_interrupt_tasks()
	_keep_order_queue = false
	_clear_path()
	_set_state(State.IDLE)


# --- Helpers ---------------------------------------------------------------------

## Fully untyped parameter on purpose: the referenced tree may already be
## freed, and passing a freed instance to ANY typed parameter (even `Object`)
## raises a script error.
func _tree_valid(tree) -> bool:
	return tree != null and is_instance_valid(tree) and not tree.felled_flag


func _cell_world(c: Vector2i) -> Vector3:
	var wx: float = (float(c.x) + 0.5) * TerrainData.CELL_SIZE
	var wz: float = (float(c.y) + 0.5) * TerrainData.CELL_SIZE
	var wy: float = terrain_data.get_height(wx, wz) if terrain_data != null else 0.0
	return Vector3(wx, wy, wz)


func _reset_seek() -> void:
	_seek_goal = Vector3.INF
	_clear_path()


## Walks toward target_pos until within arrive_range (XZ). Returns true once
## in range. Footprint cells are nav-solid, so when the nav path ends close to
## the goal (or allow_direct is set) the last stretch is walked directly.
func _seek(target_pos: Vector3, arrive_range: float, delta: float,
		allow_direct: bool = false) -> bool:
	var flat: Vector2 = Vector2(position.x, position.z)
	var flat_target: Vector2 = Vector2(target_pos.x, target_pos.z)
	var dist: float = flat.distance_to(flat_target)
	if dist <= arrive_range:
		if _has_path():
			_clear_path()
		return true
	if _working:
		_set_working(false)
		hop_visual = false
	if not _has_path() or _seek_goal.distance_to(target_pos) > 0.5:
		_seek_goal = target_pos
		if not _plan_path_to(target_pos):
			if allow_direct and _on_job_plot(position) and _on_job_plot(target_pos):
				# Both ends on the site's own plot (open while it is graded): a
				# pocket of half-graded ground is no reason to give up — the
				# worker walks straight across, as over the solid plot before.
				_path = PackedVector3Array([target_pos])
				_path_index = 0
				return false
			_on_seek_failed()
			return false
	if _advance_path(delta):
		# Path exhausted but still out of range: walk straight if close enough
		# (target sits on nav-solid footprint cells), otherwise give up.
		dist = Vector2(position.x, position.z).distance_to(flat_target)
		if dist <= arrive_range:
			return true
		if allow_direct or dist <= DIRECT_WALK_RANGE:
			_path = PackedVector3Array([target_pos])
			_path_index = 0
		else:
			_on_seek_failed()
	return false


## Walks to `task_tree` until it can be cut. To a thorn bush by way of a spot on this side of
## its hedge (TreeManager.approach), kept until that spot is closed.
func _seek_tree(delta: float, allow_direct: bool = false) -> bool:
	var reach: float = CHOP_RANGE + task_tree.reach_extra()
	if task_tree.blocked_cells() == 0 or tree_manager == null or nav_grid == null \
			or _flat_dist(position, task_tree.position) <= reach:
		return _seek(task_tree.position, reach, delta, allow_direct)
	if _bush_id != task_tree.get_instance_id() or _bush_spot == Vector3.INF \
			or not nav_grid.is_cell_walkable(nav_grid.world_to_cell(_bush_spot)):
		_bush_id = task_tree.get_instance_id()
		_bush_spot = tree_manager.approach(task_tree, position)
	if _bush_spot == Vector3.INF:
		if has_chop_area() and _area_retry_hold():
			tree_manager.release_claim(task_tree, self)   # look again in a moment
			task_tree = null
		else:
			_on_seek_failed()
		return false
	_seek(_bush_spot, 0.2, delta, allow_direct)
	return false


var _bush_id: int = 0
var _bush_spot: Vector3 = Vector3.INF


## True when `pos` lies on the job site's plot or the path to its door
## (Building.work_rect), or right at their edge.
func _on_job_plot(pos: Vector3) -> bool:
	if job == null or not is_instance_valid(job) or nav_grid == null:
		return false
	return job.work_rect().grow(1).has_point(nav_grid.world_to_cell(pos))


## Unreachable goal: give up the current sub-task (job workers pick a new
## task, everything else stops). Consecutive failures escalate the retry
## delay (each failing A* explores the whole reachable component — multi-ms
## on big maps) and finally make the worker quit the job entirely; the
## periodic worker recruiting re-drafts it if the site frees up again.
func _on_seek_failed() -> void:
	if state == State.BUILD and job != null and is_instance_valid(job):
		if task_cell.x >= 0:
			job.release_flatten_cell(task_cell)
		if tree_manager != null and _tree_valid(task_tree):
			tree_manager.release_claim(task_tree, self)
		task_tree = null
		task_pile = null
		_seek_fail_streak += 1
		if _seek_fail_streak >= SEEK_FAIL_QUIT_STREAK:
			_seek_fail_streak = 0
			_stop_all()
			_escape_if_trapped()
			return
		_end_subtask(minf(TASK_RETRY * pow(2.0, float(_seek_fail_streak - 1)),
			TASK_RETRY_MAX))
	else:
		_stop_all()
		_escape_if_trapped()


## Last resort for a brave that gave up its job while standing on ground it
## cannot path out of (10i, F5): a grading trench around a freshly levelled
## footprint, a plot that went solid under it, terrain a spell tore away. It gets
## snapped onto the nearest walkable cell — the pattern Unit._end_roll uses.
##
## ORDER MATTERS: this runs only AFTER _stop_all(). Graders stand on the solid
## footprint of their own site on purpose (see Building.worker_can_reach), so
## snapping before the job is released would rip legitimate workers off their
## cell. Once the job is gone, standing there is no longer legitimate.
func _escape_if_trapped() -> void:
	if nav_grid == null or state == State.DEAD:
		return
	var cell: Vector2i = nav_grid.world_to_cell(position)
	if nav_grid.is_cell_walkable(cell):
		return
	var near: Vector2i = nav_grid.nearest_walkable_cell(cell)
	if near.x < 0:
		return
	var w: Vector3 = nav_grid.cell_to_world(near)
	position.x = w.x
	position.z = w.z
	_snap_to_ground()


func _set_working(working: bool) -> void:
	if _working == working:
		return
	_working = working
	_update_animation()
	_update_chop_loop()


## Continuous wood-chop sound: a positional loop that follows the brave while it
## actively hacks a tree (any chop sub-task). Uses its OWN key `wood_chop_loop`
## (falls back to repeating wood_chop.ogg until a dedicated loop asset exists),
## kept separate from the per-harvest one-shot `wood_chop` played on each felled
## piece — so the ongoing work and the actual hit can sound different.
func _update_chop_loop() -> void:
	var chopping: bool = _working and task == Task.CHOP
	if chopping == _chop_loop_on:
		return
	_chop_loop_on = chopping
	if not _audio_checked:
		_audio_checked = true
		if is_inside_tree():
			_audio_node = get_node_or_null("/root/AudioManager")
	if _audio_node == null:
		return
	if chopping:
		_audio_node.start_loop(&"wood_chop_loop", self)
	else:
		_audio_node.stop_loop(&"wood_chop_loop", self)


func _face_toward(target_pos: Vector3) -> void:
	var dir: Vector3 = Vector3(target_pos.x - position.x, 0.0, target_pos.z - position.z)
	if dir.length_squared() > 0.000001:
		facing = dir.normalized()


## Sub-state animations: chopping/building use the attack frames, flattening
## uses the hop-driven jump frames (arms up in the air, down on landing),
## walking phases use walk.
func _anim_base() -> StringName:
	match state:
		State.BUILD:
			if _working and task == Task.FLATTEN:
				return &"jump"
			if _working:
				return &"attack"
			return _carry_or(&"walk" if _has_path() else &"idle")
		State.GATHER:
			if _working:
				return &"attack"
			return _carry_or(&"walk" if _has_path() else &"idle")
		State.FORESTER:
			if _forester_phase == ForesterPhase.KNEEL:
				return &"attack"   # kneel/plant placeholder (crouch action)
			return &"walk" if _has_path() else &"idle"
		State.HUNT:
			if hunt_prey:
				return &"carry_meat_walk" if _hunt_walking or _has_path() else &"carry_meat"
			return super._anim_base()
		State.TRAIN:
			# Walking to the camp's queue slot; only the WAIT in the slot stands
			# still. train_reached_slot is exactly what _tick_train computes each
			# tick, so a reassigned slot makes the brave walk again on its own.
			# Without this branch TRAIN fell through to the default and rendered
			# idle while moving (phase 10i, F8).
			return &"idle" if train_reached_slot else &"walk"
		_:
			return super._anim_base()


## Swaps a walk/idle base for its wood-carrying variant when the brave is
## carrying wood (a distinct sprite; can stand or walk while carrying).
func _carry_or(base: StringName) -> StringName:
	if carried_wood <= 0:
		return base
	if carries_boards:
		return &"carry_boards_walk" if base == &"walk" else &"carry_boards"
	return &"carry_walk" if base == &"walk" else &"carry"


## Whether this brave chains on to the next AREA source (tree, else lying wood)
## to fill its load: the standing area order (10e) and a supply job (10g). Since
## 2026-12-20 every gatherer fills CARRY_CAPACITY; this flag only picks the source
## chain (the single-tree order tops up from the neighbouring tree, job workers via
## _top_up_for_job).
func _fills_full_load() -> bool:
	return has_chop_area() or has_supply_job()


## Carry-and-hold tick (10h): the brave holds its load until a drop order arrives.
##
## With a destination it walks there and puts the wood down — on an own building's
## delivery point that means the building absorbs it, exactly like a worker delivery.
## Without one, BRAVE_CARRY_HOLD_TIMEOUT seconds later it drops the load where it
## stands, so a forgotten carrier never walks around with wood forever.
func _tick_carry_hold(delta: float) -> void:
	if carried_wood <= 0:
		carry_hold = false
		_stop_all()
		return
	if _carry_drop_goal != Vector3.INF:
		if not _seek(_carry_drop_goal, DELIVER_RANGE, delta, true):
			return
		_drop_held_wood()
		return
	_carry_hold_timer += delta
	if _carry_hold_timer >= Balance.BRAVE_CARRY_HOLD_TIMEOUT:
		_drop_held_wood()


## Puts the held load down at the current position and ends the hold.
func _drop_held_wood() -> void:
	# Into a rack first (that is what "tidy the wood away" means now), leftovers and
	# non-depot targets as a normal ground pile — which an own building absorbs.
	if is_instance_valid(_carry_drop_into) and _carry_drop_into is WoodDepot \
			and (_carry_drop_into as WoodDepot).is_usable():
		carried_wood -= (_carry_drop_into as WoodDepot).store_wood(carried_wood, carries_boards)
	if wood_pile_manager != null and carried_wood > 0:
		wood_pile_manager.deposit(position, carried_wood, carries_boards)
	carried_wood = 0
	_carry_drop_into = null
	carry_hold = false
	_carry_hold_timer = 0.0
	_carry_drop_goal = Vector3.INF
	_carry_drop_into = null
	_stop_all()


## Own building within DEPOT_PREFER_RADIUS with the biggest OPEN wood demand, or
## null when nothing in reach needs any (10h Teil 3).
##
## Before this the carrier took the NEAREST target, which is why huge piles sat at
## workshops while huts waited to upgrade (user report). Ties go to the nearer one, so
## a village of equally hungry huts still gets short walks.
##
## Cost: one pass over tribe.buildings per DELIVERY TRIP (a trip is many seconds) —
## the same loop _nearest_own_building already does — plus one cheap pile query per
## workshop candidate. Deliberately NOT Workshop.stock_wood(), which is
## O(piles x buildings) because of its peer-reservation check.
func _neediest_target_in_reach() -> Building:
	if tribe == null:
		return null
	var best: Building = null
	var best_need: int = 0
	var best_dist: float = INF
	for building in tribe.buildings:
		if not is_instance_valid(building) or building.health <= 0:
			continue
		var drop: Vector3 = building.delivery_point()
		var d: float = _flat_dist(position, drop)
		if d > DEPOT_PREFER_RADIUS:
			continue
		var need: int = _delivery_demand(building)
		if need <= 0:
			continue
		if need < best_need or (need == best_need and d >= best_dist):
			continue
		if nav_grid != null and not nav_grid.same_island(position, drop):
			continue
		best = building
		best_need = need
		best_dist = d
	return best


## Wood `building` still openly needs. 0 = it wants nothing right now, so the carrier
## looks elsewhere — a workshop with a full product's worth of stock is NOT a
## consumer, which is exactly the "piles rot at the workshop" case.
func _delivery_demand(building: Building) -> int:
	if building.demolishing:
		return 0
	# The load only serves a building of its own material (Paket 2); a rack takes both.
	if not (building is WoodDepot) and building.builds_with_boards() != carries_boards:
		return 0
	if carries_boards and building is Workshop:
		return 0
	if building.under_construction:
		return maxi(0, building.wood_needed_total() - building.wood_incoming())
	if building.upgrading:
		return maxi(0, building.upgrade_wood_missing())
	if building.health < building.max_health:
		return maxi(0, building.repair_wood_missing())
	if building is Workshop:
		if wood_pile_manager == null:
			return 0
		var have: int = wood_pile_manager.wood_in_radius(
			building.delivery_point(), Building.ABSORB_RADIUS)
		return maxi(0, (building as Workshop).stock_target() - have)
	if building is WoodDepot:
		# A rack is a BUFFER, not a consumer: it competes only up to one upgrade's
		# worth, so a hut that actually wants to grow always outranks it.
		return mini((building as WoodDepot).storage_left(), Balance.AI_HUT_RACK_STOCK)
	return 0
