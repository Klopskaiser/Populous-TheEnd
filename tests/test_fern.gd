extends TestBase

## The fern as a tree type (user spec 2026-12-22): no sand, one wood on its last stage
## only, no fell order and no ring below that, destroyed by bolts and fire at any stage,
## twice as fast as the fir, halved beside other trees, cleared by the workers of a
## site - and undergrowth, which takes neither room nor spreading from the real trees.

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const FERN: TreeResource.TreeType = TreeResource.TreeType.FERN
const TICK: float = 0.05
## Well inside the meadow (GroundDecor.GRASS_MIN_HEIGHT is 5.45).
const MEADOW: float = 6.5


func _world(h: float = MEADOW) -> Dictionary:
	var td: TerrainData = TerrainData.new()
	td.heights.fill(h)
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
	return {"td": td, "nav": nav, "tribe": tribe, "um": um, "bm": bm, "tm": tm, "wpm": wpm, "tc": tc}


func _free(w: Dictionary) -> void:
	for key in ["tc", "tm", "wpm", "bm", "um"]:
		w[key].free()


func test_wood_only_when_full_grown() -> void:
	var w: Dictionary = _world()
	var fern: TreeResource = w.tm.spawn_tree(Vector2i(40, 40), 1, FERN)
	var top: int = fern.max_stage()
	for stage in range(top):
		fern.set_stage(stage)
		check(fern.wood_yield() == 0, "stage %d holds no wood" % stage)
		check(not fern.can_claim() and not fern.is_fellable(), "stage %d is nothing to fell" % stage)
	fern.set_stage(top)
	check(fern.wood_yield() == 1 and fern.is_fellable(), "full-grown it holds one wood")
	check(w.tm.harvest_tree(fern) == 1 and not w.tm.has_tree_at(Vector2i(40, 40)),
		"harvested it is gone with its one wood")
	_free(w)


func test_grows_twice_as_fast_but_not_on_sand() -> void:
	var fir_rate: float = 1.0 / TreeResource.GROWTH_TIME
	for h: float in [MEADOW, 14.0]:
		var w: Dictionary = _world(h)
		var fern: TreeResource = w.tm.spawn_tree(Vector2i(40, 40), 1, FERN)
		check_near(fern.growth_rate(), fir_rate * 2.0, "twice the fir's rate at %.1f m" % h)
		_free(w)
	for h: float in [3.0, 4.0]:
		var w: Dictionary = _world(h)
		var fern: TreeResource = w.tm.spawn_tree(Vector2i(40, 40), 1, FERN)
		check_near(fern.growth_rate(), 0.0, "no growth on sand (%.1f m)" % h)
		check_near(w.tm.repro_chance(fern, Vector2i(40, 40)), 0.0, "and no sprouts")
		w.tm._sprout_near(Vector2i(40, 40), FERN)
		check(w.tm.fern_count() == 1, "none lands on sand either")
		_free(w)


func test_spreads_twice_as_fast_in_the_open_and_half_as_well_beside_trees() -> void:
	var w: Dictionary = _world()
	var tm: TreeManager = w.tm
	var fir: TreeResource = tm.spawn_tree(Vector2i(20, 20), 4)
	var open: TreeResource = tm.spawn_tree(Vector2i(60, 60), 4, FERN)
	var fir_chance: float = tm.repro_chance(fir, Vector2i(20, 20))
	check(fir_chance > 0.0, "setup: the fir spreads")
	var alone: float = tm.repro_chance(open, Vector2i(60, 60))
	check_near(alone, fir_chance * 2.0, "in the open twice the fir's chance", 0.000001)
	var near: TreeResource = tm.spawn_tree(Vector2i(60 + Balance.FERN_TREE_RADIUS, 60), 4)
	check_near(tm.repro_chance(open, Vector2i(60, 60)), alone * 0.5, "a tree nearby halves it",
		0.000001)
	tm.fell_tree(near)
	# Another fern is no such tree.
	tm.spawn_tree(Vector2i(62, 60), 4, FERN)
	check(tm.repro_chance(open, Vector2i(60, 60)) >= alone, "another fern does not hold it back")
	_free(w)


func test_ferns_take_nothing_from_the_trees() -> void:
	var w: Dictionary = _world()
	var tm: TreeManager = w.tm
	var fir: TreeResource = tm.spawn_tree(Vector2i(40, 40), 4)
	var before: float = tm.repro_chance(fir, Vector2i(40, 40))
	for i in range(9):
		tm.spawn_tree(Vector2i(36 + i, 43), 4, FERN)
	check_near(tm.repro_chance(fir, Vector2i(40, 40)), before, "ferns do not change the fir's chance",
		0.000001)
	check(tm.tree_count() == 1 and tm.fern_count() == 9, "counted apart")
	check(tm.count_trees_near(fir.position, 20.0) == 1, "no wood nearby")
	check(tm.trees_in_area(Vector2i(40, 40), 10) == 1, "no trees for the forester's limit")
	check(tm.can_plant_at(Vector2i(38, 45), 1) and not tm.can_plant_at(Vector2i(38, 43), 1),
		"the forester plants beside a fern, not on it")
	check(not tm._too_close(Vector2i(38, 45)), "wild trees sprout beside ferns")
	check(tm.nearest_tree(w.nav.cell_to_world(Vector2i(40, 60))) == fir, "the AI expands towards trees")
	for i in range(9):
		tm.fell_tree(tm.tree_at(Vector2i(36 + i, 43)))
	check(tm.fern_count() == 0, "the count goes down with them")
	_free(w)


