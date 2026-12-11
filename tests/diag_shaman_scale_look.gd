extends SceneTree

## SHAMAN SCALE LOOK — the shaman drawn larger (Unit.sprite_scale,
## Balance.SHAMAN_SPRITE_SCALE) next to other units, as PNG stills (NOT part of
## the suite).
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens for a few
## seconds and closes itself):
##   godot --path . -s res://tests/diag_shaman_scale_look.gd -- <output dir>
## Without an output dir the stills land in user://shaman_scale_look/.
##
## Stills (camera like the game: pitch -55 degrees, fov 75):
##   schamanin_1_reihe   brave, shaman, warrior, shaman thrown, shaman dead (boom 12 m)
##   schamanin_2_menge   one shaman (blue) inside a crowd of braves and warriors,
##                       at the default zoom (boom 45 m), with the game's scale
##   schamanin_3_menge_1_0 / _1_5   the same crowd with the shaman at scale 1.0 / 1.5
##                       (comparison for tuning Balance.SHAMAN_SPRITE_SCALE)

const PITCH_DEG: float = 55.0
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")

var _out_dir: String = "user://shaman_scale_look"
var _camera: Camera3D = null
var _renderer: UnitRenderer = null
var _units: Array[Unit] = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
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
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(200.0, 200.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.45, 0.22)
	plane.material = mat
	ground.mesh = plane
	root.add_child(ground)
	_camera = Camera3D.new()
	_camera.far = 2000.0
	root.add_child(_camera)
	_camera.make_current()
	_renderer = UnitRenderer.new()
	root.add_child(_renderer)
	_run()


func _run() -> void:
	await process_frame
	# Row: brave, shaman, warrior, shaman thrown, shaman dead.
	_unit(BRAVE_SCENE, 0, Vector3(-3.0, 0.0, 0.0))
	_unit(SHAMAN_SCENE, 0, Vector3(-1.5, 0.0, 0.0))
	_unit(WARRIOR_SCENE, 1, Vector3(0.0, 0.0, 0.0))
	var thrown: Unit = _unit(SHAMAN_SCENE, 1, Vector3(1.8, 0.0, 0.0))
	thrown.anim_base_name = &"airborne"
	var dead: Unit = _unit(SHAMAN_SCENE, 1, Vector3(4.0, 0.0, 0.0))
	dead.anim_base_name = &"dead"
	_aim(Vector3(0.5, 0.7, 0.0), 12.0)
	await _wait(0.4)
	await _shot("schamanin_1_reihe")
	for u in _units:
		_renderer.unregister_unit(u)
		u.free()
	_units.clear()
	# Crowd: ~120 units of two tribes, one blue shaman somewhere in the middle.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(120):
		var p: Vector3 = Vector3(rng.randf_range(-9.0, 9.0), 0.0, rng.randf_range(-6.0, 6.0))
		var u: Unit = _unit(BRAVE_SCENE if i % 3 != 0 else WARRIOR_SCENE, i % 2, p)
		u.facing = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
	var shaman: Unit = _unit(SHAMAN_SCENE, 0, Vector3(1.3, 0.0, 0.8))
	_aim(Vector3(0.0, 0.0, 0.0), 45.0)
	await _wait(0.4)
	await _shot("schamanin_2_menge")
	for pair in [[1.0, "schamanin_3_menge_1_0"], [1.5, "schamanin_3_menge_1_5"]]:
		shaman._render_scale = float(pair[0])
		shaman._render_frame = -1   # rewrite the custom data on the next frame pass
		await _wait(0.2)
		await _shot(String(pair[1]))
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


func _unit(scene: PackedScene, tribe: int, at: Vector3) -> Unit:
	var u: Unit = scene.instantiate() as Unit
	u.tribe_id = tribe
	u.position = at
	u.facing = Vector3(0.3, 0.0, 1.0).normalized()
	_renderer.register_unit(u)
	_units.append(u)
	return u


# --- Camera & capture ----------------------------------------------------------------

func _aim(pivot: Vector3, boom: float) -> void:
	var pitch: float = deg_to_rad(PITCH_DEG)
	_camera.look_at_from_position(
		pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out_dir.path_join(shot_name + ".png"))
