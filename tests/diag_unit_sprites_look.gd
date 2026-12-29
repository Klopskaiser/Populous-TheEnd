extends SceneTree

## UNIT SPRITES LOOK — the sheets of one or more unit kinds as the game draws
## them (atlas, tribe tint through the mask, 90-degree roll of the lying poses),
## as PNG stills (NOT part of the suite).
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens for a few
## seconds and closes itself):
##   godot --path . -s res://tests/diag_unit_sprites_look.gd -- <output dir> [kind,kind,...]
## Without an output dir the stills land in user://unit_sprites_look/; without
## kinds it shows firewarrior and preacher.
##
## Stills (camera like the game: pitch -55 degrees, fov 75):
##   <kind>_1_posen    two rows (tribe 0 and 1): rest, walk, the kind's own
##                     animation at three moments (throw / cast / attack), punch,
##                     kick, shove, sit, roll, airborne, both corpses
##   <kind>_2_rundum   the rest pose and the own animation seen from 8 directions
##   alle_3_menge      a crowd of all requested kinds at the default zoom (boom 45 m)

const PITCH_DEG: float = 55.0
const OWN_ANIM: Dictionary = {
	&"firewarrior": &"throw", &"preacher": &"cast", &"shaman": &"cast",
	&"brave": &"attack", &"technician": &"attack", &"warrior": &"punch",
	&"stag_warrior": &"punch"}

var _out_dir: String = "user://unit_sprites_look"
var _kinds: Array[StringName] = [&"firewarrior", &"preacher"]
var _camera: Camera3D = null
var _renderer: UnitRenderer = null
var _units: Array[Unit] = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	if args.size() > 1:
		_kinds.clear()
		for k in args[1].split(",", false):
			_kinds.append(StringName(k))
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
	for kind in _kinds:
		var scene: PackedScene = load("res://scenes/units/%s.tscn" % kind) as PackedScene
		if scene == null:
			push_error("diag_unit_sprites_look: keine Szene fuer '%s'" % kind)
			continue
		var own: StringName = OWN_ANIM.get(kind, &"punch")
		# [anim, age of the animation in ms, corpse variant]
		var poses: Array = [
			[&"idle", 0, false], [&"walk", 250, false],
			[own, 0, false], [own, 500, false], [own, 1100, false],
			[&"punch", 400, false], [&"kick", 350, false], [&"shove", 400, false],
			[&"sit", 0, false], [&"roll", 300, false], [&"airborne", 250, false],
			[&"dead", 0, false], [&"dead", 0, true]]
		for tribe in range(2):
			for i in range(poses.size()):
				var u: Unit = _unit(scene, tribe,
					Vector3((float(i) - float(poses.size() - 1) * 0.5) * 1.35, 0.0, float(tribe) * 2.6 - 1.3))
				_pose(u, poses[i][0], int(poses[i][1]))
				u.lies_face_down = bool(poses[i][2])
		_aim(Vector3(0.0, 0.6, 0.0), 13.5)
		await _wait(0.3)
		_hold()
		await _shot("%s_1_posen" % kind)
		_clear()
		# Eight directions: rest pose in front, the own animation behind.
		for row in range(2):
			for i in range(8):
				var u2: Unit = _unit(scene, row, Vector3((float(i) - 3.5) * 1.5, 0.0, float(row) * 2.6 - 1.3))
				var a: float = TAU * float(i) / 8.0
				u2.facing = Vector3(sin(a), 0.0, cos(a))
				_pose(u2, &"idle" if row == 1 else own, 700)
		_aim(Vector3(0.0, 0.6, 0.0), 11.0)
		await _wait(0.3)
		_hold()
		await _shot("%s_2_rundum" % kind)
		_clear()
	# Crowd of all kinds, walking and fighting, at the default zoom.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(140):
		var kind2: StringName = _kinds[i % _kinds.size()]
		var scene2: PackedScene = load("res://scenes/units/%s.tscn" % kind2) as PackedScene
		if scene2 == null:
			continue
		var u3: Unit = _unit(scene2, i % 3, Vector3(rng.randf_range(-10.0, 10.0), 0.0, rng.randf_range(-6.5, 6.5)))
		u3.facing = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
		_pose(u3, [&"idle", &"walk", OWN_ANIM.get(kind2, &"punch")][i % 3], rng.randi_range(0, 1400))
	_aim(Vector3.ZERO, 45.0)
	await _wait(0.3)
	_hold()
	await _shot("alle_3_menge")
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


## Gives the unit an animation that has been running for `age_ms`; _hold()
## re-applies the age right before the shot so the still shows that moment.
func _pose(u: Unit, anim: StringName, age_ms: int) -> void:
	u.anim_base_name = anim
	u.set_meta(&"diag_age_ms", age_ms)
	u.anim_start_ms = Time.get_ticks_msec() - age_ms


func _hold() -> void:
	var now: int = Time.get_ticks_msec()
	for u in _units:
		u.anim_start_ms = now - int(u.get_meta(&"diag_age_ms", 0))


func _unit(scene: PackedScene, tribe: int, at: Vector3) -> Unit:
	var u: Unit = scene.instantiate() as Unit
	u.tribe_id = tribe
	u.position = at
	u.facing = Vector3(0.3, 0.0, 1.0).normalized()
	_renderer.register_unit(u)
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
