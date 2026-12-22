extends SceneTree

## Where does the forest stop growing by itself, and what do more trees cost? (Question
## of 2026-12-22: is the fixed cap of 1000 trees right for every map?) NOT part of the suite.
##   godot --path . --headless -s res://tests/benchmark_tree_cap.gd [-- <map id> ...]   growth
##   godot --path . -s res://tests/benchmark_tree_cap.gd -- render            frame time
##
## Growth: every skirmish map with its start trees, 60 minutes without anyone felling, once
## with its cap (MapGenerator.max_trees) and once without any. Printed per map: ground trees
## can stand on, trees after 10/20/40/60 minutes, ferns, milliseconds per simulation tick
## after 10 minutes (growing) and at the end, mean and worst of 300.

const SEED: int = 7
const MINUTES: Array[int] = [10, 20, 40, 60]


class Uncapped extends TreeManager:
	func has_room_for(type: TreeResource.TreeType) -> bool:
		return super.has_room_for(type) if type == TreeResource.TreeType.FERN else true

	func has_room_at(type: TreeResource.TreeType, _c: Vector2i) -> bool:
		return has_room_for(type)


func _init() -> void:
	if OS.get_cmdline_user_args().has("render"):
		_render()
		return
	for map_id in MapGenerator.map_ids():
		if OS.get_cmdline_user_args().size() > 0 and not map_id in OS.get_cmdline_user_args():
			continue
		for free: bool in [false, true]:
			var td: TerrainData = MapGenerator.create_terrain(map_id, SEED)
			var tm: TreeManager = _forest(map_id, td, Uncapped.new() if free else TreeManager.new())
			var ground: int = 0
			for z in range(td.size):
				for x in range(td.size):
					if td.is_walkable(Vector2i(x, z)):
						ground += 1
			var counts: Array[String] = ["%d" % tm.tree_count()]
			var early: String = ""
			for m in range(1, MINUTES.back() + 1):
				for i in range(12):
					tm.tick(5.0)
				if m in MINUTES:
					counts.append("%d" % tm.tree_count())
				if m == 10:
					early = _ticks(tm)
			print("%-13s %6d Zellen  %s  Start/%s min: %s  (%.1f %% belegt)  Farne %d  Takt nach 10 min %s, am Ende %s" % [
				map_id, ground, "ohne Grenze" if free else "Grenze %4d" % tm.max_trees,
				"/".join(MINUTES.map(func(v: int) -> String: return str(v))),
				" ".join(counts), 100.0 * tm.tree_count() / ground, tm.fern_count(), early, _ticks(tm)])
			if not free:
				_queries(map_id, td, tm)
			tm.free()
	quit()


## What the AI, the minimap and the spells ask of a full forest.
func _queries(map_id: String, td: TerrainData, tm: TreeManager) -> void:
	var at: Vector3 = tm.nav_grid.cell_to_world(MapGenerator.spawn_anchors(td, map_id, 4)[0])
	var asked: Dictionary = {
		"Haine": func() -> void: tm.grove_candidates(at, 7),
		"nächster Baum": func() -> void: tm.nearest_tree(at),
		"Minimapbild": func() -> void: Minimap.tree_image(tm.trees, 220, float(td.size), true),
		"Brand 5 m": func() -> void: tm.ignite_in_radius(at + Vector3(0.0, 900.0, 0.0), 5.0),
	}
	var line: String = ""
	for what: String in asked:
		var t0: int = Time.get_ticks_usec()
		for i in range(5):
			asked[what].call()
		line += "  %s %.2f ms" % [what, float(Time.get_ticks_usec() - t0) / 5000.0]
	print("    " + line)


func _ticks(tm: TreeManager) -> String:
	var sum: int = 0
	var worst: int = 0
	for i in range(300):
		var t0: int = Time.get_ticks_usec()
		tm.tick(1.0 / 30.0)
		var us: int = Time.get_ticks_usec() - t0
		sum += us
		worst = maxi(worst, us)
	return "%.2f ms (höchstens %.2f)" % [float(sum) / 300000.0, float(worst) / 1000.0]


func _forest(map_id: String, td: TerrainData, tm: TreeManager) -> TreeManager:
	tm.set_physics_process(false)
	root.add_child(tm)
	tm.setup(td, NavGrid.new(td))
	tm.set_max_trees(MapGenerator.max_trees(map_id))
	var area: float = float(td.size * td.size) / float(MapGenerator.STANDARD_SIZE * MapGenerator.STANDARD_SIZE)
	var bonus: float = Balance.SMALL_MAP_WOOD_BONUS if td.size <= Balance.SMALL_MAP_MAX_SIZE else 1.0
	tm.spawn_trees(int(60.0 * area * bonus), SEED)
	tm.spawn_groves(int(round(float(Balance.TREE_GROVES_PER_STANDARD_MAP) * area * bonus)))
	tm.spawn_palm_groves(int(round(float(Balance.TREE_PALM_GROVES_PER_STANDARD_MAP) * area * bonus)))
	MapFlora.plant(map_id, tm, MapGenerator.spawn_anchors(td, map_id, 4), SEED)
	return tm


## Frame time over a 432 map with more and more full-grown trees, from the default zoom and
## from the far one, sun shadows on.
func _render() -> void:
	await process_frame
	root.size = Vector2i(1600, 900)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	root.add_child(sun)
	var camera: Camera3D = Camera3D.new()
	camera.far = 2000.0
	root.add_child(camera)
	camera.make_current()
	var td: TerrainData = MapGenerator.create_terrain("kontinent", SEED)
	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	root.add_child(terrain)
	var tm: TreeManager = TreeManager.new()
	tm.set_physics_process(false)
	root.add_child(tm)
	tm.setup(td, NavGrid.new(td))
	for count: int in [0, 1000, 4000, 8000]:
		if count > 0:
			tm.spawn_trees(count - tm.trees.size(), SEED + count)
			for tree in tm.trees:
				tree.set_stage(tree.max_stage())
		var line: String = "%4d Bäume:" % tm.trees.size()
		for boom: float in [45.0, 117.0]:
			var pivot: Vector3 = Vector3(130.0, 6.0, 170.0)
			var pitch: float = deg_to_rad(55.0)
			camera.look_at_from_position(pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)
			for i in range(60):
				await process_frame
			var t0: int = Time.get_ticks_usec()
			for i in range(240):
				await process_frame
			line += "  Zoom %3.0f: %.2f ms" % [boom, float(Time.get_ticks_usec() - t0) / 240000.0]
		print(line)
	quit()
