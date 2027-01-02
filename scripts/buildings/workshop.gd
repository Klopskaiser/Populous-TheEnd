class_name Workshop extends Building

## Werkstatt (phase 7f): continuously manufactures siege engines.
##
## Combination workshop since 2026-12-11 (user spec): this shop builds
## catapults AND fire rams, the airship wharf airships AND flaks
## (product_kinds()). The tribe's production switches (Tribe.produces) pick
## which kinds are built; with both on they alternate, a kind at its tribe cap
## is skipped (pick_product). The product is chosen before the stock is fetched
## and kept until it is finished.
##
## Worker model = the FORESTER's (user feedback), without mana upkeep: up to
## WORKER_SLOTS braves hold a slot (Brave.order_workshop -> reserve_slot),
## walk in and are HOUSED inside (removed from the world, still population).
## They work INSIDE the building; they only step out to fetch stock wood
## (dispatched via the construction-wood pipeline: chop/pickup/deliver to the
## entrance) and walk back in. The sidebar panel ejects them per slot —
## nobody joins without an explicit order (construction workers are released
## when the building finishes; they never become production workers).
##
## Production of ONE catapult: needs >= 1 housed worker; every housed worker
## contributes worker-seconds (WORK_PER_CATAPULT per catapult: 3 workers
## ~30 s, 1 worker ~90 s). Starting consumes CATAPULT_WOOD from the piles at
## the entrance (the wood visibly vanishes — no refund, ever). Production
## only starts while: not paused, the exit is clear (no finished catapult
## waiting at the entrance) and the tribe owns fewer catapults than its
## per-tribe cap (Tribe.max_catapults; every own engine counts, manned or
## not). Aborts (building disabled/destroyed, all slots emptied) lose the
## progress AND the consumed wood.
##
## While NOT producing, the workers keep the entrance stock topped up to
## stock_target() — enough wood for exactly ONE product (a siege engine's
## worth); with no reachable wood the fetch stalls for WOOD_RECHECK_INTERVAL
## (base Building wood_stalled mechanism).
##
## Wood ownership (user rule): entrance piles belong to the NEAREST workshop.
## Another workshop may only absorb them while the owner is UNOCCUPIED — an
## occupied workshop's stock is protected, so two adjacent workshops no longer
## drain each other (stock_wood / the production take skip reserved piles).
##
## The finished catapult appears at the entrance; up to AUTO_CREW braves
## idling nearby board it automatically. The recruiting REPEATS every
## AUTO_CREW_RETRY seconds while the vehicle waits unmanned at the exit (until
## 2026-09-06 it was a single shot at spawn time, which missed every brave that
## was busy or walking to its idle group at that exact instant — user report).
## Nobody near for good means it stays, blocking the next production until
## manned and moved off.

const WOOD_COST: int = Balance.WORKSHOP_WOOD_COST
## Twice the hut's area (hut 4x4): authored 8 wide x 4 deep, entrance south.
## BuildingManager swaps the footprint for east/west orientations.
const FOOTPRINT: Vector2i = Balance.WORKSHOP_FOOTPRINT
const MAX_HEALTH: int = Balance.WORKSHOP_HP
## Worker slots (housed inside; production needs >= 1).
const WORKER_SLOTS: int = 3
## Worker-seconds per catapult: 3 workers -> 20 s build time.
const WORK_PER_CATAPULT: float = Balance.WORKSHOP_WORK_PER_CATAPULT
## Wood consumed per catapult (taken from the entrance piles at start).
const CATAPULT_WOOD: int = Balance.WORKSHOP_CATAPULT_WOOD
## A finished engine within this range of the entrance blocks the exit.
const EXIT_CLEAR_RADIUS: float = 3.0
## Auto-manning: this many IDLE braves within AUTO_CREW_RADIUS board the
## fresh catapult; re-scanned every AUTO_CREW_RETRY seconds while it waits at
## the exit under-crewed and not yet dispatched (see class doc).
const AUTO_CREW: int = 2
const AUTO_CREW_RADIUS: float = 12.0
const AUTO_CREW_RETRY: float = 1.0
## A dispatched vehicle found standing idle on the pad again is re-sent after this
## many seconds; the free dispatch spot is searched in this many rings.
const REDISPATCH_INTERVAL: float = 1.0
const DISPATCH_SEARCH_RINGS: int = 4

