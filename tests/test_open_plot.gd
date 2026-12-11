extends TestBase

## Headless tests for the open construction plot (user report 2026-12-11): while a
## bare plot is graded its footprint is walkable, so the graders walk across it to
## their cells. Before, the plot was nav-solid from the start: next to a slope the
## graded entrance edge became a step too high to pass, the remaining cells were cut
## off and the workers stood stuck until the cells timed out.

const TICK: float = 0.1
const WHARF_SCENE: PackedScene = preload("res://scenes/buildings/airship_wharf.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")


## Flat ground at 5 m south of vertex row `hang_z`, rising by `slope` per cell to
## the north (a hang right at the entrance of a plot facing north).
func _make_world(slope: float = 0.0, hang_z: int = 0) -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for vz in range(td.verts):
		for vx in range(td.verts):
			td.heights[vz * td.verts + vx] = 5.0 + maxf(0.0, float(hang_z - vz)) * slope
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


func test_bare_plot_is_walkable_until_the_foundation_is_level() -> void:
	var w: Dictionary = _make_world()
	var nav: NavGrid = w.nav
	var hut: Building = w.commands.place_building(w.tribe, HUT_SCENE, Vector2i(60, 60))
	check(hut != null, "the hut site was placed")
	var inside: Vector2i = hut.cell + Vector2i(1, 1)
	check(nav.is_cell_walkable(inside), "the bare plot is walkable while it is graded")
	check(nav.is_cell_blocked_by_building(inside), "but still reserved against other buildings")
	check(not w.commands.can_place_at(hut.cell, hut.footprint, 0, true),
		"nothing else can be placed on the open plot")
	check(not w.tree_manager.can_plant_at(inside, 0), "no tree is planted on the open plot")
	# Level ground: grading every cell once finishes the foundation.
	for c: Vector2i in hut._flatten_remaining.keys().duplicate():
		hut.work_flatten(c, 10.0)
	check(hut.foundation_done, "the foundation is level")
	check(not nav.is_cell_walkable(inside), "and the plot is solid again")
	check(nav.is_cell_blocked_by_building(inside), "still reserved")
	hut.destroy()
	check(nav.is_cell_walkable(inside) and not nav.is_cell_blocked_by_building(inside),
		"a destroyed site frees its plot")
	hut.free()
	_free_world(w)


func test_pre_built_building_is_solid() -> void:
	var w: Dictionary = _make_world()
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(60, 60), 0, true)
	check(not w.nav.is_cell_walkable(hut.cell + Vector2i(1, 1)), "a finished building blocks its plot")
	_free_world(w)


## The reported case: an 8x8 wharf whose entrance faces a hang. Every cell must be
## graded by the workers (none dropped by FLATTEN_CELL_TIMEOUT) and the site built.
func test_wharf_at_a_hang_is_graded_completely() -> void:
	var w: Dictionary = _make_world(1.4, 66)
	var site: Building = w.building_manager.place(WHARF_SCENE, w.tribe, Vector2i(60, 64), 2)
	w.wood_pile_manager.deposit(site.delivery_point(), site.wood_cost)
	var braves: Array[Brave] = []
	for i in range(6):
		var b: Brave = w.unit_manager.spawn_unit(
			BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(56 + i, 76))) as Brave
		b.order_build(site)
		braves.append(b)
	var t: float = 0.0
	var found_t: float = -1.0
	while t < 200.0 and site.under_construction and not site._destroyed:
		w.building_manager.tick(TICK)
		for b in braves:
			b.tick(TICK)
		t += TICK
		if found_t < 0.0 and site.foundation_done:
			found_t = t
	check(found_t > 0.0 and found_t < Balance.FLATTEN_CELL_TIMEOUT,
		"the plot was graded before any cell could time out (%.1f s)" % found_t)
	var dev: float = 0.0
	var td: TerrainData = w.td
	for vz in range(site.cell.y, site.cell.y + site.footprint.y + 1):
		for vx in range(site.cell.x, site.cell.x + site.footprint.x + 1):
			dev = maxf(dev, absf(td.vertex_height(vx, vz) - site.flatten_target))
	check(dev <= 0.05, "the whole footprint is level (max deviation %.2f m)" % dev)
	check(not site.under_construction, "and the wharf was built (%.1f s)" % t)
	_free_world(w)


