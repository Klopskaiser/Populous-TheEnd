extends SceneTree

## TREE MODELS — renders the fir, the leaf tree, the bamboo and the palm from
## tools/gebaeude/gebaeude_bauen.py (assets/models/trees) to PNG stills (NOT part of
## the suite). After rebuilding the models run `--headless --import` once, then:
##   godot --path . -s res://tests/diag_tree_models.gd -- <output dir>
## WITHOUT --headless (it needs a real renderer). Without an output dir the stills
## land in user://tree_models/.
##
## Stills (camera like the game: pitch -55 degrees):
##   1_baeume    one row per type (fir, leaf, bamboo, palm) in every growth stage, left to
##               right, plus a small grove of each at full size; 1.44 m posts (a unit
##               sprite) for scale
##   2_tanne, 3_laub, 4_bambus, 7_palme   close-ups of a lone full-grown tree, from the side
##   8_varianten the two looks each of bamboo, palm and fern side by side
##   5_standard  the game's default zoom (CameraRig boom 45)
##   6_standard_ausschnitt  the groves cut out and blown up 3x (nearest)

const PITCH_DEG: float = 55.0
const UNIT_HEIGHT: float = 1.44
const GROUND: float = 5.0

var _out_dir: String = "user://tree_models"
var _camera: Camera3D = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	root.size = Vector2i(1600, 900)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.6, 0.8)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.7
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	root.add_child(world_env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	sun.shadow_enabled = true
	root.add_child(sun)
	_camera = Camera3D.new()
	_camera.far = 2000.0
	root.add_child(_camera)
	_camera.make_current()
	_run()


func _run() -> void:
	await process_frame
	var td: TerrainData = TerrainData.new()
	for vz in range(td.size + 1):
		for vx in range(td.size + 1):
			td.set_vertex_height(vx, vz, GROUND)
	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	root.add_child(terrain)

	var types: Array = [TreeResource.TreeType.STANDARD, TreeResource.TreeType.LEAF,
		TreeResource.TreeType.BAMBOO, TreeResource.TreeType.PALM]
	var full: Array[Vector3] = []
	for row in range(types.size()):
		var z: float = 20.0 + 8.0 * float(row)
		var t: TreeResource.TreeType = types[row]
		var top: int = int(Balance.TREE_TYPE_PARAMS[t].max_stage)
		for s in range(top + 1):
			_tree(t, Vector3(30.0 + 3.4 * float(s), GROUND, z), s)
		# grove: tightly packed like the map generator's groves
		var step: float = 2.0 if t == TreeResource.TreeType.BAMBOO else 3.0
		for i in range(3):
			for j in range(2):
				_tree(t, Vector3(46.0 + step * float(i) + 0.5 * float(j), GROUND,
					z - 0.8 + step * 0.8 * float(j)), top)
		_post(Vector3(28.5, GROUND, z))
		# units standing in and right behind the grove (how much does it hide?)
		_post(Vector3(46.0 + step * 1.5, GROUND, z - 0.2))
		_post(Vector3(46.0 + step * 0.5, GROUND, z - 2.0))
		# a lone full-grown tree for the close-up, far from the rest (nothing in the way)
		var lone: Vector3 = Vector3(14.0, GROUND, 30.0 + 10.0 * float(row))
		_tree(t, lone, top)
		_post(lone + Vector3(1.6, 0.0, 0.0))
		full.append(lone)

	_aim(Vector3(42.0, GROUND, 34.0), 40.0)
	await _wait(0.5)
	await _shot("1_baeume")
	var names: Array[String] = ["2_tanne", "3_laub", "4_bambus", "7_palme"]
	for i in range(names.size()):
		var at: Vector3 = full[i] + Vector3(0.0, 2.2, 0.0)
		_camera.look_at_from_position(at + Vector3(2.4, 2.8, 8.4), at, Vector3.UP)
		await _wait(0.15)
		await _shot(names[i])
	var x: float = 64.0
	for t: TreeResource.TreeType in [TreeResource.TreeType.BAMBOO, TreeResource.TreeType.PALM,
			TreeResource.TreeType.FERN]:
		for look: String in Balance.TREE_TYPE_PARAMS[t].variants:
			_look(t, look, Vector3(x, GROUND, 60.0))
			x += 3.4
	_post(Vector3(62.4, GROUND, 60.0))
	var mid: Vector3 = Vector3(72.5, GROUND + 1.8, 60.0)
	_camera.fov = 34.0
	_camera.look_at_from_position(mid + Vector3(0.0, 9.0, 20.0), mid, Vector3.UP)
	await _wait(0.15)
	await _shot("8_varianten")
	_camera.fov = 75.0
	_aim(Vector3(42.0, GROUND, 32.0), 45.0)
	await _wait(0.15)
	await _shot("5_standard", _camera.unproject_position(Vector3(50.0, GROUND, 32.0)))
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


func _tree(t: TreeResource.TreeType, at: Vector3, stage: int) -> void:
	var tree: TreeResource = TreeResource.new()
	tree.type = t
	tree.position = at
	root.add_child(tree)
	tree.set_stage(stage)


## A full-grown tree showing the model `look`: built on a cell that picks it, then moved.
func _look(t: TreeResource.TreeType, look: String, at: Vector3) -> void:
	var tree: TreeResource = TreeResource.new()
	tree.type = t
	while tree.model_path() != look:
		tree.position.x += 1.0
	root.add_child(tree)
	tree.set_stage(int(Balance.TREE_TYPE_PARAMS[t].max_stage))
	tree.position = at


## A thin post as tall as a unit sprite, standing on `foot`.
func _post(foot: Vector3) -> void:
	var post: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.12, UNIT_HEIGHT, 0.12)
	post.mesh = box
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.9, 0.2)
	post.material_override = mat
	post.position = foot + Vector3(0.0, UNIT_HEIGHT * 0.5, 0.0)
	root.add_child(post)


func _aim(pivot: Vector3, boom: float) -> void:
	var pitch: float = deg_to_rad(PITCH_DEG)
	var back: Vector3 = Vector3(0.0, sin(pitch), cos(pitch))
	_camera.look_at_from_position(pivot + back * boom, pivot, Vector3.UP)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String, crop_centre: Vector2 = Vector2(-1.0, -1.0)) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png(_out_dir.path_join(shot_name + ".png"))
	if crop_centre.x < 0.0:
		return
	var size: Vector2i = Vector2i(400, 260)
	var corner: Vector2i = (Vector2i(crop_centre) - size / 2).clamp(
		Vector2i.ZERO, img.get_size() - size)
	var cut: Image = img.get_region(Rect2i(corner, size))
	cut.resize(size.x * 3, size.y * 3, Image.INTERPOLATE_NEAREST)
	cut.save_png(_out_dir.path_join("6_standard_ausschnitt.png"))