const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const FIRE_RAM_SCENE: PackedScene = preload("res://scenes/units/fire_ram.tscn")
const AIRSHIP_SCENE: PackedScene = preload("res://scenes/units/airship.tscn")
const FLAK_SCENE: PackedScene = preload("res://scenes/units/crossbow_flak.tscn")
const TANK_CROSSBOW_SCENE: PackedScene = preload("res://scenes/units/steam_tank_crossbow.tscn")
const TANK_CANNON_SCENE: PackedScene = preload("res://scenes/units/steam_tank_cannon.tscn")

const C_WALL: Color = Color(0.45, 0.33, 0.2)
const C_ROOF: Color = Color(0.32, 0.22, 0.12)
const C_METAL: Color = Color(0.5, 0.5, 0.53)
const C_WOOD_ARM: Color = Color(0.5, 0.36, 0.2)

## Braves holding a worker slot (housed inside, walking in/out or fetching).
var occupants: Array[Brave] = []
## True while a catapult is being built (its 5 wood are already consumed).
var production_active: bool = false
## Worker-seconds contributed to the current catapult.
var work_done: float = 0.0
## The finished engine still standing at the entrance (untyped: may be freed).
var pending_engine = null
## True once the fresh engine was ordered off the entrance pad (so it is not
## re-ordered every tick).
var _engine_dispatched: bool = false
## Countdown to the next auto-crew re-scan for the pending engine.
var _auto_crew_timer: float = 0.0
## Countdown before a dispatched-but-idle pending engine is sent off again.
var _redispatch_timer: float = 0.0
## The vehicle kind being stocked for / built (unit_kind(); &"" = not chosen).
var current_product: StringName = &""
## The kind finished last (alternation).
var last_product: StringName = &""


func _init() -> void:
	wood_cost = WOOD_COST
	footprint = FOOTPRINT
	max_health = MAX_HEALTH
	health = MAX_HEALTH


func display_name() -> String:
	return "Werkstatt"


func housing_capacity() -> int:
	return 0


## Hover crew pips: the worker slots (occupants holding a slot). Inherited by
## the fire-ram workshop and airship wharf via worker_slots().
func crew_display_capacity() -> int:
	return worker_slots()


func crew_display_filled() -> int:
	_prune_occupants()
	return occupants.size()


# --- Product hooks ---------------------------------------------------------------------
# GDScript cannot override constants, so the production loop reads these
# virtual getters. The product kind comes from product_kinds()/pick_product().

## Vehicle kinds (unit_kind()) this shop builds, in alternation order.
func product_kinds() -> Array[StringName]:
	var out: Array[StringName] = [&"siege", &"fireram"]
	if tribe != null and not tribe.locked_vehicles.is_empty():
		out.assign(out.filter(func(k: StringName) -> bool: return k not in tribe.locked_vehicles))
	return out


static func scene_for_kind(kind: StringName) -> PackedScene:
	match kind:
		&"fireram": return FIRE_RAM_SCENE
		&"airship": return AIRSHIP_SCENE
		&"flak": return FLAK_SCENE
		&"steam_tank_crossbow": return TANK_CROSSBOW_SCENE
		&"steam_tank_cannon": return TANK_CANNON_SCENE
	return SIEGE_SCENE


static func wood_for_kind(kind: StringName) -> int:
	match kind:
		&"fireram": return Balance.FIRERAM_WOOD
		&"airship": return Balance.WHARF_AIRSHIP_WOOD
		&"flak": return Balance.FLAK_WOOD
		# Boards (SteamFactory.stock_uses_boards).
		&"steam_tank_crossbow": return Balance.STEAM_TANK_CROSSBOW_BOARDS
		&"steam_tank_cannon": return Balance.STEAM_TANK_CANNON_BOARDS
	return CATAPULT_WOOD


