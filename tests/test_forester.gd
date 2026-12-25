extends TestBase

## Headless tests for phase 7d: the forester (worker slots, mana upkeep,
## sapling planting, eject, destruction) plus the fire mechanic (trees and wood
## piles burning) and the tornado shredding trees / scattering piles.

const TICK: float = 0.1
const MAX_TICKS: int = 3000

const FORESTER_SCENE: PackedScene = preload("res://scenes/buildings/forester.tscn")
const TREE_SCENE: PackedScene = preload("res://scenes/tree_resource.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	return {
		"td": td, "nav": nav, "tribe": tribe,
		"unit_manager": um, "building_manager": bm,
		"tree_manager": tm, "wood_pile_manager": wpm, "commands": tc,
	}


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


## Ticks the whole world one step (building logic, all currently registered
## units, tree growth/burning, unit manager). Registered units change as the
## forester houses/dispatches workers, so we tick the live list each step.
func _tick_world(w: Dictionary) -> void:
	# The tribe tick opens a new round of forester upkeep claims (phase 10c) —
	# without it the foresters keep their first claim forever and stall.
	w.tribe.tick(TICK)
	w.building_manager.tick(TICK)
	for u in w.unit_manager.units.duplicate():
		if is_instance_valid(u):
			u.tick(TICK)
	w.tree_manager.tick(TICK)
	w.unit_manager.tick(TICK)


## Gives the tribe enough population that its mana INCOME pays a full forester
## crew (phase 10c: upkeep comes out of the income, there is no hoard).
func _fund_upkeep(tribe: Tribe) -> void:
	var need: float = float(Forester.WORKER_SLOTS) * Forester.MANA_PER_WORKER
	while tribe.mana_rate() <= need:
		tribe.add_unit(Brave.new())
	tribe.tick(0.0)


# --- Forester: planting ---------------------------------------------------------

func test_forester_plants_sapling() -> void:
	var w: Dictionary = _make_world()
	var f: Forester = w.building_manager.place(
		FORESTER_SCENE, w.tribe, Vector2i(60, 60), 0, true) as Forester
	check(f != null and f.is_usable(), "pre-built forester is usable")
	_fund_upkeep(w.tribe)   # population whose income pays the workers

	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(57, 60))) as Brave
	brave.order_forester(f)
	check(f.occupants.size() == 1, "the brave reserved a worker slot")
	check(brave.state == Unit.State.FORESTER, "brave is on its way to the forester")

	var ticks: int = 0
	while w.tree_manager.trees.is_empty() and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(not w.tree_manager.trees.is_empty(), "the forester planted a sapling (took %d ticks)" % ticks)
	if not w.tree_manager.trees.is_empty():
		var sap: TreeResource = w.tree_manager.trees[0]
		check(sap.stage == 0, "the planted tree is a sapling (stage 0, 0 wood)")
		var center: Vector2i = Vector2i(61, 61)
		var cell: Vector2i = w.nav.world_to_cell(sap.position)
		check(maxi(absi(cell.x - center.x), absi(cell.y - center.y)) <= Forester.PLANT_RADIUS,
			"the sapling sits inside the 11x11 planting area")
	_free_world(w)


# --- Forester: mana upkeep -------------------------------------------------------

func test_forester_mana_upkeep() -> void:
	var w: Dictionary = _make_world()
	var f: Forester = w.building_manager.place(
		FORESTER_SCENE, w.tribe, Vector2i(60, 60), 0, true) as Forester
	# Four housed workers (stubbed as already inside).
	var braves: Array[Brave] = []
	for i in range(4):
		var b: Brave = Brave.new()
		b.forester_home = f
		b.forester_inside = true
		w.tribe.add_unit(b)
		f.occupants.append(b)
		braves.append(b)

	# Phase 10c: upkeep is paid from the mana INCOME, not from a hoard. Give the
	# tribe a population that earns more than the four workers cost.
	var payers: Array[Brave] = []
	var need: float = 4.0 * Forester.MANA_PER_WORKER
	while w.tribe.mana_rate() <= need:
		var payer: Brave = Brave.new()
		payers.append(payer)
		w.tribe.add_unit(payer)
	w.tribe.tick(0.0)   # clear the per-tick upkeep claims
	f._tick_active(1.0)
	check(f._active_workers == 4, "all four workers active while the income covers them")
	check_near(w.tribe.free_upkeep_rate(), w.tribe.mana_rate() - need,
		"their upkeep is booked against the income")

	# Income for exactly one upkeep: only one worker can be paid.
	for payer in payers.duplicate():
		w.tribe.remove_unit(payer)
		payers.erase(payer)
		payer.free()
		if w.tribe.mana_rate() < 2.0 * Forester.MANA_PER_WORKER:
			break
	w.tribe.tick(0.0)
	f._tick_active(1.0)
	check(f._active_workers == 1, "a scarce income staffs only one worker")

	# No income at all: no active workers, no planting.
	for payer in payers:
		w.tribe.remove_unit(payer)
		payer.free()
	payers.clear()
	w.tribe.tick(0.0)
	f._tick_active(1.0)
	check(f._active_workers == 0, "no income -> no active workers")

	for b in braves:
		w.tribe.remove_unit(b)
		b.free()
	_free_world(w)


