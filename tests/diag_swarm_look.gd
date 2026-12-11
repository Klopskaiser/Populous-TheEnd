extends SceneTree

## SWARM LOOK — renders the insect swarm to PNG stills (NOT part of the suite).
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens for a few
## seconds and closes itself):
##   godot --path . -s res://tests/diag_swarm_look.gd -- <output dir>
## Without an output dir the stills land in user://swarm_look/.
##
## The look is shader work (shaders/swarm_*.gdshader, scripts/spells/swarm_look.gd); a
## shader error only shows once something is DRAWN, which the headless suite never does.
##
## Stills (camera like the game: pitch -55 degrees):
##   1_vergleich_nah   old placeholder spheres (left) next to the new swarm (right), boom 20
##   2_ganz_nah        the new swarm alone over a crowd, boom 11
##   3_standard_zoom   the same at the game's default zoom (boom 45)
##   4_in_bewegung     a swarm flying at SWARM_SPEED to the right (the insects trail)
##   5_aufbau          0.25 s after the cast (fading in)

const KINDS: Array[StringName] = [&"brave", &"warrior", &"firewarrior", &"brave"]
const PITCH_DEG: float = 55.0
const HOVER: float = SwarmCloud.HOVER

var _out_dir: String = "user://swarm_look"
var _stage: Node3D = null
var _camera: Camera3D = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	root.size = Vector2i(1600, 900)
	_build_world()
	_run()


func _run() -> void:
	var r: float = Balance.SWARM_RADIUS

	_reset_stage()
	_add_old(Vector3(-5.0, HOVER, 0.0))
	_add_crowd(Vector3(-5.0, 0.0, 0.0))
	_add_swarm(Vector3(5.0, HOVER, 0.0), Vector3.ZERO, 2.0)
	_add_crowd(Vector3(5.0, 0.0, 0.0))
	_aim(Vector3(0.0, 1.5, 0.0), 20.0)
	await _wait(1.5)
	await _shot("1_vergleich_nah")

	_aim(Vector3(5.0, 1.5, 0.0), 11.0)
	await _wait(0.2)
	await _shot("2_ganz_nah")

	_aim(Vector3(0.0, 1.5, 0.0), 45.0)
	await _wait(0.2)
	await _shot("3_standard_zoom")

	_reset_stage()
	_add_crowd(Vector3(3.0, 0.0, 0.0))
	_add_swarm(Vector3(0.0, HOVER, 0.0), Vector3(Balance.SWARM_SPEED, 0.0, 0.0), 2.0)
	_aim(Vector3(0.0, 1.5, 0.0), 16.0)
	await _wait(1.0)
	await _shot("4_in_bewegung")

	_reset_stage()
	_add_crowd(Vector3(0.0, 0.0, 0.0))
	_add_swarm(Vector3(0.0, HOVER, 0.0), Vector3.ZERO, 0.25)
	_aim(Vector3(0.0, 1.5, 0.0), 16.0)
	await _wait(0.3)
	await _shot("5_aufbau")

	print("radius %.1f m, stills in %s" % [r, ProjectSettings.globalize_path(_out_dir)])
	quit()


# --- Scene ---------------------------------------------------------------------------

func _build_world() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.05, 0.09)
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
	plane.size = Vector2(120.0, 120.0)
	ground.mesh = plane
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.46, 0.22)
	mat.roughness = 1.0
	ground.material_override = mat
	root.add_child(ground)
	_camera = Camera3D.new()
	_camera.far = 2000.0
	root.add_child(_camera)
	_camera.make_current()


func _reset_stage() -> void:
	if _stage != null:
		_stage.queue_free()
	_stage = Node3D.new()
	root.add_child(_stage)


func _aim(pivot: Vector3, boom: float) -> void:
	var pitch: float = deg_to_rad(PITCH_DEG)
	_camera.look_at_from_position(
		pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


## A swarm look as the cloud would hold it: `velocity` for the trail, `age` for the fade.
func _add_swarm(at: Vector3, velocity: Vector3, age: float) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = at
	_stage.add_child(holder)
	var look: SwarmLook = SwarmLook.create(Balance.SWARM_RADIUS, HOVER, holder.get_instance_id())
	holder.add_child(look)
	look.step(at, velocity, age, Balance.SWARM_LIFETIME)


## The placeholder this replaced (copied from SwarmCloud._ready as it was).
func _add_old(at: Vector3) -> void:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.12, 0.05)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in range(7):
		var dot: MeshInstance3D = MeshInstance3D.new()
		var s: SphereMesh = SphereMesh.new()
		s.radius = 0.12
		s.height = 0.24
		dot.mesh = s
		dot.material_override = mat
		var angle: float = TAU * float(i) / 7.0
		dot.position = at + Vector3(cos(angle) * 0.5, 0.3 * sin(float(i) * 1.7), sin(angle) * 0.5)
		_stage.add_child(dot)


## A few units under the swarm, for scale.
func _add_crowd(at: Vector3) -> void:
	for i in range(6):
		var p: Vector3 = at + Vector3(float(i % 3) * 1.0 - 1.0, 0.0, float(i / 3) * 1.1 - 0.5)
		_add_sprite(p, KINDS[i % KINDS.size()])


func _add_sprite(pos: Vector3, kind: StringName) -> void:
	var frames: Array[Image] = PlaceholderSprites.build_slot(kind, &"stand", 0)
	if frames.is_empty():
		return
	var sprite: Sprite3D = Sprite3D.new()
	sprite.texture = ImageTexture.create_from_image(frames[0])
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.pixel_size = UnitRenderer.SPRITE_WORLD_H / float(PlaceholderSprites.H)
	sprite.position = pos + Vector3(0.0, UnitRenderer.SPRITE_WORLD_H * 0.5, 0.0)
	_stage.add_child(sprite)


# --- Capture -------------------------------------------------------------------------

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png(_out_dir.path_join(shot_name + ".png"))