static func work_for_kind(kind: StringName) -> float:
	match kind:
		&"fireram": return Balance.FIRERAM_WORK_PER_RAM
		&"airship": return Balance.WHARF_WORK_PER_AIRSHIP
		&"flak": return Balance.WHARF_WORK_PER_FLAK
		&"steam_tank_crossbow":
			return Balance.STEAM_TANK_CROSSBOW_BOARDS * Balance.STEAM_WORK_PER_BOARD
		&"steam_tank_cannon":
			return Balance.STEAM_TANK_CANNON_BOARDS * Balance.STEAM_WORK_PER_BOARD
	return WORK_PER_CATAPULT


## German plural for the info line / tooltips.
static func kind_label(kind: StringName) -> String:
	match kind:
		&"siege": return "Katapulte"
		&"fireram": return "Feuerrammen"
		&"airship": return "Luftschiffe"
		&"flak": return "Bolzenwerfer Ausf. A"
		&"steam_tank_crossbow": return "Bolzenwerfer Ausf. B"
		&"steam_tank_cannon": return "Dampfpanzer"
	return String(kind)


## The kind currently stocked for / built (the first kind until one is chosen).
func product_kind() -> StringName:
	return current_product if current_product != &"" else product_kinds()[0]


## A kind may be started: its switch is on and the tribe is below its cap.
func kind_open(kind: StringName) -> bool:
	return tribe != null and tribe.produces(kind) \
		and tribe.owned_vehicle_count(kind) < tribe.vehicle_cap(kind)


## The next product: the open kinds in turn after the last one finished;
## nothing open -> the current choice stays (its stock is kept, production waits
## via product_cap_reached).
func pick_product() -> StringName:
	var kinds: Array[StringName] = product_kinds()
	var start: int = kinds.find(last_product)
	for step in range(1, kinds.size() + 1):
		var k: StringName = kinds[(start + step) % kinds.size()]
		if kind_open(k):
			return k
	return product_kind()


func product_scene() -> PackedScene:
	return scene_for_kind(product_kind())


func product_wood() -> int:
	return wood_for_kind(product_kind())


func work_per_product() -> float:
	return work_for_kind(product_kind())


func worker_slots() -> int:
	return WORKER_SLOTS


## Who may take a worker slot: braves (the wharf: technicians only).
func accepts_worker(brave: Brave) -> bool:
	return brave != null and brave.unit_kind() == &"brave"


## Stock the workers keep bunkered at the entrance while idle: exactly one
## product's worth of wood (user spec — "enough for one siege engine"). It is
## consumed the moment production starts and then re-stocked.
func stock_target() -> int:
	return product_wood()


## True while none of this shop's kinds may be built: every one is switched
## off or at its tribe cap (production pauses until that changes).
func product_cap_reached() -> bool:
	return not kind_open(product_kind())


# --- Worker slots (forester pattern, no mana upkeep) --------------------------------

func has_free_slot() -> bool:
	_prune_occupants()
	return is_usable() and occupants.size() < worker_slots()


## A free slot this brave may take (accepts_worker).
func has_free_slot_for(brave: Brave) -> bool:
	return accepts_worker(brave) and has_free_slot()


## Housed crew are storm occupants (thrown out when the storm begins).
func has_occupants() -> bool:
	_prune_occupants()
	return not occupants.is_empty()


## Reserves a slot for a brave heading here (called from Brave.order_workshop).
func reserve_slot(brave: Brave) -> bool:
	_prune_occupants()
	if not is_usable() or occupants.size() >= worker_slots():
		return false
	if not accepts_worker(brave):
		return false
	if not (brave in occupants):
		occupants.append(brave)
	return true