## A lodge with `crew` stubbed workers inside.
func _staffed(w: Dictionary, at: Vector2i, crew: int) -> Forester:
	var f: Forester = w.building_manager.place(FORESTER_SCENE, w.tribe, at, 0, true) as Forester
	for i in range(crew):
		var b: Brave = Brave.new()
		b.forester_home = f
		b.forester_inside = true
		w.tribe.add_unit(b)
		f.occupants.append(b)
	return f


## Adds people until the income pays exactly `workers` foresters.
func _pay_for(w: Dictionary, workers: int) -> void:
	while w.tribe.mana_rate() < float(workers) * Forester.MANA_PER_WORKER:
		w.tribe.add_unit(Brave.new())


## One round; the workers at work in each lodge. `reverse`: the last lodge ticks first.
func _working(w: Dictionary, lodges: Array[Forester], reverse: bool = false) -> Array[int]:
	w.tribe.tick(0.0)
	var order: Array[Forester] = lodges.duplicate()
	if reverse:
		order.reverse()
	for f in order:
		f._tick_active(TICK)
	var out: Array[int] = []
	for f in lodges:
		out.append(f.crew_display_working())
	return out


func test_foresters_share_scarce_mana() -> void:
	var w: Dictionary = _make_world()
	var lodges: Array[Forester] = [_staffed(w, Vector2i(40, 40), 4), _staffed(w, Vector2i(60, 60), 4)]
	_pay_for(w, 4)
	check(_working(w, lodges) == [2, 2], "mana for four: two work in each lodge")
	check(_working(w, lodges, true) == [2, 2], "whichever ticks first")
	check(lodges[1].work_text() == "2 von 4 arbeiten (zu wenig Mana)", "the crew tab says so (%s)" % lodges[1].work_text())
	check_near(w.tribe.upkeep_rate(), 4.0 * Forester.MANA_PER_WORKER, "and four are paid, not more")
	_pay_for(w, 5)
	check(_working(w, lodges) == [3, 2], "the odd one goes to the older lodge")
	lodges[0].paused = true
	check(_working(w, lodges) == [0, 4], "a paused lodge leaves its share to the other")
	check(lodges[0].work_text() == "pausiert", "and says so")
	lodges[0].paused = false
	# A golem's upkeep before them or between them comes off the shared budget.
	w.tribe.tick(0.0)
	w.tribe.claim_upkeep_rate(3.0 * Forester.MANA_PER_WORKER)
	for f in lodges:
		f._tick_active(TICK)
	check(lodges[0].crew_display_working() == 1 and lodges[1].crew_display_working() == 1, "other upkeep comes off first")
	_pay_for(w, 8)
	check(_working(w, lodges) == [4, 4], "with enough mana everybody works")
	check(lodges[0].work_text() == "4 von 4 arbeiten", "without a complaint")
	for u in w.tribe.units.duplicate():
		w.tribe.remove_unit(u)
		u.free()
	_free_world(w)


## Below 60 FPS several physics steps fall into one drawn frame, and only that one ticks the tribe.
func test_foresters_work_in_every_physics_step() -> void:
	var w: Dictionary = _make_world()
	var lodges: Array[Forester] = [_staffed(w, Vector2i(40, 40), 4), _staffed(w, Vector2i(60, 60), 4)]
	_pay_for(w, 4)
	check(_working(w, lodges) == [2, 2], "the first step")
	w.tribe._upkeep_frame -= 1   # the next physics step, without a tribe tick
	for f in lodges:
		f._tick_active(TICK)
	check(lodges[0].crew_display_working() == 2 and lodges[1].crew_display_working() == 2, "the second step pays them as well")
	check_near(w.tribe.upkeep_rate(), 4.0 * Forester.MANA_PER_WORKER, "and the rate is not counted twice")
	for u in w.tribe.units.duplicate():
		w.tribe.remove_unit(u)
		u.free()
	_free_world(w)


func test_a_small_crew_leaves_its_share() -> void:
	var w: Dictionary = _make_world()
	var lodges: Array[Forester] = [_staffed(w, Vector2i(40, 40), 1), _staffed(w, Vector2i(60, 60), 4)]
	_pay_for(w, 4)
	check(_working(w, lodges) == [1, 3], "one works here, three there")
	for u in w.tribe.units.duplicate():
		w.tribe.remove_unit(u)
		u.free()
	_free_world(w)


