extends SceneTree

## SAWMILL LOOK — stills of the working sawmill (NOT part of the suite): the steam engine
## turns the flywheel, the crank drives the frame saw, one stand-in brave walks between
## log pile, log carriage and board stack (SawmillLook, user spec 2026-12-20 evening).
##
## Needs a real renderer, so run it WITHOUT --headless:
##   godot --path . -s res://tests/diag_sawmill_look.gd -- <output dir>
## Without an output dir the stills land in user://sawmill_look/.
##
## Stills: saege_ganz (whole building, game camera), saege_nah_0..7 (close-up of the
## saw every 0.11 s = about an eighth of a turn), saege_arbeiter_0..5 (the worker
## every 2 s), saege_ost (orientation 1, door to the east), saege_stamm_start /
## saege_stamm_ende (since 2026-12-21: the log node saege_stamm at the start of its travel
## and moved by LOG_TRAVEL along LOG_DIR, the carriage saege_wagen by at most
## CARRIAGE_TRAVEL; tools/gebaeude/modelle/saegewerk.py STAMM_WEG / WAGEN_WEG times 1.15).

const PITCH_DEG: float = 55.0
const LOG_DIR: Vector3 = Vector3(0.0, 0.0, -1.0)    # model space, towards the saw
const LOG_TRAVEL: float = 2.047
const CARRIAGE_TRAVEL: float = 0.661
# Loaded at run time: a parse-time preload of the sawmill scene compiles the game
# scripts before the class cache is ready under -s ("Could not resolve class Workshop").
var SAWMILL_SCENE: PackedScene = null
var BRAVE_SCENE: PackedScene = null

var _out_dir: String = "user://sawmill_look"
var _camera: Camera3D = null
var _keep: Array = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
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
	SAWMILL_SCENE = load("res://scenes/buildings/sawmill.tscn")
	BRAVE_SCENE = load("res://scenes/units/brave.tscn")
	var td: TerrainData = TerrainData.new()
	for vz in range(td.size + 1):
		for vx in range(td.size + 1):
			td.set_vertex_height(vx, vz, 5.0)
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var tribe2: Tribe = Tribe.new(1)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	root.add_child(wpm)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe, tribe2] as Array[Tribe], null, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var ur: UnitRenderer = UnitRenderer.new()
	root.add_child(ur)
	um.unit_renderer = ur
	root.add_child(bm)
	bm.set_physics_process(false)
	_keep = [nav, tribe, tribe2, um]
	var south: Sawmill = _working_sawmill(bm, um, tribe, Vector2i(40, 40), 0)
	_working_sawmill(bm, um, tribe2, Vector2i(56, 40), 1)
	south.store_boards(7)
	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	root.add_child(terrain)

	var c: Vector3 = south.global_position
	_aim(c, 16.0)
	await _wait(1.5)
	await _shot("saege_ganz")
	_aim(c + Vector3(-0.9, 1.0, -0.6), 5.5)
	for i in range(8):
		await _wait(0.11)
		await _shot("saege_nah_%d" % i)
	_aim(c, 12.0)
	for i in range(6):
		await _wait(2.0)
		await _shot("saege_arbeiter_%d" % i)
	_aim(bm.get_children().filter(func(n: Node) -> bool: return n is Sawmill and n != south)[0]
		.global_position, 16.0)
	await _wait(1.0)
	await _shot("saege_ost")
	var log_node: Node3D = south.find_child("saege_stamm", true, false) as Node3D
	var carriage: Node3D = south.find_child("saege_wagen", true, false) as Node3D
	if log_node == null or carriage == null:
		push_error("saege_stamm / saege_wagen fehlen im Modell")
	else:
		# The look moves log and carriage itself (SawmillLook.log_state): hold it and
		# pose it at fixed times after a delivery.
		var look: SawmillLook = south.get_node("Look") as SawmillLook
		look.set_process(false)
		_aim(c + Vector3(-1.1, 1.0, -0.4), 7.0)
		var loop: float = SawmillLook.loop_duration()
		var times: Dictionary = {"saege_stamm_start": 0.0, "saege_stamm_wagen": loop * 0.25,
			"saege_stamm_mitte": loop * 0.55,
			"saege_stamm_ende": loop - SawmillLook.LOG_SPARE - 0.05}
		for still in times:
			look._since_log = float(times[still])
			look._pose_log()
			await _wait(0.1)
			await _shot(still)
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


## A finished sawmill with four housed workers and production switched on.
func _working_sawmill(bm: BuildingManager, um: UnitManager, tribe: Tribe, cell: Vector2i,
		orientation: int) -> Sawmill:
	var b: Sawmill = bm.place(SAWMILL_SCENE, tribe, cell, orientation, false) as Sawmill
	for c in b._flatten_remaining.keys():
		b.work_flatten(c, 100.0)
	b._flush_deformation()
	b.wood_delivered = b.wood_cost
	b.finish_construction()
	for i in range(4):
		var brave: Brave = BRAVE_SCENE.instantiate() as Brave
		brave.tribe_id = tribe.id
		_keep.append(brave)
		b.occupants.append(brave)
		brave.job = b
		brave.workshop_inside = true
	b.production_active = true
	return b


func _aim(pivot: Vector3, boom: float) -> void:
	var pitch: float = deg_to_rad(PITCH_DEG)
	_camera.look_at_from_position(
		pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out_dir.path_join(shot_name + ".png"))
