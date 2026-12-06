extends TestBase

## Genesisgolem-Holz einlagern (Nutzervorgabe 2026-12-06): steht ein Genesisgolem mit Holz in
## Reichweite (GENESIS_GOLEM_DEPOT_HAUL_RANGE) einer eigenen Holzstation, tragen untaetige Braves
## sein Holz hinein, bis er leer oder die Station voll ist. Rang unter Baustellen, Ausbauten und
## Werkstaetten: die nehmen die Schlepper vorweg, und solange eine davon nahe beim Golem Holz
## braucht, ruht das Schleppen.

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const GENESIS_SCENE: PackedScene = preload("res://scenes/units/genesis_golem.tscn")
const DEPOT_SCENE: PackedScene = preload("res://scenes/buildings/wood_depot.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")

const TICK: float = 0.1


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var t0: Tribe = Tribe.new(0)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [t0] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	return {"td": td, "nav": nav, "t0": t0, "um": um, "bm": bm, "tm": tm, "wpm": wpm}


func _free_world(w: Dictionary) -> void:
	w.tm.free()
	w.wpm.free()
	w.bm.free()
	w.um.free()


func _tick_world(w: Dictionary) -> void:
	w.bm.tick(TICK)
	for u in w.um.units.duplicate():
		if is_instance_valid(u):
			u.tick(TICK)
	w.um.tick(TICK)
	w.wpm.tick(TICK)


func _braves(w: Dictionary, n: int, at: Vector3) -> Array[Brave]:
	var out: Array[Brave] = []
	for i in range(n):
		out.append(w.um.spawn_unit(BRAVE_SCENE, 0,
			at + Vector3(float(i) * 1.5, 0.0, 0.0)) as Brave)
	return out


func _haulers(braves: Array[Brave]) -> int:
	var n: int = 0
	for b in braves:
		if b.has_golem_haul():
			n += 1
	return n


func test_idle_braves_carry_his_wood_into_the_depot_until_it_is_full() -> void:
	var w: Dictionary = _make_world()
	var depot: WoodDepot = w.bm.place(DEPOT_SCENE, w.t0, Vector2i(60, 60), 0, true) as WoodDepot
	var g: GenesisGolem = w.um.spawn_unit(GENESIS_SCENE, 0, Vector3(50.5, 5, 60.5)) as GenesisGolem
	g.add_wood(30)
	var braves: Array[Brave] = _braves(w, 3, Vector3(62.5, 5, 63.5))
	check(g.can_haul_to(depot), "golem in reach of the empty depot: hauling allowed")
	var peak: int = 0
	var ticks: int = 0
	while depot.storage_left() > 0 and ticks < 900:
		_tick_world(w)
		peak = maxi(peak, _haulers(braves))
		ticks += 1
	check(depot.stored_wood() == WoodDepot.CAPACITY,
		"the depot is full (%d of %d after %.0f s)" % [depot.stored_wood(),
			WoodDepot.CAPACITY, float(ticks) * TICK])
	check(peak == 3, "all three idle braves hauled (peak %d)" % peak)
	for i in range(30):
		_tick_world(w)
	check(_haulers(braves) == 0, "full depot: the haulers stop")
	var carried: int = 0
	for b in braves:
		carried += b.carried_wood
	# Piles hold his pile, the depot stock and anything dropped; g.wood is the rest he holds.
	check(g.wood + w.wpm.total_wood() + carried == 30,
		"no wood got lost (%d + %d + %d)" % [g.wood, w.wpm.total_wood(), carried])
	check(g.total_wood() <= 30 - WoodDepot.CAPACITY,
		"the depot's wood came from him (%d left)" % g.total_wood())
	_free_world(w)


func test_out_of_reach_nobody_hauls() -> void:
	var w: Dictionary = _make_world()
	var depot: WoodDepot = w.bm.place(DEPOT_SCENE, w.t0, Vector2i(60, 60), 0, true) as WoodDepot
	var far: float = 60.5 - Balance.GENESIS_GOLEM_DEPOT_HAUL_RANGE - 12.0
	var g: GenesisGolem = w.um.spawn_unit(GENESIS_SCENE, 0, Vector3(far, 5, 60.5)) as GenesisGolem
	g.add_wood(30)
	var braves: Array[Brave] = _braves(w, 2, Vector3(62.5, 5, 63.5))
	check(not g.can_haul_to(depot), "golem beyond %.0f m: no hauling" % Balance.GENESIS_GOLEM_DEPOT_HAUL_RANGE)
	for i in range(30):
		_tick_world(w)
	check(_haulers(braves) == 0 and depot.stored_wood() == 0, "the braves stay idle")
	_free_world(w)


func test_a_site_near_him_that_needs_wood_comes_first() -> void:
	var w: Dictionary = _make_world()
	var depot: WoodDepot = w.bm.place(DEPOT_SCENE, w.t0, Vector2i(60, 60), 0, true) as WoodDepot
	var g: GenesisGolem = w.um.spawn_unit(GENESIS_SCENE, 0, Vector3(50.5, 5, 60.5)) as GenesisGolem
	g.add_wood(30)
	var site: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(48, 66), 0, false)
	check(site != null and site.wants_more_wood(), "(a hut site near him that lacks wood)")
	check(g.wood_wanted_nearby() and not g.can_haul_to(depot),
		"the site's need holds the depot hauling back")
	var braves: Array[Brave] = _braves(w, Building.MAX_WORKERS + 2, Vector3(56.5, 5, 63.5))
	for i in range(40):
		_tick_world(w)
	check(_haulers(braves) == 0, "nobody carries his wood into the depot while the site needs it")
	var builders: int = 0
	for b in braves:
		if b.job == site:
			builders += 1
	check(builders > 0, "the braves build the site instead (%d)" % builders)
	_free_world(w)


func test_an_empty_handed_hauler_is_free_for_a_site() -> void:
	var w: Dictionary = _make_world()
	var depot: WoodDepot = w.bm.place(DEPOT_SCENE, w.t0, Vector2i(60, 60), 0, true) as WoodDepot
	var g: GenesisGolem = w.um.spawn_unit(GENESIS_SCENE, 0, Vector3(50.5, 5, 60.5)) as GenesisGolem
	g.add_wood(30)
	var brave: Brave = _braves(w, 1, Vector3(62.5, 5, 63.5))[0]
	check(brave.order_golem_haul(g, depot), "the haul order is taken")
	check(brave.has_golem_haul() and brave.golem_haul_depot() == depot, "he hauls into that depot")
	check(Brave.is_free_worker(brave), "empty-handed hauler counts as free")
	brave.carried_wood = 2
	check(not Brave.is_free_worker(brave), "with a load he finishes the trip first")
	brave.carried_wood = 0
	# A site farther than the haul range from the golem, but within reach of the brave.
	var site: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(80, 62), 0, false)
	check(site != null and site.under_construction, "(a hut site east of the depot)")
	w.bm._recruit_workers()
	check(brave.job == site and not brave.has_golem_haul(), "the site takes the hauler")
	_free_world(w)