# --- Forester: eject & destruction ----------------------------------------------

func _house_one_worker(w: Dictionary, f: Forester) -> Brave:
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(57, 60))) as Brave
	brave.order_forester(f)
	var ticks: int = 0
	while not brave.forester_inside and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	return brave


func test_forester_eject_worker() -> void:
	var w: Dictionary = _make_world()
	var f: Forester = w.building_manager.place(
		FORESTER_SCENE, w.tribe, Vector2i(60, 60), 0, true) as Forester
	_fund_upkeep(w.tribe)
	var brave: Brave = _house_one_worker(w, f)
	check(brave.forester_inside, "the worker is housed inside")
	check(not (brave in w.unit_manager.units), "a housed worker is out of the live world")

	f.eject_worker(0)
	check(f.occupants.is_empty(), "the slot is free after ejecting")
	check(is_instance_valid(brave) and brave in w.unit_manager.units,
		"the ejected worker is back in the world")
	check(brave.forester_home == null, "the ejected worker no longer belongs to the forester")
	check(brave.state == Unit.State.IDLE, "the ejected worker goes idle")
	_free_world(w)


func test_forester_destroy_releases_workers() -> void:
	var w: Dictionary = _make_world()
	var f: Forester = w.building_manager.place(
		FORESTER_SCENE, w.tribe, Vector2i(60, 60), 0, true) as Forester
	_fund_upkeep(w.tribe)
	var brave: Brave = _house_one_worker(w, f)
	check(brave.forester_inside, "worker housed before destruction")

	f.destroy()
	check(f.occupants.is_empty(), "occupants released on destruction")
	check(is_instance_valid(brave) and brave in w.unit_manager.units,
		"the housed worker returns to the world when the forester is destroyed")
	check(brave.state == Unit.State.IDLE, "the freed worker goes idle")
	_free_world(w)


func test_forester_damaged_releases_workers() -> void:
	var w: Dictionary = _make_world()
	var f: Forester = w.building_manager.place(
		FORESTER_SCENE, w.tribe, Vector2i(60, 60), 0, true) as Forester
	_fund_upkeep(w.tribe)
	var brave: Brave = _house_one_worker(w, f)
	# Damage past stage 1 (>= 30%): the forester becomes unusable and ejects.
	f.take_damage(int(float(f.max_health) * 0.4))
	check(not f.is_usable(), "a damaged forester is unusable")
	check(f.occupants.is_empty(), "a damaged forester releases its workers")
	check(is_instance_valid(brave) and brave in w.unit_manager.units,
		"the worker steps back out when the forester is damaged")
	_free_world(w)


# --- Forester: area cap & dense planting -----------------------------------------

func test_forester_area_cap_blocks_planting() -> void:
	var w: Dictionary = _make_world()
	var f: Forester = w.building_manager.place(
		FORESTER_SCENE, w.tribe, Vector2i(60, 60), 0, true) as Forester
	var center: Vector2i = Vector2i(61, 61)
	# Fill the area to the cap (spacing 2 so they all register distinctly).
	var placed: int = 0
	for dz in range(-Forester.PLANT_RADIUS, Forester.PLANT_RADIUS + 1, 2):
		for dx in range(-Forester.PLANT_RADIUS, Forester.PLANT_RADIUS + 1, 2):
			if placed >= Forester.AREA_TREE_CAP:
				break
			var c: Vector2i = center + Vector2i(dx, dz)
			if not w.tree_manager._occupied.has(c):
				w.tree_manager.spawn_tree(c, 2)
				placed += 1
	check(w.tree_manager.trees_in_area(center, Forester.PLANT_RADIUS) >= Forester.AREA_TREE_CAP,
		"the area is filled to the cap")
	check(not f._dispatch_plant(), "no planting once the area is at the tree cap")
	_free_world(w)


func test_forester_planting_denser_than_wild() -> void:
	var w: Dictionary = _make_world()
	var tm: TreeManager = w.tree_manager
	tm.spawn_tree(Vector2i(60, 60), 2)
	# One cell away is too close for the wild spacing (2) but fine for the
	# forester's denser planting spacing (1).
	check(tm._too_close(Vector2i(61, 60)), "wild spacing rejects an adjacent cell")
	check(not tm.can_plant_at(Vector2i(61, 60), Forester.PLANT_SPACING),
		"even dense planting keeps one cell of gap")
	check(tm.can_plant_at(Vector2i(62, 60), Forester.PLANT_SPACING),
		"dense planting allows a tree two cells away (wild spacing would not)")
	_free_world(w)


# --- Fire: trees and wood piles burn ---------------------------------------------

