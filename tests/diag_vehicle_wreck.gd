extends SceneTree

## VEHICLE WRECK — renders how the catapult and the fire ram break when destroyed on
## land (user spec 2026-12-07, VehicleWreck) to PNG stills (NOT part of the suite):
## the fire ram is blown apart, the catapult only splinters and falls apart. The airship
## explodes like the fire ram, at cruise height (its own row, luft_*).
##
## Needs a real renderer, so run it WITHOUT --headless:
##   godot --path . -s res://tests/diag_vehicle_wreck.gd -- <output dir>
## Without an output dir the stills land in user://vehicle_wreck/.
##
## Stills (camera like the game: pitch -55 degrees; catapult left, fire ram right):
##   wrack_0_ganz      both intact
##   wrack_1..4        0.1 s, 0.3 s, 0.6 s, 1.2 s after the destruction
##   wrack_5_standard  the pieces lying, game standard zoom (boom 45)
##   wrack_6_nah_*     close-ups at 0.3 s
##   luft_0_ganz, luft_1..4   the airship intact, 0.15 / 0.5 / 1.2 / 2.2 s after it blew up

const PITCH_DEG: float = 55.0
const CATAPULT: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const RAM: PackedScene = preload("res://scenes/units/fire_ram.tscn")
const AIRSHIP: PackedScene = preload("res://scenes/units/airship.tscn")
const AIR_SHOTS: Array = [[0.15, "luft_1"], [0.5, "luft_2"], [1.2, "luft_3"], [2.2, "luft_4"]]
const SHOTS: Array = [[0.1, "wrack_1"], [0.2, "wrack_2"], [0.3, "wrack_3"], [0.6, "wrack_4"]]

var _out_dir: String = "user://vehicle_wreck"
var _camera: Camera3D = null
var _keep: Array = []
var _um: UnitManager = null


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
	var td: TerrainData = TerrainData.new()
	for vz in range(td.size + 1):
		for vx in range(td.size + 1):
			td.set_vertex_height(vx, vz, 5.0)
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	_um = UnitManager.new()
	_um.setup(td, nav, [tribe] as Array[Tribe], null, wpm)
	root.add_child(_um)
	_um.set_physics_process(false)
	_um.set_process(false)
	_keep = [nav, tribe, wpm]
	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	root.add_child(terrain)
	var cat: CrewedVehicle = _um.spawn_unit(CATAPULT, 0, Vector3(36.0, 5.0, 40.0)) as CrewedVehicle
	var ram: CrewedVehicle = _um.spawn_unit(RAM, 0, Vector3(42.0, 5.0, 40.0)) as CrewedVehicle
	var pivot: Vector3 = Vector3(39.0, 5.0, 40.0)
	_aim(pivot, 14.0)
	await _wait(0.4)
	await _shot("wrack_0_ganz")

	cat._destroy_vehicle(true)
	ram._destroy_vehicle(true)
	var t: float = 0.0
	for s in SHOTS:
		await _tick_shards(float(s[0]) - t)
		t = float(s[0])
		_aim(pivot, 14.0)
		await _shot(String(s[1]))
		if is_equal_approx(t, 0.3):
			_aim(cat.position, 6.0, 0.4)
			await _shot("wrack_6_nah_katapult")
			_aim(ram.position, 7.0, 0.4)
			await _shot("wrack_6_nah_ramme")
	await _tick_shards(1.2 - t)
	_aim(pivot, 14.0)
	await _shot("wrack_4b_boden")
	_aim(pivot, 45.0)
	await _shot("wrack_5_standard")

	var ship: CrewedVehicle = _um.spawn_unit(AIRSHIP, 0, Vector3(40.0, 5.0, 60.0)) as CrewedVehicle
	ship.position.y = 5.0 + Airship.FLY_HEIGHT
	var air_pivot: Vector3 = Vector3(40.0, 5.0 + Airship.FLY_HEIGHT * 0.5, 60.0)
	_aim(air_pivot, 24.0)
	await _wait(0.3)
	await _shot("luft_0_ganz")
	(ship as Airship).explode()
	t = 0.0
	for s in AIR_SHOTS:
		await _tick_shards(float(s[0]) - t)
		t = float(s[0])
		await _shot(String(s[1]))
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


func _tick_shards(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds - 0.0001:
		_um._tick_projectiles(1.0 / 60.0)
		t += 1.0 / 60.0
		await process_frame


func _aim(pivot: Vector3, boom: float, yaw: float = 0.0) -> void:
	var pitch: float = deg_to_rad(PITCH_DEG)
	var back: Vector3 = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_camera.look_at_from_position(pivot + back * boom, pivot, Vector3.UP)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out_dir.path_join(shot_name + ".png"))
