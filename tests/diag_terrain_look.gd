extends SceneTree

## TERRAIN AND SEA LOOK — renders ground textures, sea and waterfall to PNG stills
## (NOT part of the suite).
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens for a few
## seconds and closes itself):
##   godot --path . -s res://tests/diag_terrain_look.gd -- <output dir>
## Without an output dir the stills land in user://terrain_look/.
##
## Why (user report 2026-12-05): the water texture drew "unschoene Rechtecke" and did
## not match the waterfall's colour; the ground photos were not seamless. The stills
## show the textures at the game's camera pitch, on the standard and the large map
## (the old water UV shrank its tile with the map size), and the rim where sea and
## waterfall meet.
##
## Stills (camera like the game: pitch -55 degrees):
##   1_kueste_standard   coast of the standard island: sand, grass, rock, sea
##   2_meer_weit_standard  a wide view over open sea (tiling at a distance)
##   3_meer_gross        the same wide view on the large island (288)
##   4_rand_wasserfall   the rim from the game camera: sea flowing into the fall

const PITCH_DEG: float = 55.0
const SEED: int = 7

var _out_dir: String = "user://terrain_look"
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
	var td: TerrainData = MapGenerator.create_terrain("island", SEED)
	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	root.add_child(terrain)
	var c: float = td.disc_center()
	var r: float = td.rim_radius()
	var coast: Vector3 = _find_coast(td)
	_aim(coast, 34.0)
	await _wait(0.5)
	await _shot("1_kueste_standard")
	_aim(Vector3(c, TerrainData.SEA_LEVEL, c + r - 14.0), 70.0)
	await _wait(0.3)
	await _shot("2_meer_weit_standard")
	_aim(Vector3(c, TerrainData.SEA_LEVEL, c - r + 6.0), 38.0)
	await _wait(0.3)
	await _shot("4_rand_wasserfall")
	terrain.queue_free()
	await process_frame

	var big: TerrainData = MapGenerator.create_terrain(MapGenerator.ISLAND_LARGE, SEED)
	var big_terrain: Terrain = Terrain.new()
	big_terrain.build(big)
	root.add_child(big_terrain)
	var bc: float = big.disc_center()
	_aim(Vector3(bc, TerrainData.SEA_LEVEL, bc + big.rim_radius() - 14.0), 70.0)
	await _wait(0.5)
	await _shot("3_meer_gross")
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


## First point south of the centre where land meets the sea, so the still holds
## sand, grass and water at once.
func _find_coast(td: TerrainData) -> Vector3:
	var c: float = td.disc_center()
	var z: float = c
	while z < c + td.rim_radius():
		if td.get_height(c, z) < TerrainData.SEA_LEVEL:
			return Vector3(c, TerrainData.SEA_LEVEL, z - 4.0)
		z += 1.0
	return Vector3(c, TerrainData.SEA_LEVEL, c)


# --- Camera & capture ----------------------------------------------------------------

## Camera on the game's boom: `boom` metres behind `pivot` at the game's pitch.
func _aim(pivot: Vector3, boom: float) -> void:
	var pitch: float = deg_to_rad(PITCH_DEG)
	_camera.look_at_from_position(
		pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out_dir.path_join(shot_name + ".png"))