func test_tree_burns_and_is_destroyed() -> void:
	var w: Dictionary = _make_world()
	var tree: TreeResource = w.tree_manager.spawn_tree(Vector2i(60, 60), 3)
	tree.ignite()
	check(tree.is_burning(), "an ignited tree is burning")
	check(not tree.can_claim(), "a burning tree cannot be harvested")

	var t: float = 0.0
	while not w.tree_manager.trees.is_empty() and t < 5.0:
		w.tree_manager.tick(TICK)
		t += TICK
	check(w.tree_manager.trees.is_empty(), "the tree burns down and is destroyed")
	check(w.wood_pile_manager.total_wood() == 0, "a burnt tree yields no wood")
	_free_world(w)


func test_wood_pile_burns() -> void:
	var w: Dictionary = _make_world()
	var wpm: WoodPileManager = w.wood_pile_manager
	wpm.deposit(Vector3(50.0, 5.0, 50.0), 3)
	check(wpm.total_wood() == 3, "pile deposited")
	var count: int = wpm.ignite_in_radius(Vector3(50.0, 5.0, 50.0), 1.0)
	check(count == 1, "the pile is set alight")

	var t: float = 0.0
	while wpm.total_wood() > 0 and t < 3.0:
		wpm.tick(TICK)
		t += TICK
	check(wpm.total_wood() == 0, "the burning pile is consumed")
	_free_world(w)


func test_fire_only_ignites_in_radius() -> void:
	var w: Dictionary = _make_world()
	var tm: TreeManager = w.tree_manager
	var near: TreeResource = tm.spawn_tree(Vector2i(60, 60), 3)
	var far: TreeResource = tm.spawn_tree(Vector2i(90, 90), 3)
	var lit: int = tm.ignite_in_radius(near.position, 2.0)
	check(lit == 1, "only one tree in radius is ignited")
	check(near.is_burning(), "the near tree burns")
	check(not far.is_burning(), "the far tree is untouched")
	_free_world(w)


# --- Tornado: shred trees, scatter piles keeping their wood ----------------------

func test_tornado_whirls_trees_and_piles() -> void:
	var w: Dictionary = _make_world()
	var pos: Vector3 = Vector3(60.5, 5.0, 60.5)
	w.tree_manager.spawn_tree(Vector2i(60, 60), 3)   # big tree in the funnel (3 wood)
	var far: TreeResource = w.tree_manager.spawn_tree(Vector2i(90, 90), 3)   # outside
	w.wood_pile_manager.deposit(pos, 4)              # pile in the funnel (4 wood)

	var vortex: TornadoVortex = TornadoVortex.new()
	vortex.setup(0, pos, w.unit_manager, w.td, w.building_manager)
	vortex._shred_trees_and_scatter_piles()

	check(w.tree_manager.trees.size() == 1 and (far in w.tree_manager.trees),
		"only the tree in the funnel was uprooted")
	check(w.wood_pile_manager.total_wood() == 0, "the pile is airborne (removed while flying)")
	check(w.unit_manager.projectiles.size() == 2,
		"two wood chunks are whirling (the uprooted tree + the pile)")

	# Let the flying wood arc and slide to rest.
	var ticks: int = 0
	while not w.unit_manager.projectiles.is_empty() and ticks < 400:
		w.unit_manager.tick(0.1)
		ticks += 1
	check(w.unit_manager.projectiles.is_empty(), "the whirled wood settled")
	check(w.wood_pile_manager.total_wood() == 7,
		"the tree became a 3-wood pile and the 4-wood pile kept its wood (3+4)")
	vortex.free()
	_free_world(w)


## A flying wood chunk spirals up, arcs and slides to rest as a pile with its
## wood; a sapling chunk (no wood) vanishes instead.
func test_tornado_debris_flight() -> void:
	var w: Dictionary = _make_world()
	var d: TornadoDebris = TornadoDebris.new()
	d.setup(Vector3(60, 5, 60), 2, w.td, w.wood_pile_manager, null, 0.0)
	d.tick(0.1)
	check(d.position.y > 5.0, "debris is whirled up off the ground")
	var ticks: int = 0
	while not d.done and ticks < 400:
		d.tick(0.1)
		ticks += 1
	check(d.done, "debris finishes its flight")
	check(w.wood_pile_manager.total_wood() == 2, "it settles into a pile with its wood")
	d.free()

	var sap: TornadoDebris = TornadoDebris.new()
	sap.setup(Vector3(70, 5, 70), 0, w.td, w.wood_pile_manager, null, 0.0)
	check(sap.vanish, "a no-wood chunk (sapling) is flagged to vanish")
	ticks = 0
	while not sap.done and ticks < 400:
		sap.tick(0.1)
		ticks += 1
	check(sap.done, "sapling debris finishes")
	check(w.wood_pile_manager.total_wood() == 2, "the sapling left no extra wood")
	sap.free()
	_free_world(w)
