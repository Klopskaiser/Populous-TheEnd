extends SceneTree

## SHAMAN LOOKS (phase 10n) — the shamans' own sprites in the game renderer, as PNG
## stills (NOT part of the suite). The look follows the tribe (Tribe.shaman_kind,
## Shaman.sprite_kind); looks without sheets are drawn as the classic shaman.
##
## Needs a real renderer, so run it WITHOUT --headless:
##   godot --path . -s res://tests/diag_shaman_looks.gd -- <output dir> [shaman id]
## Without an output dir the stills land in user://shaman_looks/. The shaman id
## (werewolf, harpy, fox_mage, lamia, also the unreleased fairy_queen and dragon_maid; default werewolf)
## picks the look under test.
##
## Stills (camera like the game: pitch -55 degrees, fov 75):
##   looks_1_reihe   brave, classic shaman, the chosen look blue (front, side, back) and red,
##                   one other shaman for comparison, boom 9 m
##   looks_2_posen   chosen look: walk, cast, punch, airborne, dead, drown, sit (boom 9 m)
##   looks_3_menge   the chosen look blue and red in a crowd at the default zoom (boom 45 m)

const PITCH_DEG: float = 55.0
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")

var _out_dir: String = "user://shaman_looks"
var _camera: Camera3D = null
var _renderer: UnitRenderer = null
var _units: Array[Unit] = []
var _tribes: Array[Tribe] = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	var look: StringName = ShamanKind.WEREWOLF
	if args.size() > 1 and ShamanKind.is_known(StringName(args[1])):
		look = StringName(args[1])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	# Tribe 0 blue and 1 red with the chosen look, 2 classic, 3 another shaman to compare.
	var other: StringName = ShamanKind.HARPY if look == ShamanKind.WEREWOLF else ShamanKind.WEREWOLF
	var kinds: Array[StringName] = [look, look, ShamanKind.CLASSIC, other]
	var tribes: Array[Tribe] = []
	for i in range(kinds.size()):
		var t: Tribe = Tribe.new(i, Unit.TRIBE_COLORS[i])
		t.shaman_kind = kinds[i]
		tribes.append(t)
	_tribes = tribes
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
	var front: Vector3 = Vector3(0.0, 0.0, 1.0)
	_unit(BRAVE_SCENE, 2, Vector3(-5.6, 0.0, 0.0), front)
	_unit(SHAMAN_SCENE, 2, Vector3(-4.0, 0.0, 0.0), front)
	_unit(SHAMAN_SCENE, 0, Vector3(-2.2, 0.0, 0.0), front)
	_unit(SHAMAN_SCENE, 0, Vector3(-0.5, 0.0, 0.0), Vector3(1.0, 0.0, 0.0))
	_unit(SHAMAN_SCENE, 0, Vector3(1.2, 0.0, 0.0), Vector3(0.0, 0.0, -1.0))
	_unit(SHAMAN_SCENE, 1, Vector3(2.9, 0.0, 0.0), Vector3(0.6, 0.0, 1.0).normalized())
	_unit(SHAMAN_SCENE, 3, Vector3(4.6, 0.0, 0.0), front)
	_aim(Vector3(-0.4, 0.7, 0.0), 9.0)
	await _wait(0.4)
	await _shot("looks_1_reihe")
	_clear()

	var poses: Array[StringName] = [&"walk", &"cast", &"punch", &"airborne", &"dead",
		&"drown", &"sit"]
	for i in range(poses.size()):
		var u: Unit = _unit(SHAMAN_SCENE, 0, Vector3(-5.0 + 1.7 * float(i), 0.0, 0.0),
			Vector3(0.4, 0.0, 1.0).normalized())
		u.anim_base_name = poses[i]
		u.anim_start_ms = Time.get_ticks_msec() - 150 * i
	_aim(Vector3(0.1, 0.7, 0.0), 9.0)
	await _wait(0.35)
	await _shot("looks_2_posen")
	_clear()

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(120):
		var p: Vector3 = Vector3(rng.randf_range(-9.0, 9.0), 0.0, rng.randf_range(-6.0, 6.0))
		_unit(BRAVE_SCENE if i % 3 != 0 else WARRIOR_SCENE, i % 2, p,
			Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized())
	_unit(SHAMAN_SCENE, 0, Vector3(1.3, 0.0, 0.8), front)
	_unit(SHAMAN_SCENE, 1, Vector3(-3.0, 0.0, -1.5), front)
	_aim(Vector3(0.0, 0.0, 0.0), 45.0)
	await _wait(0.4)
	await _shot("looks_3_menge")
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


func _unit(scene: PackedScene, tribe: int, at: Vector3, facing: Vector3) -> Unit:
	var u: Unit = scene.instantiate() as Unit
	u.tribe_id = tribe
	u.position = at
	u.facing = facing
	_renderer.register_unit(u, _tribes[tribe])
	_units.append(u)
	return u


func _clear() -> void:
	for u in _units:
		_renderer.unregister_unit(u)
		u.free()
	_units.clear()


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
