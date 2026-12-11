extends SceneTree

## VOLCANO FIREBALLS LOOK — the crater spitting its catapult shots as PNG stills
## (NOT part of the suite; user spec 2026-12-11).
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens for a few
## seconds and closes itself):
##   godot --path . -s res://tests/diag_volcano_bombs_look.gd -- <output dir>
## Without an output dir the stills land in user://volcano_bombs_look/.
##
## The mountain is raised directly (finished cone + plateau) because the Terrain
## mesh here does not follow the morph; the VolcanoZone then runs as in the game.
##
## Stills (camera like the game: pitch -55 degrees):
##   vulkan_1_ausbruch   shortly after the eruption: lava wells up, first balls fly
##   vulkan_2_flug       more balls in the air, the first craters of the impacts
##   vulkan_3_ende       all nine landed: the catapult puddles around the mountain

const PITCH_DEG: float = 55.0
const STEP: float = 1.0 / 30.0

var _out_dir: String = "user://volcano_bombs_look"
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
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 6.0
	var nav: NavGrid = NavGrid.new(td)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [Tribe.new(0), Tribe.new(1)] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	# Only the projectiles are ticked, by hand below.
	um.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(um)
	var centre: Vector3 = Vector3(64.0, 6.0, 64.0)
	# Zone first: it reads the base height before the mountain stands.
	var zone: VolcanoZone = VolcanoZone.new()
	zone.setup(0, centre, um, td, bm)
	_raise(td, VolcanoSpell.cone_targets(td, Vector2(centre.x, centre.z)))
	_raise(td, VolcanoSpell.fill_crater_targets(td, Vector2(centre.x, centre.z), 6.0))
	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	root.add_child(terrain)
	um.register_projectile(zone)
	_aim(centre + Vector3(0.0, 3.0, 0.0), 48.0)
	await _run_for(VolcanoSpell.DURATION + 1.2, um)
	await _shot("vulkan_1_ausbruch")
	await _run_for(1.6, um)
	await _shot("vulkan_2_flug")
	await _run_for(3.0, um)
	await _shot("vulkan_3_ende")
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


func _raise(td: TerrainData, plan: Dictionary) -> void:
	var idx: PackedInt32Array = plan.indices
	var targets: PackedFloat32Array = plan.targets
	for i in range(idx.size()):
		td.heights[idx[i]] = targets[i]


func _run_for(seconds: float, um: UnitManager) -> void:
	var t: float = 0.0
	while t < seconds:
		um._tick_projectiles(STEP)
		t += STEP
		await process_frame


# --- Camera & capture ----------------------------------------------------------------

func _aim(pivot: Vector3, boom: float) -> void:
	var pitch: float = deg_to_rad(PITCH_DEG)
	_camera.look_at_from_position(
		pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out_dir.path_join(shot_name + ".png"))
