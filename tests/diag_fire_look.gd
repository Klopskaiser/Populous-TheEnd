extends SceneTree

## FIRE LOOK — scorched ground and the fire projectiles as PNG stills (NOT part of the suite).
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens for a few
## seconds and closes itself):
##   godot --path . -s res://tests/diag_fire_look.gd -- <output dir>
## Without an output dir the stills land in user://fire_look/.
##
## Why: all of it is shader work (the scorch layer in terrain_triplanar.gdshader,
## shaders/fireball.gdshader) and a shader error only shows once something is DRAWN.
##
## Stills (camera like the game: pitch -55 degrees, fov 75):
##   verbrannt_1_stufen     burnt discs at level 1.0 / 0.7 / 0.45 / 0.25 (left to right)
##                          on sand (front), grass (middle) and rock (back)
##   verbrannt_2_nah        the full-level disc on grass from close up
##   feuerball_1_flug       firewarrior balls in six directions (top row), the
##                          shaman's fireball (middle) and firestorm stones (bottom)
##   feuerball_2_nah        the same from close up

const PITCH_DEG: float = 55.0

var _out_dir: String = "user://fire_look"
var _camera: Camera3D = null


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
	_camera = Camera3D.new()
	_camera.far = 2000.0
	root.add_child(_camera)
	_camera.make_current()
	_run()


func _run() -> void:
	await process_frame
	var td: TerrainData = _banded_terrain()
	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	root.add_child(terrain)
	await _scorch(td)
	await _fireballs(td)
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


## Sand in front (z > 74), grass in the middle, a rock slope at the back (z < 52).
func _banded_terrain() -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for vz in range(td.verts):
		for vx in range(td.verts):
			var h: float = 6.0 + 0.25 * sin(float(vx) * 0.7) * cos(float(vz) * 0.6)
			if vz > 74:
				h = 2.9
			elif vz > 70:
				h = lerpf(6.0, 2.9, float(vz - 70) / 4.0)
			elif vz < 52:
				h = 6.0 + float(52 - vz) * 0.9
			td.set_vertex_height(vx, vz, h)
	return td


func _scorch(td: TerrainData) -> void:
	var levels: Array[float] = [1.0, 0.7, 0.45, 0.25]
	for i in range(levels.size()):
		var cx: float = 46.0 + float(i) * 12.0
		for cz in [47.0, 62.0, 78.0]:
			td.scorch_disc(cx, cz, 4.6)
		# Dial the three discs of this column down to its level.
		for z in range(td.size):
			for x in range(int(cx) - 6, int(cx) + 6):
				var idx: int = z * td.size + x
				if td.scorch[idx] > 0:
					td.scorch[idx] = int(round(levels[i] * 255.0))
	td.scorch_version += 1
	_aim(Vector3(64.0, 6.0, 64.0), 46.0)
	await _wait(0.5)
	await _shot("verbrannt_1_stufen")
	_aim(Vector3(46.0, 6.0, 62.0), 11.0)
	await _wait(0.3)
	await _shot("verbrannt_2_nah")


func _fireballs(td: TerrainData) -> void:
	var y: float = td.get_height(64.0, 60.0) + 1.0
	# Firewarrior balls: six directions, the last two towards and away from the camera.
	var dirs: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(1, 0, 1),
		Vector3(1, 0.5, 0), Vector3(0, 0.6, 0.8), Vector3(0, -0.6, -0.8)]
	for i in range(dirs.size()):
		_place_look(FireballLook.create(Fireball.LOOK_RADIUS),
			Vector3(57.0 + float(i) * 2.8, y, 57.5), dirs[i].normalized())
	# The shaman's fireball.
	for i in range(3):
		_place_look(FireballLook.create(FireballBolt.LOOK_RADIUS),
			Vector3(58.0 + float(i) * 6.0, y + 0.4, 61.0),
			Vector3(1, 0.4 - 0.4 * float(i), 0.2).normalized())
	# Firestorm stones, frozen on their dive.
	for i in range(4):
		var bolt: FireballBolt = FireballBolt.new()
		var to: Vector3 = Vector3(57.0 + float(i) * 4.5, td.get_height(60.0, 66.0), 66.0)
		bolt.setup(0, to + Vector3(4.0, 12.0, -3.0), to, null, null, td)
		bolt.stone_look = true
		root.add_child(bolt)
		for step in range(6 + i * 2):
			bolt.tick(0.02)
	_aim(Vector3(64.0, y, 62.0), 13.0)
	await _wait(0.4)
	await _shot("feuerball_1_flug")
	_aim(Vector3(60.0, y, 59.5), 5.5)
	await _wait(0.25)
	await _shot("feuerball_2_nah")


## A look frozen in flight at `at`, heading along `dir`.
func _place_look(look: FireballLook, at: Vector3, dir: Vector3) -> void:
	root.add_child(look)
	look.step(at - dir * 0.4)
	look.step(at)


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
