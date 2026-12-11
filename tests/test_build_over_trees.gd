extends TestBase

## Headless tests for building over trees (user spec 2026-12-10): a construction
## site may be placed where trees stand. Its workers fell them first; only then is
## the plot graded. The wood of those trees goes to the site like any other.

const TICK: float = 0.05
const MAX_TICKS: int = 20000

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")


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


func test_placement_over_trees() -> void:
	var w: Dictionary = _make_world()
	var tc: TribeCommands = w.commands
	var cell: Vector2i = Vector2i(60, 60)
	w.tree_manager.spawn_tree(Vector2i(61, 62), 3)
	check(not tc.can_place_at(cell, Hut.FOOTPRINT),
		"the plain plot check still wants clear ground (start bases, AI plot search)")
	check(tc.can_place_at(cell, Hut.FOOTPRINT, 0, true),
		"with trees allowed the wooded plot is valid")
	var hut: Hut = tc.place_building(w.tribe, HUT_SCENE, cell) as Hut
	check(hut != null, "a construction site can be placed over a tree")
	check(hut.has_site_trees() and hut.site_tree_count() == 1, "the site knows its tree")
	check(not hut.needs_flatten(), "grading waits while the tree stands")
	check(w.tree_manager.has_tree_at(Vector2i(61, 62)), "placing the site does not remove the tree")
	_free_world(w)


func test_trees_are_felled_before_the_plot_is_graded() -> void:
	var w: Dictionary = _make_world()
	var td: TerrainData = w.td
	var tm: TreeManager = w.tree_manager
	var bm: BuildingManager = w.building_manager
	# Bumpy but placeable plot, so there is grading to do.
	td.raise_area(Vector2(62.0, 62.0), 3.0, 1.2)
	w.nav.update_region(Rect2i(56, 56, 12, 12))
	var on_plot: Array[Vector2i] = [Vector2i(60, 60), Vector2i(62, 62), Vector2i(63, 61)]
	for c in on_plot:
		tm.spawn_tree(c, 3)
	var heights_before: PackedFloat32Array = td.heights.duplicate()
	var hut: Hut = w.commands.place_building(w.tribe, HUT_SCENE, Vector2i(60, 60)) as Hut
	check(hut != null and hut.site_tree_count() == 3, "the site starts with three trees on it")
	# More wood nearby for the rest of the cost.
	for c: Vector2i in [Vector2i(53, 60), Vector2i(53, 63), Vector2i(56, 68),
			Vector2i(68, 56), Vector2i(69, 60), Vector2i(68, 67)]:
		tm.spawn_tree(c, 3)
	var braves: Array[Brave] = []
	for i in range(3):
		var brave: Brave = w.unit_manager.spawn_unit(
			BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(56 + i, 58))) as Brave
		brave.order_build(hut)
		braves.append(brave)

	# Phase 1: until the plot is clear nobody grades.
	var graded_early: bool = false
	var ticks: int = 0
	while hut.has_site_trees() and ticks < MAX_TICKS:
		bm.tick(TICK)
		for brave in braves:
			brave.tick(TICK)
			if brave.task == Brave.Task.FLATTEN:
				graded_early = true
		ticks += 1
	check(not hut.has_site_trees(), "the trees on the plot were felled (took %d ticks)" % ticks)
	check(not graded_early, "no worker graded while a tree still stood")
	var untouched: bool = true
	for vz in range(60, 65):
		for vx in range(60, 65):
			if absf(td.vertex_height(vx, vz) - heights_before[vz * td.verts + vx]) > 0.0001:
				untouched = false
	check(untouched, "the plot's ground was not graded before the trees were gone")
	for c in on_plot:
		check(not tm.has_tree_at(c), "tree at %s is gone" % c)
	check(hut.needs_flatten(), "now the plot wants grading")
	check(not hut._destroyed, "the site did not decay while its trees were felled")

	# Phase 2: the ordinary flow takes over and finishes the hut.
	while hut.under_construction and ticks < MAX_TICKS:
		bm.tick(TICK)
		for brave in braves:
			brave.tick(TICK)
		ticks += 1
	check(not hut.under_construction, "the hut is finished (took %d ticks)" % ticks)
	check(hut.foundation_done, "the foundation was levelled")
	check(hut.wood_delivered == Hut.WOOD_COST, "all wood was delivered")
	_free_world(w)


func test_site_trees_are_felled_even_when_no_wood_is_needed() -> void:
	var w: Dictionary = _make_world()
	var tm: TreeManager = w.tree_manager
	var bm: BuildingManager = w.building_manager
	tm.spawn_tree(Vector2i(61, 61), 3)
	var hut: Hut = w.commands.place_building(w.tribe, HUT_SCENE, Vector2i(60, 60)) as Hut
	# The whole cost already lies at the door: the site wants no more wood.
	w.wood_pile_manager.deposit(hut.delivery_point(), Hut.WOOD_COST)
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(57, 58))) as Brave
	brave.order_build(hut)
	var ticks: int = 0
	while hut.under_construction and ticks < MAX_TICKS:
		bm.tick(TICK)
		brave.tick(TICK)
		ticks += 1
	check(not tm.has_tree_at(Vector2i(61, 61)), "the tree on the plot was felled anyway")
	check(not hut.under_construction, "and the hut was built (took %d ticks)" % ticks)
	_free_world(w)


func test_site_tree_prefers_the_tree_with_fewer_hands() -> void:
	var w: Dictionary = _make_world()
	var tm: TreeManager = w.tree_manager
	var near: TreeResource = tm.spawn_tree(Vector2i(60, 60), 3)
	var far: TreeResource = tm.spawn_tree(Vector2i(63, 63), 3)
	var hut: Hut = w.commands.place_building(w.tribe, HUT_SCENE, Vector2i(60, 60)) as Hut
	var from: Vector3 = w.nav.cell_to_world(Vector2i(58, 58))
	check(hut.site_tree(from) == near, "the nearest tree on the plot comes first")
	near.add_claimer(self)
	check(hut.site_tree(from) == far, "a tree somebody already works on comes second")
	near.remove_claimer(self)
	# A burning tree is left to burn down; it still blocks the grading.
	near.ignite()
	check(hut.site_tree(from) == far, "a burning tree is not chopped")
	check(hut.has_site_trees(), "but it still stands on the plot")
	_free_world(w)