## The brave reached the entrance: house it (removed from the world, still
## population). If the workshop turned unusable meanwhile, release the slot.
func admit_worker(brave: Brave) -> void:
	if not (brave in occupants):
		return
	if not is_usable():
		occupants.erase(brave)
		brave.leave_workshop()
		return
	if unit_manager != null:
		unit_manager.remove_from_world(brave)
	brave.workshop_inside = true
	brave.enter_workshop()


## Frees a slot when the brave leaves on its own (new order / death). Called
## from Brave._interrupt_tasks while its job still points here.
func release_worker(brave: Brave) -> void:
	occupants.erase(brave)


## UI eject: sends the slot-`index` worker back into the world and frees it.
func eject_worker(index: int) -> void:
	_prune_occupants()
	if index < 0 or index >= occupants.size():
		return
	var brave: Brave = occupants[index]
	occupants.remove_at(index)
	if brave.workshop_inside:
		_return_to_world(brave)
	if is_instance_valid(brave):
		brave.leave_workshop()


func _prune_occupants() -> void:
	var kept: Array[Brave] = []
	for b in occupants:
		if is_instance_valid(b) and b.state != Unit.State.DEAD and b.job == self:
			kept.append(b)
	occupants = kept


## Housed workers currently inside (the ones contributing worker-seconds).
func inside_count() -> int:
	var count: int = 0
	for b in occupants:
		if is_instance_valid(b) and b.workshop_inside:
			count += 1
	return count


## Re-registers a housed brave at a walkable edge cell (dispatch / eject /
## destruction).
func _return_to_world(brave: Brave) -> void:
	if unit_manager == null:
		return
	unit_manager.register(brave)
	brave.position = edge_spawn_position()
	brave._sync_soa_pos()
	brave.workshop_inside = false


## Sends a housed worker out to fetch stock wood (it re-enters on its own
## once the stock is full or nothing is reachable).
func _dispatch_fetch(brave: Brave) -> void:
	_return_to_world(brave)
	brave.begin_workshop_fetch()


# --- Stock (piles at the entrance) --------------------------------------------------

## Wood lying in piles near the entrance — the visible stock. Nothing is
## absorbed into a buffer; the piles stay on the ground until production
## consumes them. Piles reserved by an occupied neighbour workshop do NOT count
## (they are that workshop's protected stock — user anti-theft rule).
func stock_wood() -> int:
	var total: int = 0
	var boards: bool = stock_uses_boards()
	for pile in _available_stock_piles():
		total += pile.count_of(boards)
	return total


## The stock material: wood, or boards for a board building (the Dampfmaschinenhalle,
## Paket 3) — its workers fetch boards (Brave._job_uses_boards) and production takes them.
func stock_uses_boards() -> bool:
	return builds_with_boards()


## Entrance-radius piles this workshop may actually use: skips those owned by
## another OCCUPIED workshop (see pile_reserved_by_peer).
func _available_stock_piles() -> Array:
	var out: Array = []
	if wood_pile_manager == null:
		return out
	for pile in wood_pile_manager.piles_in_radius(delivery_point(), ABSORB_RADIUS):
		if pile.count_of(stock_uses_boards()) > 0 and not pile_reserved_by_peer(pile):
			out.append(pile)
	return out


## Only protect the material the occupied neighbour actually uses. At equal
## distances the lower plot coordinate wins, so both shops cannot veto a pile.
func pile_reserved_by_peer(pile: WoodPile) -> bool:
	if unit_manager == null or unit_manager.building_manager == null:
		return false
	var flat: Vector2 = Vector2(pile.position.x, pile.position.z)
	var my_d: float = Vector2(delivery_point().x, delivery_point().z).distance_to(flat)
	for b in unit_manager.building_manager.buildings:
		if b == self or not (b is Workshop) or not is_instance_valid(b):
			continue
		var ws: Workshop = b as Workshop
		var d: float = Vector2(ws.delivery_point().x, ws.delivery_point().z).distance_to(flat)
		if d > ABSORB_RADIUS or d > my_d or (d == my_d and ws.cell > cell):
			continue
		if ws.stock_uses_boards() == stock_uses_boards() and ws.has_occupants():
			return true
	return false


