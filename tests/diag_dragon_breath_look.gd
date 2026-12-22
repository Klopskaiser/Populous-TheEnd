extends SceneTree

## FEUERATEM — die Flammen der Drachenmaid in der Welt (FlameJet.place_breath) neben dem
## Flammenstrahl der Feuerramme, als PNG-Standbilder (NICHT Teil der Suite).
##
## Ohne --headless aufrufen:
##   godot --path . -s res://tests/diag_dragon_breath_look.gd -- <Ausgabeordner>
## Ohne Ordner landen die Bilder in user://dragon_breath/.
##
## Oben vier Drachenmaiden (Blick rechts, zur Kamera, links, von der Kamera weg), unten eine
## Feuerramme zum Vergleich. Bilder: atem_1..4 (0,1 / 0,35 / 0,7 / 1,05 s nach Beginn, nah),
## atem_5_spielhoehe (0,5 s, Standardzoom), atem_6_seite (0,5 s, flach von vorn).

const PITCH_DEG: float = 55.0
const GROUND_Y: float = 5.0
const DIRS: Array[Vector3] = [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1)]

var _out: String = "user://dragon_breath"
var _camera: Camera3D = null
var _maids: Array[Shaman] = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] != "":
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	_run()


func _run() -> void:
	await process_frame
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = GROUND_Y
	var nav: NavGrid = NavGrid.new(td)
	var maid_tribe: Tribe = Tribe.new(0)
	maid_tribe.shaman_kind = ShamanKind.DRAGON_MAID
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [maid_tribe, Tribe.new(1)] as Array[Tribe], null, null)
	var ur: UnitRenderer = UnitRenderer.new()
	get_root().add_child(ur)
	um.unit_renderer = ur
	get_root().add_child(um)
	um.set_physics_process(false)
	_build_stage()
	var at: Array[Vector3] = [Vector3(52, GROUND_Y, 60), Vector3(63, GROUND_Y, 58),
		Vector3(76, GROUND_Y, 60), Vector3(80, GROUND_Y, 63)]
	for i in range(4):
		var s: Shaman = um.spawn_unit(load("res://scenes/units/shaman.tscn"), 0, at[i]) as Shaman
		s.facing = DIRS[i]
		_maids.append(s)
	var ram: FireRam = um.spawn_unit(load("res://scenes/units/fire_ram.tscn"), 1,
		Vector3(62, GROUND_Y, 68)) as FireRam
	ram.facing = Vector3(1, 0, 0)
	ram._heading = ram.facing
	ram.rotation.y = atan2(1.0, 0.0)
	ram._show_flame_cone(true)
	ram._tick_visual(0.016)
	_aim(Vector3(66, GROUND_Y + 0.8, 62), 20.0)
	var shots: Array = [[0.1, "atem_1"], [0.35, "atem_2"], [0.7, "atem_3"], [1.05, "atem_4"]]
	for shot in shots:
		await _pose(float(shot[0]))
		await _shot(String(shot[1]))
	_aim(Vector3(66, GROUND_Y, 62), 45.0)
	await _pose(0.5)
	await _shot("atem_5_spielhoehe")
	_aim(Vector3(56, GROUND_Y + 0.8, 60), 9.0, 12.0)
	await _pose(0.5)
	await _shot("atem_6_seite")
	print("Stills in ", ProjectSettings.globalize_path(_out))
	quit()


## Every maid `t` seconds into her breath, with the sheet frame of that moment.
func _pose(t: float) -> void:
	for i in range(_maids.size()):
		var s: Shaman = _maids[i]
		s.facing = DIRS[i]
		s._breath_time = Balance.FIRERAM_FLAME_DURATION - t
		s.anim_base_name = Shaman.BREATH_ANIM
		s.anim_start_ms = Time.get_ticks_msec() - Shaman.BREATH_ANIM_OPEN_MS \
			- int(t * 1000.0) % Shaman.BREATH_ANIM_OPEN_SPAN_MS
		s._show_breath_jet()
	await process_frame
	await process_frame


func _build_stage() -> void:
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(300, 300)
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(0.32, 0.45, 0.22)
	plane.material = gm
	ground.mesh = plane
	ground.position = Vector3(64, GROUND_Y, 64)
	get_root().add_child(ground)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.025, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.75
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	get_root().add_child(world_env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	get_root().add_child(sun)
	_camera = Camera3D.new()
	_camera.far = 2000.0
	get_root().add_child(_camera)
	_camera.make_current()


func _aim(pivot: Vector3, boom: float, pitch_deg: float = PITCH_DEG) -> void:
	var pitch: float = deg_to_rad(pitch_deg)
	_camera.look_at_from_position(
		pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png(_out.path_join(shot_name + ".png"))
