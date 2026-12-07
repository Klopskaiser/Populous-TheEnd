extends TestBase

## Lava avoidance in pathfinding (user spec 2026-12-07): molten lava marks its
## cells as hazards on the NavGrid. They stay walkable but cost
## Balance.LAVA_PATH_WEIGHT times as much, so A* goes around where it can and
## crosses only when there is no other way; walking units re-plan when new lava
## appears on their route ahead.

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


## Cell indices of the rect (z * size + x).
func _rect_cells(nav: NavGrid, r: Rect2i) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			out.append(z * nav.terrain.size + x)
	return out


func _hazard_cells_on(nav: NavGrid, path: PackedVector3Array) -> int:
	var n: int = 0
	for p in path:
		if nav.is_hazard_cell(nav.world_to_cell(p)):
			n += 1
	return n


func test_path_goes_around_lava_when_there_is_a_way() -> void:
	var nav: NavGrid = NavGrid.new(_flat_terrain())
	# Lava band across the direct line, with open ground at both ends.
	nav.replace_hazard_cells(PackedInt32Array(), _rect_cells(nav, Rect2i(62, 44, 5, 41)))
	var path: PackedVector3Array = nav.find_path(
		nav.cell_to_world(Vector2i(40, 64)), nav.cell_to_world(Vector2i(90, 64)))
	check(path.size() > 0, "detour: a path exists")
	check(_hazard_cells_on(nav, path) == 0, "detour: the path does not touch the lava")
	check(nav.is_cell_walkable(Vector2i(64, 64)), "lava cells stay walkable")


func test_path_crosses_lava_when_there_is_no_other_way() -> void:
	var nav: NavGrid = NavGrid.new(_flat_terrain())
	nav.replace_hazard_cells(PackedInt32Array(), _rect_cells(nav, Rect2i(62, 0, 3, 128)))
	var path: PackedVector3Array = nav.find_path(
		nav.cell_to_world(Vector2i(40, 64)), nav.cell_to_world(Vector2i(90, 64)))
	check(path.size() > 0, "no way around: the target stays reachable")
	if path.size() > 0:
		check(nav.world_to_cell(path[path.size() - 1]) == Vector2i(90, 64),
			"no way around: the path reaches the target")
	var crossed: int = _hazard_cells_on(nav, path)
	check(crossed > 0 and crossed <= 4,
		"no way around: the path crosses the lava straight (%d cells)" % crossed)


func test_hazard_refcount_and_release() -> void:
	var nav: NavGrid = NavGrid.new(_flat_terrain())
	var cells: PackedInt32Array = _rect_cells(nav, Rect2i(60, 60, 2, 2))
	var v0: int = nav.hazard_version
	nav.replace_hazard_cells(PackedInt32Array(), cells)
	nav.replace_hazard_cells(PackedInt32Array(), cells)
	check(nav.hazard_version == v0 + 1, "only a real change bumps the version")
	nav.replace_hazard_cells(cells, PackedInt32Array())
	check(nav.is_hazard_cell(Vector2i(60, 60)), "overlapping lava keeps the cell hazardous")
	nav.replace_hazard_cells(cells, PackedInt32Array())
	check(not nav.is_hazard_cell(Vector2i(60, 60)), "last lava gone: cell is safe again")
	var path: PackedVector3Array = nav.find_path(
		nav.cell_to_world(Vector2i(50, 60)), nav.cell_to_world(Vector2i(70, 60)))
	check(path.size() == 21, "weights restored: straight path again (%d)" % path.size())


func test_lava_surge_registers_and_releases_its_cells() -> void:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [Tribe.new(0)] as Array[Tribe])
	var surge: LavaSurge = LavaSurge.new()
	surge.setup(nav.cell_to_world(Vector2i(64, 64)), um, td, 3.0)
	surge.lifetime = 2.0
	for i in range(5):
		surge.tick(0.1)
	check(nav.is_hazard_cell(Vector2i(64, 64)), "molten surge marks its centre")
	check(not nav.is_hazard_cell(Vector2i(80, 64)), "far cells stay safe")
	for i in range(20):
		surge.tick(0.1)
	check(surge.done, "surge ran out")
	check(not nav.is_hazard_cell(Vector2i(64, 64)), "ended surge released its cells")
	surge.free()
	um.free()


func test_lava_flow_registers_molten_segments() -> void:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [Tribe.new(0)] as Array[Tribe])
	var flow: LavaFlow = LavaFlow.new()
	flow.setup(nav.cell_to_world(Vector2i(64, 64)), Vector3(1, 0, 0), um, td)
	for i in range(5):
		flow.tick(0.1)
	check(nav.is_hazard_cell(Vector2i(64, 64)), "molten flow marks its segments")
	flow.free()
	check(not nav.is_hazard_cell(Vector2i(64, 64)), "freed flow released its cells")
	um.free()


func test_walking_unit_replans_around_new_lava() -> void:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [Tribe.new(0)] as Array[Tribe])
	var brave: Unit = um.spawn_unit(BRAVE_SCENE, 0, nav.cell_to_world(Vector2i(58, 64)))
	brave.set_path(nav.find_path(brave.position, nav.cell_to_world(Vector2i(90, 64))))
	check(brave.state == Unit.State.MOVE, "brave walks east")
	# Lava pours across the route a few metres ahead.
	nav.replace_hazard_cells(PackedInt32Array(), _rect_cells(nav, Rect2i(62, 50, 4, 29)))
	for i in range(10):
		brave.tick(0.1)
	var route: PackedVector3Array = brave.get_remaining_path()
	check(route.size() > 0, "replan: still on the way")
	check(_hazard_cells_on(nav, route) == 0, "replan: the new route avoids the lava")
	if route.size() > 0:
		check(nav.world_to_cell(route[route.size() - 1]) == Vector2i(90, 64),
			"replan: same destination")
	um.free()


func test_path_worker_honours_lava_weights() -> void:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var worker: PathWorker = PathWorker.new(
		Rect2i(0, 0, td.size, td.size),
		Vector2(TerrainData.CELL_SIZE, TerrainData.CELL_SIZE),
		AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES,
		nav.solid_snapshot(), td.size)
	nav.path_worker = worker
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [Tribe.new(0)] as Array[Tribe])
	um.path_worker = worker
	nav.replace_hazard_cells(PackedInt32Array(), _rect_cells(nav, Rect2i(62, 44, 5, 41)))
	var brave: Unit = um.spawn_unit(BRAVE_SCENE, 0, nav.cell_to_world(Vector2i(40, 64)))
	brave.order_move(nav.cell_to_world(Vector2i(90, 64)))
	var waited: int = 0
	while brave._pending_target != Vector3.INF and waited < 1000:
		um._drain_path_queue()
		OS.delay_msec(4)
		waited += 4
	var route: PackedVector3Array = brave.get_remaining_path()
	check(route.size() > 0, "worker: path applied")
	check(_hazard_cells_on(nav, route) == 0, "worker: async path avoids the lava")
	worker.stop()
	nav.path_worker = null
	um.path_worker = null
	um.free()