## True while the workers should fetch more stock wood (counting what they
## already carry / have claimed on trees). Target = one product's worth.
func wants_more_stock_wood() -> bool:
	return stock_wood_missing() > 0


## Stock wood still missing after what the workers already carry / have claimed on
## trees (0 = stocked). Supply carriers (Brave.order_supply_wood) subtract their own
## loads from it — they are not occupants, so this does not count them.
func stock_wood_missing() -> int:
	if not is_usable():
		return 0
	var incoming: int = 0
	for b in occupants:
		if is_instance_valid(b):
			incoming += b.carried_of(stock_uses_boards()) + b.claimed_tree_yield()
	return maxi(0, stock_target() - stock_wood() - incoming)


## Whether a worker standing OUTSIDE should go fetch stock wood (Brave.
## _choose_workshop_task) rather than walk back in: the workshop fetches only
## between products (the Sägewerk overrides this and fetches while sawing).
func wants_outside_fetch() -> bool:
	return not production_active and wants_more_stock_wood()


# --- Production ----------------------------------------------------------------------

## Whether a new catapult could START right now (housed workers are checked
## separately in the tick).
func can_start_production() -> bool:
	return is_usable() and not paused and not exit_blocked() \
		and not product_cap_reached() \
		and stock_wood() >= product_wood()


func _tick_active(delta: float) -> void:
	_prune_occupants()
	_maybe_dispatch_engine(delta)
	_tick_auto_crew(delta)
	# Wood-stall re-check (mirrors the construction sites).
	if wood_stalled:
		_wood_recheck_timer -= delta
		if _wood_recheck_timer <= 0.0:
			wood_stalled = false
	# Abort rule: a running production with EVERY slot emptied loses the
	# progress and the already-consumed wood (spec: no refunds on aborts).
	if production_active and occupants.is_empty():
		production_active = false
		work_done = 0.0
	var inside: int = inside_count()
	if production_active:
		# Housed workers hammer worker-seconds into the current vehicle.
		if inside > 0:
			# The harpy's tribe works twice as fast (10n, Building.work_speed).
			work_done += float(inside) * delta * work_speed()
			if work_done >= work_per_product():
				_finish_catapult()
		return
	# Not producing: choose the next product (switches, caps, alternation),
	# top the entrance stock up for it (spec: fetch all the wood BEFORE starting
	# to work), then start it.
	current_product = pick_product()
	if wants_more_stock_wood() and not wood_stalled:
		for b in occupants:
			if is_instance_valid(b) and b.workshop_inside:
				_dispatch_fetch(b)
		return
	if inside >= 1 and can_start_production():
		if wood_pile_manager == null:
			return
		# Drain only OUR (non-reserved) entrance piles, so we never consume a
		# neighbour workshop's protected stock.
		var need: int = product_wood()
		var taken: int = 0
		for pile in _available_stock_piles():
			if taken >= need:
				break
			taken += wood_pile_manager.take_from_pile(pile, need - taken,
				stock_uses_boards())
		if taken < need:
			# Race lost (someone absorbed the piles): put the rest back.
			if taken > 0:
				wood_pile_manager.deposit(delivery_point(), taken, stock_uses_boards())
			return
		production_active = true
		work_done = 0.0


## Work effects: while a vehicle is being built and at least one worker is inside
## hammering at it (not while they are out fetching wood).
func is_working() -> bool:
	return production_active and inside_count() > 0


## Rolls the finished vehicle out of the entrance and auto-mans it with up
## to AUTO_CREW idle braves nearby (first scan now, re-scans in _tick_auto_crew).
func _finish_catapult() -> void:
	production_active = false
	work_done = 0.0
	last_product = product_kind()
	if unit_manager == null:
		return
	var engine: Unit = unit_manager.spawn_unit(
		product_scene(), tribe_id, edge_spawn_position())
	if engine == null:
		return
	pending_engine = engine
	_engine_dispatched = false
	_auto_crew_timer = AUTO_CREW_RETRY
	_recruit_auto_crew()


