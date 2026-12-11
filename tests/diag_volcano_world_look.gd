extends SceneTree

## VOLCANO WORLD LOOK — the map "Vulkanwelt" as PNG stills (NOT part of the suite).
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens for a few
## seconds and closes itself):
##   godot --path . -s res://tests/diag_volcano_world_look.gd -- <output dir>
## Without an output dir the stills land in user://volcano_world_look/.
##
## Why: sky (starfield.gdshader with the nebula panorama), sea (water.gdshader with
## the blood-red colour map) and waterfall are shader work, and whether the map
## reads at all only shows once it is drawn.
##
## Stills:
##   welt_1_gesamt     the whole disc from high above, the nebula around it
##   welt_2_rand       the rim from low: sea, waterfall and sky
##   welt_3_see        one of the four lakes from the game's camera
##   welt_4_mitte      the ash plain in the middle
##   welt_5_totem      a base anchor with the four tribes' totems side by side

const PITCH_DEG: float = 55.0
const TOTEM_SCENE: String = "res://scenes/buildings/totem.tscn"

var _out_dir: String = "user://volcano_world_look"
var _camera: Camera3D = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	var look: WorldLook = WorldLook.for_map(MapGenerator.VOLCANO_WORLD)
	# The environment of scenes/main.tscn: the sky as background, the ambient a colour.
	var sky_mat: ShaderMaterial = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/starfield.gdshader")
	look.apply_sky(sky_mat)
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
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
	_camera.far = 4000.0
	root.add_child(_camera)
	_camera.make_current()
	_run(look)


func _run(look: WorldLook) -> void:
	await process_frame
	var td: TerrainData = MapGenerator.create_terrain(MapGenerator.VOLCANO_WORLD, 1337)
	var terrain: Terrain = Terrain.new()
	terrain.look = look
	terrain.build(td)
	root.add_child(terrain)
	var c: float = float(td.size) * 0.5
	_aim(Vector3(c, 4.0, c), 330.0, 62.0)
	await _wait(0.6)
	await _shot("welt_1_gesamt")
	# Low over the southern rim, looking along it.
	_camera.look_at_from_position(Vector3(c - 60.0, 14.0, c + float(td.size) * 0.5 + 26.0),
		Vector3(c + 40.0, -6.0, c + float(td.size) * 0.5 - 14.0), Vector3.UP)
	await _wait(0.4)
	await _shot("welt_2_rand")
	var lake: Vector2 = Vector2(c, c) + Vector2(cos(PI * 0.25), sin(PI * 0.25)) \
		* float(td.size) * MapGenerator.VOLC_LAKE_D_F
	_aim(Vector3(lake.x, 2.0, lake.y), 34.0)
	await _wait(0.4)
	await _shot("welt_3_see")
	_aim(Vector3(c, MapGenerator.VOLC_CENTER_HEIGHT, c), 52.0)
	await _wait(0.4)
	await _shot("welt_4_mitte")
	if ResourceLoader.exists(TOTEM_SCENE):
		var anchor: Vector2i = MapGenerator.spawn_anchors(td, MapGenerator.VOLCANO_WORLD, 4)[0]
		var scene: PackedScene = load(TOTEM_SCENE)
		var tribes: Array[Tribe] = []
		for i in range(4):
			tribes.append(Tribe.new(i, Unit.TRIBE_COLORS[i]))
		var nav: NavGrid = NavGrid.new(td)
		var wpm: WoodPileManager = WoodPileManager.new()
		wpm.setup(td)
		var um: UnitManager = UnitManager.new()
		um.setup(td, nav, tribes, null, wpm)
		var bm: BuildingManager = BuildingManager.new()
		bm.setup(td, nav, um, wpm)
		root.add_child(bm)
		for i in range(4):
			var totem: Totem = bm.place(scene, tribes[i], anchor + Vector2i(-10 + i * 6, -1), 0, true) as Totem
			totem.set_mood([Totem.Mood.CALM, Totem.Mood.CALM, Totem.Mood.WARNING, Totem.Mood.ANGRY][i])
		_aim(Vector3(float(anchor.x), td.get_height(float(anchor.x), float(anchor.y)) + 1.5,
			float(anchor.y)), 17.0)
		await _wait(0.5)
		await _shot("welt_5_totem")
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


# --- Camera & capture ----------------------------------------------------------------

func _aim(pivot: Vector3, boom: float, pitch_deg: float = PITCH_DEG) -> void:
	var pitch: float = deg_to_rad(pitch_deg)
	_camera.look_at_from_position(
		pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out_dir.path_join(shot_name + ".png"))