func test_cap_holds() -> void:
	var w: Dictionary = _world()
	var tm: TreeManager = w.tm
	var cap: int = tm.fern_cap()
	check(cap == 474, "root of 1000 trees x 15 (%d)" % cap)
	for i in range(cap):
		tm.spawn_tree(Vector2i(10 + (i % 50) * 2, 40 + (i / 50) * 2), 4, FERN)
	check(not tm.has_room_for(FERN) and tm.has_room_for(TreeResource.TreeType.STANDARD),
		"full of ferns there is still room for trees")
	for i in range(400):
		tm._reproduce()
	check(tm.fern_count() == cap, "no fern beyond the cap (%d)" % tm.fern_count())
	_free(w)


func test_fell_area_and_click_leave_young_ferns() -> void:
	var w: Dictionary = _world()
	var tm: TreeManager = w.tm
	var young: TreeResource = tm.spawn_tree(Vector2i(50, 50), 2, FERN)
	var grown: TreeResource = tm.spawn_tree(Vector2i(54, 50), 4, FERN)
	var sapling: TreeResource = tm.spawn_tree(Vector2i(50, 54), 0)
	var area: Array[TreeResource] = tm.area_trees(Rect2(45.0, 45.0, 15.0, 15.0))
	check(not (young in area), "no order and no ring for a young fern")
	check(grown in area and sapling in area, "a full-grown one counts, saplings as before")
	var brave: Brave = w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(48, 50))) as Brave
	check(not brave.order_chop(young), "a chop order on it is refused")
	check(brave.order_chop(grown), "on the grown one it is taken")
	young._create_click_body()
	check(young._click_body.collision_layer == 0, "a click goes through a young fern")
	young.set_stage(4)
	check(young._click_body.collision_layer == 4, "and meets a full-grown one")
	_free(w)


func test_bolt_fire_and_storm_destroy_it() -> void:
	var w: Dictionary = _world()
	var tm: TreeManager = w.tm
	for stage in [1, 3, 4]:
		var fern: TreeResource = tm.spawn_tree(Vector2i(40, 40), stage, FERN)
		check(tm.damage_tree(fern) and not tm.has_tree_at(Vector2i(40, 40)),
			"one bolt destroys stage %d" % stage)
	var burning: TreeResource = tm.spawn_tree(Vector2i(50, 50), 2, FERN)
	check(tm.ignite_in_radius(burning.position, 1.0) == 1, "it catches fire")
	for i in range(60):
		tm.tick(0.1)
	check(not tm.has_tree_at(Vector2i(50, 50)), "and burns down")
	tm.spawn_tree(Vector2i(60, 60), 2, FERN)
	check(tm.uproot_in_radius(w.nav.cell_to_world(Vector2i(60, 60)), 1.0).size() == 1, "a storm uproots it")
	_free(w)


func test_stands_in_nobodys_way() -> void:
	var w: Dictionary = _world()
	w.tm.spawn_tree(Vector2i(60, 60), 4, FERN)
	check(w.nav.is_cell_walkable(Vector2i(60, 60)), "its cell stays walkable")
	check(w.tc.can_place_at(Vector2i(59, 59), Hut.FOOTPRINT), "the AI too may build over it")
	_free(w)


## Every fern on the plot is cleared, and only the full-grown one brings wood.
func test_site_workers_clear_ferns_of_any_stage() -> void:
	var w: Dictionary = _world()
	var tm: TreeManager = w.tm
	var cells: Array[Vector2i] = [Vector2i(60, 60), Vector2i(62, 61), Vector2i(61, 63), Vector2i(63, 63)]
	for i in range(cells.size()):
		tm.spawn_tree(cells[i], i + 1, FERN)
	var hut: Hut = w.tc.place_building(w.tribe, HUT_SCENE, Vector2i(60, 60)) as Hut
	check(hut != null and hut.site_tree_count() == 4, "a site over four ferns")
	var brave: Brave = w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(57, 58))) as Brave
	brave.order_build(hut)
	var ticks: int = 0
	var wood: int = 0
	while hut.has_site_trees() and ticks < 4000:
		w.bm.tick(TICK)
		brave.tick(TICK)
		wood = maxi(wood, brave.carried_wood + w.wpm.total_wood())
		ticks += 1
	check(not hut.has_site_trees(), "the plot is clear (%d ticks)" % ticks)
	check(wood == 1, "one wood from the full-grown one (%d)" % wood)
	_free(w)