## Re-scans for idle braves while the fresh vehicle still waits at the exit
## under-crewed and has not been sent off yet (see class doc). Stops on its own:
## exit_blocked() / _maybe_dispatch_engine drop pending_engine once it leaves.
func _tick_auto_crew(delta: float) -> void:
	var e = pending_engine
	if e == null or not is_instance_valid(e) or e.state == Unit.State.DEAD \
			or _engine_dispatched:
		return
	_auto_crew_timer -= delta
	if _auto_crew_timer > 0.0:
		return
	_auto_crew_timer = AUTO_CREW_RETRY
	_recruit_auto_crew()


## Orders idle own braves within AUTO_CREW_RADIUS of the entrance onto the
## pending engine until AUTO_CREW are registered as crew (boarded or inbound).
## Braves only — the military auto-recrew (CrewedVehicle._tick_auto_recrew) is a
## separate, tribe-wide rule; this is the workshop handing its product over.
func _recruit_auto_crew() -> void:
	var engine = pending_engine
	if engine == null or not is_instance_valid(engine) or unit_manager == null:
		return
	var crewed: int = engine.crew_count()
	if crewed >= AUTO_CREW:
		return
	for u in unit_manager.get_units_in_radius(entrance_world(), AUTO_CREW_RADIUS):
		if crewed >= AUTO_CREW:
			break
		if u.tribe_id != tribe_id or u.state != Unit.State.IDLE:
			continue
		if not (u is Brave) or u.siege_engine != null or not u.can_take_orders():
			continue
		u.order_crew(engine)
		if u.siege_engine == engine:
			crewed += 1


## Once a crew has boarded the fresh catapult, drive it off the entrance pad
## to the delivery/rally point (user request) so the next one can be built.
## Nobody aboard yet → it stays put (and keeps blocking).
##
## Bugfix 2026-12-10 (user report: cap raised, nothing produced until a vehicle
## died): the fixed dispatch point was often taken by the PREVIOUS vehicle still
## parked there, and a move onto an occupied goal ends at once
## (CrewedVehicle.blocked_goal_reached) — the fresh vehicle never left the pad and
## exit_blocked() held production for good. The target is now a FREE spot near
## the dispatch point, and a dispatched vehicle that stands idle on the pad again
## is re-sent after REDISPATCH_INTERVAL.
func _maybe_dispatch_engine(delta: float) -> void:
	var e = pending_engine
	if e == null or not is_instance_valid(e) or e.state == Unit.State.DEAD:
		pending_engine = null
		_engine_dispatched = false
		return
	if _engine_dispatched:
		if e.state != Unit.State.IDLE:
			_redispatch_timer = REDISPATCH_INTERVAL
			return
		_redispatch_timer -= delta
		if _redispatch_timer > 0.0:
			return
		_engine_dispatched = false   # idle on the pad again: send it once more
	if e.boarded_count() >= e.min_move_crew:
		e.order_move(_free_dispatch_point(e))
		_engine_dispatched = true
		_redispatch_timer = REDISPATCH_INTERVAL


## _dispatch_point(), or — when another vehicle already stands there — the nearest
## free spot around it in rings of one vehicle separation: free of every other big
## body by their clearance, drivable for `engine` and off the entrance pad.
func _free_dispatch_point(engine: Unit) -> Vector3:
	var base: Vector3 = _dispatch_point()
	if _dispatch_spot_free(engine, base):
		return base
	var step: float = maxf(engine.vehicle_separation, 1.0)
	for ring in range(1, DISPATCH_SEARCH_RINGS + 1):
		var count: int = 8 * ring
		for k in range(count):
			var a: float = TAU * float(k) / float(count)
			var p: Vector3 = base + Vector3(cos(a), 0.0, sin(a)) * step * float(ring)
			if terrain_data != null:
				p.y = terrain_data.get_height(p.x, p.z)
			if _dispatch_spot_free(engine, p):
				return p
	return base


