extends SceneTree

## MAP FLORA — ferns, thorn thickets and mushrooms of the skirmish maps (MapFlora): plans of
## all maps and stills of the chosen ones (NOT part of the suite).
##   godot --path . -s res://tests/diag_map_flora.gd -- <output dir> [map id ...]
## Without --headless. Without map ids only the plans are drawn.
##
## plan_<map>   the map from above, 4 px per cell: height bands, trees dark green, ferns
##              light green, thorn bushes red, mushrooms orange, bases white
## <map>_farn / _dornen / _pilze        the thickest spot of each kind at the default zoom
## <map>_farn_nah / ...                 the same from close by
## The console prints the counts and whether every base still reaches the others.

const PITCH_DEG: float = 55.0
const SEED: int = 7
const TRIBES: int = 4

var _out_dir: String = "user://map_flora"
var _camera: Camera3D = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	root.size = Vector2i(1600, 900)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.025, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.75
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	root.add_child(world_env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	root.add_child(sun)
	_camera = Camera3D.new()
	_camera.far = 2000.0
	root.add_child(_camera)
	_camera.make_current()
	_run(args.slice(1))


func _run(chosen: PackedStringArray) -> void:
	await process_frame
	for map_id in MapGenerator.map_ids():
		var td: TerrainData = MapGenerator.create_terrain(map_id, SEED)
		var nav: NavGrid = NavGrid.new(td)
		var stage: Node3D = Node3D.new()
		root.add_child(stage)
		var trees: TreeManager = TreeManager.new()
		trees.set_physics_process(false)
		stage.add_child(trees)
		trees.setup(td, nav)
		var area: float = float(td.size * td.size) / float(MapGenerator.STANDARD_SIZE * MapGenerator.STANDARD_SIZE)
		trees.spawn_trees(int(60.0 * area), SEED)
		trees.spawn_groves(int(round(float(Balance.TREE_GROVES_PER_STANDARD_MAP) * area)))
		trees.spawn_palm_groves(int(round(float(Balance.TREE_PALM_GROVES_PER_STANDARD_MAP) * area)))
		var anchors: Array[Vector2i] = MapGenerator.spawn_anchors(td, map_id, TRIBES)
		var joined: Array[bool] = _joined(nav, anchors)
		var t0: int = Time.get_ticks_usec()
		var flora: Vector2i = MapFlora.plant(map_id, trees, anchors, SEED)
		var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
		var look: WorldLook = WorldLook.for_map(map_id)
		var shrooms: Array[Array] = GroundDecor.mushroom_list(td, SEED, look.mushroom_density, look.mushroom_zones)
		print("%-13s %4d Bäume, %3d Farne (höchstens %d), %2d Dornbüsche, %2d Pilzgruppen, %.0f ms, Wege %s" % [
			map_id, trees.tree_count(), flora.x, trees.fern_cap(), flora.y, shrooms.size(), ms,
			"unverändert" if _joined(nav, anchors) == joined else "GEÄNDERT"])
		_plan(map_id, td, trees, shrooms, anchors)
		if map_id in chosen:
			await _stills(map_id, td, trees, shrooms, look, stage)
		stage.queue_free()
		await process_frame
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


## Which bases reach the first one on foot.
func _joined(nav: NavGrid, anchors: Array[Vector2i]) -> Array[bool]:
	var out: Array[bool] = []
	for a in anchors:
		out.append(nav.same_island(nav.cell_to_world(anchors[0]), nav.cell_to_world(a)))
	return out


func _plan(map_id: String, td: TerrainData, trees: TreeManager, shrooms: Array[Array],
		anchors: Array[Vector2i]) -> void:
	var k: int = 4 if td.size <= 144 else (2 if td.size > 288 else 3)
	var img: Image = Image.create(td.size * k, td.size * k, false, Image.FORMAT_RGB8)
	for z in range(td.size):
		for x in range(td.size):
			var c: Vector2i = Vector2i(x, z)
			var col: Color = Color.BLACK
			if td.in_disc(c):
				var h: float = td.cell_height(c)
				col = Color(0.15, 0.3, 0.6) if h <= TerrainData.SEA_LEVEL else (
					Color(0.75, 0.68, 0.45) if td.is_sand(c) else (
					Color(0.38, 0.5, 0.28) if td.is_grass(c) else Color(0.5, 0.5, 0.5)))
				if h > TerrainData.SEA_LEVEL and not td.is_walkable(c):
					col = col.darkened(0.4)
			img.fill_rect(Rect2i(c * k, Vector2i(k, k)), col)
	for tree in trees.trees:
		var c: Vector2i = trees.tree_cell(tree)
		match tree.type:
			TreeResource.TreeType.FERN:
				img.fill_rect(Rect2i(c * k, Vector2i(k, k)), Color(0.6, 1.0, 0.2))
			TreeResource.TreeType.THORN:
				img.fill_rect(Rect2i((c - Vector2i.ONE) * k, Vector2i(k, k) * 3), Color(0.85, 0.1, 0.1))
			_:
				img.fill_rect(Rect2i(c * k, Vector2i(k, k)), Color(0.05, 0.22, 0.05))
	for m in shrooms:
		img.fill_rect(Rect2i(Vector2i(int(m[1]), int(m[2])) * k, Vector2i(k, k)), Color(1.0, 0.55, 0.1))
	for a in anchors:
		img.fill_rect(Rect2i((a - Vector2i(2, 2)) * k, Vector2i(k, k) * 4), Color.WHITE)
	img.save_png(_out_dir.path_join("plan_%s.png" % map_id))


func _stills(map_id: String, td: TerrainData, trees: TreeManager, shrooms: Array[Array],
		look: WorldLook, stage: Node3D) -> void:
	var terrain: Terrain = Terrain.new()
	terrain.look = look
	terrain.build(td)
	stage.add_child(terrain)
	var decor: GroundDecor = GroundDecor.new()
	decor.mushroom_density = look.mushroom_density
	decor.mushroom_zones = look.mushroom_zones
	stage.add_child(decor)
	decor.setup(td, terrain, null, SEED)
	decor.build_all_now()
	var spots: Dictionary = {"farn": [], "dornen": [], "pilze": []}
	for tree in trees.trees:
		if tree.type == TreeResource.TreeType.FERN:
			spots["farn"].append(tree.position)
		elif tree.type == TreeResource.TreeType.THORN:
			spots["dornen"].append(tree.position)
	for m in shrooms:
		spots["pilze"].append(Vector3(m[1], td.get_height(m[1], m[2]), m[2]))
	for key: String in spots:
		var at: Vector3 = _thickest(spots[key])
		if at == Vector3.INF:
			continue
		var post: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.14, 1.44, 0.14)
		post.mesh = box
		post.position = at + Vector3(1.8, 0.72, 1.8)
		stage.add_child(post)
		_aim(at, 45.0)
		await _shot("%s_%s" % [map_id, key])
		_aim(at, 14.0)
		await _shot("%s_%s_nah" % [map_id, key])


func _thickest(list: Array) -> Vector3:
	var best: Vector3 = Vector3.INF
	var best_n: int = 0
	for p: Vector3 in list:
		var n: int = 0
		for q: Vector3 in list:
			if p.distance_to(q) < 14.0:
				n += 1
		if n > best_n:
			best_n = n
			best = p
	return best


func _aim(pivot: Vector3, boom: float) -> void:
	var pitch: float = deg_to_rad(PITCH_DEG)
	_camera.look_at_from_position(
		pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


func _shot(shot_name: String) -> void:
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out_dir.path_join(shot_name + ".png"))