## Builds a wharf facing the hang and returns [world, site] once it stands.
func _build_wharf_at_hang(slope: float, hang_z: int) -> Array:
	var w: Dictionary = _make_world(slope, hang_z)
	var site: Building = w.building_manager.place(WHARF_SCENE, w.tribe, Vector2i(60, 64), 2)
	w.wood_pile_manager.deposit(site.delivery_point(), site.wood_cost)
	var braves: Array[Brave] = []
	for i in range(6):
		var b: Brave = w.unit_manager.spawn_unit(
			BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(56 + i, 76))) as Brave
		b.order_build(site)
		braves.append(b)
	var t: float = 0.0
	while t < 200.0 and site.under_construction and not site._destroyed:
		w.building_manager.tick(TICK)
		for b in braves:
			b.tick(TICK)
		t += TICK
	return [w, site]


## Entrance ramp (user spec 2026-12-11): the door of a building at a hang must be
## reachable from the open country once it stands — the graded doorway used to be
## a pit with the solid building behind it and a step too high everywhere else.
func test_entrance_at_a_hang_gets_a_ramp() -> void:
	for slope: float in [1.4, 2.0, 3.0]:
		var res: Array = _build_wharf_at_hang(slope, 65)
		var w: Dictionary = res[0]
		var site: Building = res[1]
		var nav: NavGrid = w.nav
		check(not site.under_construction, "slope %.1f: the wharf was built" % slope)
		var e: Vector2i = site.entrance_cell()
		check(nav.is_cell_walkable(e), "slope %.1f: the doorway is walkable" % slope)
		# A* instead of island labels: those refresh at most once a second
		# (NavGrid.ISLAND_REFRESH_MS) and lag behind a fast headless run.
		var route: PackedVector3Array = nav.find_path(
			nav.cell_to_world(Vector2i(58, 76)), nav.cell_to_world(e))
		check(not route.is_empty() and nav.world_to_cell(route[route.size() - 1]) == e,
			"slope %.1f: the doorway is reachable from the plain" % slope)
		check(Building.approach_cell_for(nav, site.cell, site.footprint, site.orientation) == e,
			"slope %.1f: workers serve the building at its door" % slope)
		_free_world(w)


## On level ground only the doorway is graded outside the footprint.
func test_level_ground_grades_only_the_doorway() -> void:
	var w: Dictionary = _make_world()
	var hut: Building = w.commands.place_building(w.tribe, HUT_SCENE, Vector2i(60, 60))
	var outside: Array[Vector2i] = []
	for c: Vector2i in hut._flatten_remaining.keys():
		if not hut.footprint_rect().has_point(c):
			outside.append(c)
	check(outside == [hut.entrance_cell()], "only the doorway lies outside (%s)" % [outside])
	check(hut.work_rect() == hut.footprint_rect().merge(Rect2i(hut.entrance_cell(), Vector2i.ONE)),
		"the work area is the plot plus the doorway")
	_free_world(w)


## The build ghost (can_place_at) refuses a plot whose door could never be
## reached: at a cliff with buildings left and right, no path from the door can be
## graded without digging into their foundations.
func test_plot_without_a_path_to_the_door_is_refused() -> void:
	var w: Dictionary = _make_world(3.0, 65)
	var tc: TribeCommands = w.commands
	var wharf: Vector2i = Vector2i(60, 64)
	var fp: Vector2i = Balance.AIRSHIP_WHARF_FOOTPRINT
	check(tc.can_place_at(wharf, fp, 2, true),
		"with open ground beside it the wharf at the cliff is placeable (trench along the wall)")
	check(tc.can_place_at(wharf, fp, 0, true), "and so is a door facing the plain")
	# Huts close both ends of the cliff side (1 m gap, as BUILDING_MIN_GAP allows).
	w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(55, 61), 0, true)
	w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(69, 61), 0, true)
	check(not tc.can_place_at(wharf, fp, 2, true),
		"door facing the cliff between two huts: no path, the plot is refused")
	check(tc.can_place_at(wharf, fp, 0, true), "the same plot with the door to the plain is fine")
	_free_world(w)