## True when `engine` could stop at `p` without another big body claiming it, on
## ground it can drive onto and clear of the entrance pad.
func _dispatch_spot_free(engine: Unit, p: Vector3) -> bool:
	var ent: Vector3 = entrance_world()
	if Vector2(p.x - ent.x, p.z - ent.z).length() <= EXIT_CLEAR_RADIUS + 0.5:
		return false
	if engine.has_method("_can_drive_onto") and not engine._can_drive_onto(p):
		return false
	if unit_manager == null:
		return true
	for other in unit_manager.vehicles:
		if other == engine or not is_instance_valid(other) \
				or other.state == Unit.State.DEAD or other.flies != engine.flies \
				or other.vehicle_separation <= 0.0:
			continue
		if Vector2(p.x - other.position.x, p.z - other.position.z).length() \
				< CrewedVehicle.clearance(engine, other) + 0.25:
			return false
	return true


## Where a freshly crewed catapult is sent: the rally point when the player set
## one clear of the entrance, otherwise a few metres out along the entrance
## normal (off the build pad).
func _dispatch_point() -> Vector3:
	var ent: Vector3 = entrance_world()
	if rally_point != Vector3.ZERO \
			and Vector2(rally_point.x - ent.x, rally_point.z - ent.z).length() \
				> EXIT_CLEAR_RADIUS + 0.5:
		return rally_point
	var c: Vector3 = center_world()
	var out: Vector3 = Vector3(ent.x - c.x, 0.0, ent.z - c.z)
	if out.length_squared() < 0.001:
		out = Vector3(0.0, 0.0, 1.0)
	out = out.normalized()
	var p: Vector3 = ent + out * (EXIT_CLEAR_RADIUS + 2.0)
	if nav_grid != null:
		var cell: Vector2i = nav_grid.nearest_walkable_cell(nav_grid.world_to_cell(p))
		if cell.x >= 0:
			return nav_grid.cell_to_world(cell)
	return p


## True while a finished catapult still stands at the entrance — no further
## production until it is manned and moved off.
func exit_blocked() -> bool:
	var e = pending_engine
	if e == null or not is_instance_valid(e) or e.state == Unit.State.DEAD:
		pending_engine = null
		return false
	if Vector2(e.position.x - entrance_world().x,
			e.position.z - entrance_world().z).length() > EXIT_CLEAR_RADIUS:
		pending_engine = null
		return false
	return true


func production_progress() -> float:
	if not is_usable() or not production_active:
		return -1.0
	return clampf(work_done / work_per_product(), 0.0, 1.0)


# --- Disable / destruction -----------------------------------------------------------

## The entrance piles are this workshop's catapult PRODUCTION stock — not repair
## wood. Only pull them into the repair buffer while a repair is actually staffed
## (assigned workers); a merely damaged workshop leaves its stock on the ground
## (it stays put even when the building is gone — only fire removes it).
func _absorbs_repair_wood() -> bool:
	if not workers.is_empty():
		return true
	# Dispatched crew also repair light damage. They hold production slots, so
	# they never appear in workers. While waiting for the repair wood they are
	# in Task.NONE; without absorption they wait at the door indefinitely.
	for b in occupants:
		if is_instance_valid(b) and b.job == self and not b.workshop_inside \
				and b.task in [Brave.Task.NONE, Brave.Task.REPAIR]:
			return true
	return false


## Damaged into stage >= 1: the running production is lost (no refund) and
## the workers are released (like the forester); re-staffing is manual.
func _on_disabled() -> void:
	production_active = false
	work_done = 0.0
	_release_all_occupants()


