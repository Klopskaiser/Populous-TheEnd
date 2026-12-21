extends TestBase

## Einheitliche Holzfuhren (Nutzervorgabe 2026-12-20): every worker carries at most
## Brave.CARRY_CAPACITY (2) and fills it whenever source and demand allow — building
## wood the same as loose gathering. Before, a site worker asked the site after every
## piece whether it still needed wood, and the site counted the worker's OWN remaining
## tree claim as incoming: with a few workers each one walked off with a single wood.

const TICK: float = 0.1
const MAX_TICKS: int = 12000

const WARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")


func _make_world() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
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
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	return {"td": td, "nav": nav, "tribe": tribe, "unit_manager": um,
		"building_manager": bm, "tree_manager": tm, "wood_pile_manager": wpm, "commands": tc}


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


func test_capacity_is_two() -> void:
	check(Brave.CARRY_CAPACITY == 2 and Balance.WORKER_CARRY_CAPACITY == 2,
		"a worker carries two wood per trip")


## Builds a barracks with `crew` braves from trees of `stage` (1 = one wood each,
## so every full load needs a second tree) and returns the loads they set off with.
func _site_loads(crew: int, stage: int) -> Array[int]:
	var w: Dictionary = _make_world()
	var site: Building = w.commands.place_building(w.tribe, WARRIOR_CAMP_SCENE, Vector2i(60, 60))
	var loads: Array[int] = []
	if site == null:
		check(false, "site placed")
		_free_world(w)
		return loads
	for i in range(24):
		w.tree_manager.spawn_tree(Vector2i(50 + 2 * (i % 6), 70 + 2 * (i / 6)), stage)
	var braves: Array[Brave] = []
	var last_task: Dictionary = {}
	for i in range(crew):
		var b: Brave = w.unit_manager.spawn_unit(
			BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(56 + i, 66))) as Brave
		b.order_build(site)
		braves.append(b)
		last_task[b] = b.task
	var ticks: int = 0
	while site.under_construction and site.wood_delivered < site.wood_cost and ticks < MAX_TICKS:
		w.building_manager.tick(TICK)
		for b in braves:
			b.tick(TICK)
			if b.task == Brave.Task.DELIVER and last_task[b] != Brave.Task.DELIVER:
				loads.append(b.carried_wood)
			last_task[b] = b.task
		ticks += 1
	check(site.wood_delivered >= site.wood_cost or not site.under_construction,
		"the site got its wood (%d/%d after %d ticks)" % [site.wood_delivered, site.wood_cost, ticks])
	_free_world(w)
	return loads


func _count(loads: Array[int], value: int) -> int:
	var n: int = 0
	for v in loads:
		if v == value:
			n += 1
	return n


func test_site_workers_carry_full_loads() -> void:
	var loads: Array[int] = _site_loads(4, 3)   # 3-wood trees
	check(loads.max() <= Brave.CARRY_CAPACITY, "never more than a full load (%s)" % [loads])
	# An even demand (barracks: 10) leaves no single piece at all. The old site check
	# measured [2, 2, 2, 2, 1, 1] here: the last two workers each walked off with one.
	check(_count(loads, 1) == WarriorCamp.WOOD_COST % 2 and _count(loads, 2) >= 4,
		"four workers carry only full loads (%s)" % [loads])


func test_site_worker_tops_up_from_the_next_tree() -> void:
	var loads: Array[int] = _site_loads(2, 1)   # 1-wood trees: a full load needs two trees
	check(_count(loads, 2) >= 4 and _count(loads, 1) == WarriorCamp.WOOD_COST % 2,
		"a spent tree does not end the trip, the next one fills the load (%s)" % [loads])


## Hut upgrades (10f) take the same path: _tick_job_chop, _try_fetch_wood and
## Hut.wants_upgrade_wood over wood_incoming — so they fill the load the same way.
func _upgrade_loads(crew: int) -> Array[int]:
	var w: Dictionary = _make_world()
	var hut: Hut = w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(60, 60), 0, true) as Hut
	var loads: Array[int] = []
	for i in range(24):
		w.tree_manager.spawn_tree(Vector2i(50 + 2 * (i % 6), 70 + 2 * (i / 6)), 3)
	hut.begin_upgrade()
	var braves: Array[Brave] = []
	var last_task: Dictionary = {}
	for i in range(crew):
		var b: Brave = w.unit_manager.spawn_unit(
			BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(56 + i, 66))) as Brave
		b.order_upgrade(hut)
		braves.append(b)
		last_task[b] = b.task
	check(hut.upgrading and hut.workers.size() == crew, "the upgrade runs with %d workers" % crew)
	var ticks: int = 0
	while hut.upgrading and hut.upgrade_wood < Balance.HUT_UPGRADE_WOOD_COST and ticks < MAX_TICKS:
		w.building_manager.tick(TICK)
		for b in braves:
			b.tick(TICK)
			if b.task == Brave.Task.DELIVER and last_task[b] != Brave.Task.DELIVER:
				loads.append(b.carried_wood)
			last_task[b] = b.task
		ticks += 1
	check(not hut.upgrading or hut.upgrade_wood >= Balance.HUT_UPGRADE_WOOD_COST,
		"the upgrade got its wood (%d/%d after %d ticks)" % [hut.upgrade_wood,
			Balance.HUT_UPGRADE_WOOD_COST, ticks])
	_free_world(w)
	return loads


func test_upgrade_workers_carry_full_loads() -> void:
	var loads: Array[int] = _upgrade_loads(3)
	check(not loads.is_empty() and loads.max() <= Brave.CARRY_CAPACITY,
		"never more than a full load (%s)" % [loads])
	check(_count(loads, 1) == Balance.HUT_UPGRADE_WOOD_COST % 2,
		"upgrade workers carry only full loads (%s)" % [loads])
