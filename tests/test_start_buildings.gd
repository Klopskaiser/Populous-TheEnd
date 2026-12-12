extends TestBase

## Headless tests for the start of a map (user spec 2026-12-12): the start
## buildings stand on a level foundation with a reachable door
## (BuildingManager.place_start), and the shaman comes out of her reincarnation
## circle instead of standing there from frame one (ReincarnationSite.summon_shaman).

const TICK: float = 0.1
const WHARF_SCENE: PackedScene = preload("res://scenes/buildings/airship_wharf.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const SITE_SCENE: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")


## Flat ground at 5 m south of vertex row `hang_z`, rising by `slope` per cell to
## the north (the same world as test_open_plot).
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


## Highest minus lowest vertex of the footprint.
func _footprint_spread(td: TerrainData, b: Building) -> float:
	var lo: float = INF
	var hi: float = -INF
	for vz in range(b.cell.y, b.cell.y + b.footprint.y + 1):
		for vx in range(b.cell.x, b.cell.x + b.footprint.x + 1):
			lo = minf(lo, td.vertex_height(vx, vz))
			hi = maxf(hi, td.vertex_height(vx, vz))
	return hi - lo


func test_start_building_on_a_slope_stands_level() -> void:
	var w: Dictionary = _make_world(0.4, 80)
	var cell: Vector2i = Vector2i(60, 60)
	check(w.commands.can_place_at(cell, Hut.FOOTPRINT), "the sloped plot is a valid plot")
	var hut: Building = w.building_manager.place_start(HUT_SCENE, w.tribe, cell)
	check(hut != null and not hut.under_construction, "the start hut stands finished")
	check(_footprint_spread(w.td, hut) < 0.01,
		"its foundation is level (spread %.3f m)" % _footprint_spread(w.td, hut))
	check(absf(hut.position.y - hut.flatten_target) < 0.001, "the hut sits on the levelled ground")
	check(w.nav.is_cell_walkable(hut.entrance_cell()), "its doorway is walkable")
	check(hut.health == hut.max_health, "full health, no site HP left over")
	check(hut._flatten_remaining.is_empty(), "no grading duty left")
	_free_world(w)


## The old pre-built path (save games) keeps the terrain as it is.
func test_plain_pre_built_keeps_the_terrain() -> void:
	var w: Dictionary = _make_world(0.4, 80)
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(60, 60), 0, true)
	check(_footprint_spread(w.td, hut) > 1.0, "place(..., pre_built) does not grade")
	_free_world(w)


## A start building whose door faces a hang gets the ramp a worker crew would
## have dug: the door is reachable from the plain.
func test_start_building_at_a_hang_has_a_reachable_door() -> void:
	var w: Dictionary = _make_world(2.0, 65)
	var nav: NavGrid = w.nav
	var cell: Vector2i = Vector2i(60, 64)
	check(w.commands.can_place_at(cell, Balance.AIRSHIP_WHARF_FOOTPRINT, 2),
		"the wharf plot at the hang is valid")
	var wharf: Building = w.building_manager.place_start(WHARF_SCENE, w.tribe, cell, 2)
	check(not wharf.under_construction, "the start wharf stands finished")
	check(_footprint_spread(w.td, wharf) < 0.01, "its foundation is level")
	var e: Vector2i = wharf.entrance_cell()
	check(nav.is_cell_walkable(e), "the doorway is walkable")
	var route: PackedVector3Array = nav.find_path(
		nav.cell_to_world(Vector2i(58, 76)), nav.cell_to_world(e))
	check(not route.is_empty() and nav.world_to_cell(route[route.size() - 1]) == e,
		"the doorway is reachable from the plain")
	check(Building.approach_cell_for(nav, wharf.cell, wharf.footprint, wharf.orientation) == e,
		"workers serve the building at its door")
	_free_world(w)


func _living_shamans(w: Dictionary) -> int:
	var count: int = 0
	for u in w.unit_manager.units:
		if is_instance_valid(u) and u.unit_kind() == &"shaman" and u.state != Unit.State.DEAD:
			count += 1
	return count


func test_shaman_comes_out_of_the_circle_at_the_start() -> void:
	var w: Dictionary = _make_world()
	var site: ReincarnationSite = w.building_manager.place_start(
		SITE_SCENE, w.tribe, Vector2i(60, 60)) as ReincarnationSite
	w.unit_manager.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(70, 70)))
	site.summon_shaman()
	check(_living_shamans(w) == 0, "no shaman in the very first frame")
	check(site.respawn_pending, "the circle counts down to her arrival")
	check(absf(site.respawn_remaining() - Balance.SHAMAN_START_SPAWN_DELAY) < 0.001,
		"after SHAMAN_START_SPAWN_DELAY, not the full respawn time")
	var t: float = 0.0
	while t < Balance.SHAMAN_START_SPAWN_DELAY - 0.5:
		w.building_manager.tick(TICK)
		t += TICK
	check(_living_shamans(w) == 0, "not before the delay is up")
	check(site._level_started, "the ground around the circle is levelled first")
	while t < Balance.SHAMAN_START_SPAWN_DELAY + 0.5:
		w.building_manager.tick(TICK)
		t += TICK
	check(_living_shamans(w) == 1, "then exactly one shaman appears")
	var shaman: Unit = w.tribe.shaman
	check(shaman != null, "she is the tribe's shaman")
	if shaman != null:
		var d: float = Vector2(shaman.position.x - site.center_world().x,
			shaman.position.z - site.center_world().z).length()
		check(d < 6.0, "at the circle (%.1f m)" % d)
	for i in range(100):
		w.building_manager.tick(TICK)
	check(_living_shamans(w) == 1, "and never a second one")
	_free_world(w)


## The stuck walkers of 2026-12-12: within 2.5 m units step straight at their
## point, and beside a graded doorway that line often crosses a cell too steep to
## enter. They stood there for good; now they walk the path around it.
func test_short_approach_walks_around_a_blocked_cell() -> void:
	var w: Dictionary = _make_world()
	var nav: NavGrid = w.nav
	nav.fill_solid_region(Rect2i(Vector2i(60, 61), Vector2i.ONE), true)
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, nav.cell_to_world(Vector2i(60, 62)))
	var dest: Vector3 = nav.cell_to_world(Vector2i(60, 60))
	check(brave.position.distance_to(dest) < Unit.COMBAT_DIRECT_RANGE,
		"the point lies within the direct range")
	for i in range(100):
		brave._approach(dest, TICK)
		UnitManager.game_ms += int(TICK * 1000.0)
	var d: float = Vector2(brave.position.x - dest.x, brave.position.z - dest.z).length()
	check(d < 0.3, "the brave got round the blocked cell (%.2f m left)" % d)
	check(nav.is_cell_walkable(nav.world_to_cell(brave.position)), "and stands on walkable ground")
	_free_world(w)