## Building assault (phase 7g): running production is lost and all housed crew
## is ejected. `killed` (ranged stage-1 fire / catapult hit) hurls them out
## with one brave life of damage (workers die in the tumble); the melee storm
## pushes them out alive.
func eject_occupants(killed: bool) -> void:
	production_active = false
	work_done = 0.0
	for b in occupants.duplicate():
		if not is_instance_valid(b):
			continue
		if b.workshop_inside:
			_return_to_world(b)
		b.leave_workshop()
		_eject_unit(b, killed)
	occupants.clear()


func destroy() -> void:
	# The material of a product in progress lies at the entrance again (new
	# buildings, user spec 2026-12-20: no stored wood or boards are lost).
	if production_active and returns_material_on_destroy() and wood_pile_manager != null \
			and product_wood() > 0:
		wood_pile_manager.deposit(delivery_point(), product_wood(), stock_uses_boards())
	production_active = false
	work_done = 0.0
	_release_all_occupants()
	super.destroy()


## Whether destroy() puts the material of the product in progress back on the
## ground. Off for the old workshops (their rule: lost with the building); the
## Sägewerk, Dampfmaschinenhalle and Tierzucht turn it on.
func returns_material_on_destroy() -> bool:
	return false


func _release_all_occupants() -> void:
	for b in occupants.duplicate():
		if not is_instance_valid(b):
			continue
		if b.workshop_inside:
			_return_to_world(b)
		b.leave_workshop()
	occupants.clear()


# --- Visuals (placeholder) -----------------------------------------------------------

## A long workshop hall: timber walls, a flat gabled roof across the long
## axis, a wide gate on the south side and a catapult arm sticking out of an
## open bay (so the building reads as "siege workshop"). Authored with the
## entrance facing south (+z), 8 wide x 4 deep.
func asset_kind() -> StringName:
	return &"workshop"


func _create_visuals() -> void:
	super._create_visuals()
	if _has_custom_model:
		return
	# Instance footprint, not the const — subclasses author other dimensions.
	var w: float = float(footprint.x)
	var d: float = float(footprint.y)

	var walls: MeshInstance3D = MeshInstance3D.new()
	var body: BoxMesh = BoxMesh.new()
	body.size = Vector3(w * 0.85, 1.8, d * 0.8)
	walls.mesh = body
	walls.material_override = _make_material(C_WALL)
	walls.position.y = 0.9
	_mesh_root.add_child(walls)

	var roof: MeshInstance3D = MeshInstance3D.new()
	var prism: PrismMesh = PrismMesh.new()
	prism.size = Vector3(w * 0.95, 1.0, d * 0.9)
	roof.mesh = prism
	roof.material_override = _make_material(C_ROOF)
	roof.position.y = 2.3
	_mesh_root.add_child(roof)

	# Wide gate on the south side.
	var gate: MeshInstance3D = MeshInstance3D.new()
	var gate_box: BoxMesh = BoxMesh.new()
	gate_box.size = Vector3(1.6, 1.3, 0.15)
	gate.mesh = gate_box
	gate.material_override = _make_material(Color(0.12, 0.08, 0.04))
	gate.position = Vector3(0.0, 0.65, d * 0.4)
	_mesh_root.add_child(gate)

	# A half-built catapult arm poking out of an open bay (workshop signature).
	var arm: MeshInstance3D = MeshInstance3D.new()
	var arm_box: BoxMesh = BoxMesh.new()
	arm_box.size = Vector3(0.16, 0.12, 2.2)
	arm.mesh = arm_box
	arm.material_override = _make_material(C_WOOD_ARM)
	arm.position = Vector3(-w * 0.28, 2.1, 0.0)
	arm.rotation.x = -0.5
	_mesh_root.add_child(arm)
	var wheel: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.4
	cyl.bottom_radius = 0.4
	cyl.height = 0.15
	wheel.mesh = cyl
	wheel.material_override = _make_material(C_METAL)
	wheel.rotation.z = PI * 0.5
	wheel.position = Vector3(w * 0.3, 0.4, d * 0.35)
	_mesh_root.add_child(wheel)

	_add_flag()
