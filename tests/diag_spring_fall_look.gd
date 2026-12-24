extends SceneTree

## WASSERFALL DER FURTWACHT ALS BILDER (2026-12-23), NICHT Teil der Suite: der Berg mit der
## Quelle, der Fall aus der Spielkamera und nah, dazu die ganze Welt von oben.
##
##   godot --path . -s res://tests/diag_spring_fall_look.gd -- <Ausgabeordner>
##
## Ohne --headless, rund zehn Sekunden.

var _out: String = "user://spring_fall"
var _camera: Camera3D = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1280, 800)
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
	root.add_child(sun)
	_camera = Camera3D.new()
	_camera.far = 2000.0
	root.add_child(_camera)
	_camera.make_current()
	_run()


func _run() -> void:
	await process_frame
	var td: TerrainData = MapGenerator.create_terrain(WorldFurtwacht.MAP_ID, 1337)
	var terrain: Terrain = Terrain.new()
	terrain.look = WorldLook.for_map(WorldFurtwacht.MAP_ID)
	terrain.build(td)
	root.add_child(terrain)
	root.add_child(WorldFurtwacht.create_fall(td))
	var foot: Vector3 = WorldFurtwacht.water_point(td, Vector3(4.0, 8.0, 0.0), 0.0)
	await _view("1_welt", Vector3(144, 0, 160), 260.0, 62.0, 0.0)
	await _view("2_berg", Vector3(foot.x + 14.0, 8.0, foot.z), 95.0, 50.0, 0.0)
	await _view("3_spielkamera", foot, 45.0, 55.0, 0.0)
	await _view("4_nah", foot, 19.0, 28.0, 20.0)
	for i in range(3):
		await _view("5_lauf_%d" % i, foot, 24.0, 38.0, -15.0, 0.12)
	print("Bilder in %s" % _out)
	quit()


func _view(title: String, at: Vector3, boom: float, pitch: float, yaw: float, pause: float = 0.4) -> void:
	var p: float = deg_to_rad(pitch)
	var y: float = deg_to_rad(yaw)
	var back: Vector3 = Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p))
	_camera.look_at_from_position(at + back * boom, at, Vector3.UP)
	await create_timer(pause).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(title + ".png"))