## Ferns come up without a parent (user spec 2026-12-28), but only on the map's fern ground
## and where a sprout could stand.
func test_ferns_come_up_without_a_parent() -> void:
	var w: Dictionary = _world()
	var tm: TreeManager = w.tm
	for i in range(600):
		tm.tick(1.0)
	check(tm.fern_count() == 0, "none where the map has no fern ground (missions, plateau)")
	tm.fern_ground = func(c: Vector2i) -> float: return 1.0 if c.x < 64 else 0.0
	var ticks: int = 0
	while tm.fern_count() == 0 and ticks < 600:
		tm.tick(1.0)
		ticks += 1
	check(tm.fern_count() > 0, "an empty map gets its first fern (%d s)" % ticks)
	var first: TreeResource = tm.trees[0]
	check(first.type == FERN and first.stage == 1 and tm.tree_cell(first).x < 64,
		"a young one, on the fern ground")
	_free(w)


func test_wild_ferns_need_the_ground_of_a_sprout() -> void:
	var w: Dictionary = _world()
	var tm: TreeManager = w.tm
	var td: TerrainData = w.td
	tm.fern_ground = func(_c: Vector2i) -> float: return 1.0
	var at: Vector2i = Vector2i(60, 60)
	var open: float = tm.wild_fern_chance(at)
	check_near(open, TreeManager.WILD_FERN_CHANCE, "open meadow", 0.000001)
	var fir: TreeResource = tm.spawn_tree(at + Vector2i(Balance.FERN_TREE_RADIUS, 0), 4)
	check_near(tm.wild_fern_chance(at), open * Balance.FERN_TREE_FACTOR, "a tree nearby halves it",
		0.000001)
	check_near(tm.wild_fern_chance(at + Vector2i(Balance.FERN_TREE_RADIUS, 0)), 0.0, "not on a tree")
	tm.fell_tree(fir)
	tm.add_growth_zone(w.nav.cell_to_world(at))
	check_near(tm.wild_fern_chance(at), open * Balance.TREE_GROWTH_SPELL_FACTOR,
		"the growth spell helps it too", 0.000001)
	tm.growth_zones.clear()
	var hut: Hut = w.tc.place_building(w.tribe, HUT_SCENE, at) as Hut
	check(hut != null, "setup: a building site")
	check_near(tm.wild_fern_chance(at + Vector2i.ONE), 0.0, "not on a building site")
	var around: Vector2i = Vector2i(30, 30)
	for i in range(int(Balance.TREE_TYPE_PARAMS[FERN].density_limit) + 1):
		tm.spawn_tree(around + Vector2i(3 * (i % 3) - 3, 3 + 2 * (i / 3)), 4, FERN)
	check_near(tm.wild_fern_chance(around), 0.0, "not into a thicket of ferns")
	_free(w)
	w = _world(4.0)
	w.tm.fern_ground = func(_c: Vector2i) -> float: return 1.0
	check_near(w.tm.wild_fern_chance(at), 0.0, "never on sand")
	_free(w)


func test_fern_ground_follows_the_map() -> void:
	var td: TerrainData = MapGenerator.create_terrain("island", 7)
	var ground: Callable = MapFlora.fern_ground("island", td, 7)
	check(ground.is_valid(), "the island has fern ground")
	var same: bool = true
	for i in range(0, td.size, 7):
		var c: Vector2i = Vector2i(i, td.size / 2)
		same = same and is_equal_approx(ground.call(c), MapFlora.share("island", MapFlora.FERN, td, c, 7))
	check(same, "the sections the start ferns are planted in")
	check(not MapFlora.fern_ground("plateau", td, 7).is_valid(), "the plateau grows none")


## Two looks per type, chosen by the cell, and each has a model.
func test_bamboo_palm_and_fern_have_two_looks() -> void:
	for t: TreeResource.TreeType in [TreeResource.TreeType.BAMBOO, TreeResource.TreeType.PALM, FERN]:
		var seen: Dictionary = {}
		for i in range(40):
			var tree: TreeResource = TreeResource.new()
			tree.type = t
			tree.position = Vector3(float(i) + 0.5, 0.0, 9.5)
			seen[tree.model_path()] = true
			tree.free()
		check(seen.size() == 2, "type %d shows both looks (%d)" % [t, seen.size()])
		for path: String in seen:
			check(ResourceLoader.exists("res://assets/" + path), "%s exists" % path)
	for path: String in Balance.TREE_TYPE_PARAMS[FERN].variants:
		check(TreeResource._load_fern_meshes(path).size() == 2, "two sizes in %s" % path)
