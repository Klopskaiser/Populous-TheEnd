extends SceneTree

## GROUND DECORATION LOOK — renders the grass tufts, the field stones, the dunes of
## the terrain shader and the palms on the beach to PNG stills (NOT part of the suite).
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens for a few
## seconds and closes itself):
##   godot --path . -s res://tests/diag_ground_decor_look.gd -- <output dir> [map id]
## Without an output dir the stills land in user://ground_decor/.
##
## Stills (camera like the game: pitch -55 degrees; yellow posts are 1.44 m, a unit):
##   1_strand_standard   the coast at the game's default zoom (boom 45): dunes, palms
##   2_strand_nah        the same beach from close by (boom 16)
##   3_wiese_standard    a grass patch at the default zoom
##   4_wiese_nah         the same patch from close by, a burnt strip across it
##   5_weit              the far zoom (boom 117) over the island
##   6_fels              the rock band: stones
## The console prints the tuft and stone counts and the frame time with and
## without the decoration.

const PITCH_DEG: float = 55.0
const SEED: int = 7
const UNIT_HEIGHT: float = 1.44

var _out_dir: String = "user://ground_decor"
var _map_id: String = MapGenerator.DEFAULT_MAP
var _camera: Camera3D = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	if args.size() > 1:
		_map_id = args[1]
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
	_run()


func _run() -> void:
	await process_frame
	var td: TerrainData = MapGenerator.create_terrain(_map_id, SEED)
	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	root.add_child(terrain)
	var nav: NavGrid = NavGrid.new(td)
	var trees: TreeManager = TreeManager.new()
	trees.set_physics_process(false)
	root.add_child(trees)
	trees.setup(td, nav)
	var area: float = float(td.size * td.size) / float(MapGenerator.STANDARD_SIZE * MapGenerator.STANDARD_SIZE)
	trees.spawn_trees(int(72.0 * area), SEED)
	trees.spawn_groves(int(round(float(Balance.TREE_GROVES_PER_STANDARD_MAP) * area)))
	trees.spawn_palm_groves(int(round(float(Balance.TREE_PALM_GROVES_PER_STANDARD_MAP) * area)))
	var palms: int = 0
	for tree: TreeResource in trees.trees:
		if tree.type == TreeResource.TreeType.PALM:
			palms += 1
	print("trees: %d, of them palms: %d" % [trees.trees.size(), palms])

	var decor: GroundDecor = GroundDecor.new()
	root.add_child(decor)
	decor.setup(td, terrain, null, SEED)
	decor.build_all_now()
	print("decor: ", decor.stats())

	var beach: Vector3 = _find_ground(td, func(c: Vector2i) -> bool: return td.is_sand(c), 5)
	var meadow: Vector3 = _find_grass(td, decor)
	var rock: Vector3 = _find_ground(td, func(c: Vector2i) -> bool:
		return td.cell_height(c) >= TerrainData.GRASS_MAX and td.is_walkable(c), 3)
	for spot: Vector3 in [beach, meadow, rock]:
		_post(spot + Vector3(1.0, 0.0, 0.5), td)
		_post(spot + Vector3(-2.5, 0.0, -1.5), td)
	# A burnt strip across the meadow: the grass lies flat on it.
	for i in range(-6, 7):
		td.scorch_disc(meadow.x + float(i), meadow.z + 3.0, 1.6)

	_aim(beach, 45.0)
	await _wait(0.6)
	await _shot("1_strand_standard")
	_aim(beach, 16.0)
	await _wait(0.2)
	await _shot("2_strand_nah")
	_aim(meadow, 45.0)
	await _wait(0.2)
	await _shot("3_wiese_standard")
	_aim(meadow, 16.0)
	await _wait(0.2)
	await _shot("4_wiese_nah")
	var c: float = td.disc_center()
	_aim(Vector3(c, 5.0, c), 117.0)
	await _wait(0.2)
	await _shot("5_weit")
	_aim(rock, 30.0)
	await _wait(0.2)
	await _shot("6_fels")

	# Frame time with and without the decoration, at the far zoom (everything on screen).
	_aim(Vector3(c, 5.0, c), 117.0)
	var with_decor: float = await _frame_ms()
	decor.visible = false
	var without: float = await _frame_ms()
	print("frame at the far zoom: %.2f ms with decoration, %.2f ms without" % [with_decor, without])
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


## Mean frame time over 60 frames, in milliseconds (vsync off for the measurement).
func _frame_ms() -> float:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in range(10):
		await process_frame
	var t0: int = Time.get_ticks_usec()
	for i in range(60):
		await process_frame
	return float(Time.get_ticks_usec() - t0) / 60000.0


## Centre of the cell that has the most matching cells within `radius` around it
## (a coarse scan), so the still sits in the middle of a beach or a rock field.
func _find_ground(td: TerrainData, wanted: Callable, radius: int) -> Vector3:
	var best: Vector2i = TerrainData.center_cell(td)
	var best_score: int = -1
	for z in range(radius, td.size - radius, 3):
		for x in range(radius, td.size - radius, 3):
			var score: int = 0
			for dz in range(-radius, radius + 1, 2):
				for dx in range(-radius, radius + 1, 2):
					if wanted.call(Vector2i(x + dx, z + dz)):
						score += 1
			if score > best_score:
				best_score = score
				best = Vector2i(x, z)
	var wx: float = float(best.x) + 0.5
	var wz: float = float(best.y) + 0.5
	return Vector3(wx, td.get_height(wx, wz), wz)


## Centre of the densest grass patch.
func _find_grass(td: TerrainData, _decor: GroundDecor) -> Vector3:
	return _find_ground(td, func(c: Vector2i) -> bool:
		return GroundDecor.grass_count(td, c, SEED) >= 2, 6)


func _post(foot: Vector3, td: TerrainData) -> void:
	var post: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.14, UNIT_HEIGHT, 0.14)
	post.mesh = box
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.9, 0.2)
	post.material_override = mat
	post.position = Vector3(foot.x, td.get_height(foot.x, foot.z) + UNIT_HEIGHT * 0.5, foot.z)
	root.add_child(post)


func _aim(pivot: Vector3, boom: float) -> void:
	var pitch: float = deg_to_rad(PITCH_DEG)
	_camera.look_at_from_position(
		pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out_dir.path_join(shot_name + ".png"))
