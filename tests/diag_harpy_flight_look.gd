extends SceneTree

## HARPIE FLIEGT — die Harpie fliegt auf ein Plateau (Unit._plan_flight, Sheet "fly"),
## als PNG-Standbilder (NICHT Teil der Suite).
##
## Ohne --headless aufrufen (ein Fenster oeffnet sich fuer einige Sekunden):
##   godot --path . -s res://tests/diag_harpy_flight_look.gd -- <Ausgabeordner>
## Ohne Ordner landen die Bilder in user://harpy_flight_look/.
##
## Aufstellung: ein 7 m hohes Plateau mit senkrechter Klippe. Eine Harpie fliegt
## hinauf, eine zweite fliegt hinunter, daneben steht ein Brave am Fuss der Klippe.
##   harpie_1_start      kurz nach dem Abflug (beide)
##   harpie_2_klippe     an der Klippe (schraeg hinauf bzw. ueber die Kante)
##   harpie_3_seitlich   dieselbe Stelle flacher von der Seite (25 Grad)

const PITCH_DEG: float = 55.0
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const PLATEAU_FROM: int = 70

var _out: String = "user://harpy_flight_look"
var _camera: Camera3D = null
var _um: UnitManager = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] != "":
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	_run()


func _run() -> void:
	await process_frame
	var td: TerrainData = TerrainData.new()
	for z in range(td.verts):
		for x in range(td.verts):
			td.set_vertex_height(x, z, 12.0 if x >= PLATEAU_FROM else 5.0)
	var nav: NavGrid = NavGrid.new(td)
	var harpy: Tribe = Tribe.new(0)
	harpy.shaman_kind = ShamanKind.HARPY
	var tribes: Array[Tribe] = [harpy, Tribe.new(1)]
	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	root.add_child(terrain)
	_um = UnitManager.new()
	_um.setup(td, nav, tribes)
	var ur: UnitRenderer = UnitRenderer.new()
	root.add_child(ur)
	_um.unit_renderer = ur
	root.add_child(_um)
	_um.set_physics_process(false)
	_build_stage()

	var up: Unit = _um.spawn_unit(SHAMAN_SCENE, 0, Vector3(62.0, 0.0, 62.0))
	up.order_move(Vector3(78.0, 0.0, 62.0))
	var down: Unit = _um.spawn_unit(SHAMAN_SCENE, 0, Vector3(76.0, 0.0, 66.0))
	down.order_move(Vector3(62.0, 0.0, 66.0))
	var brave: Unit = _um.spawn_unit(BRAVE_SCENE, 0, Vector3(67.0, 0.0, 64.0))
	brave.facing = Vector3(0.3, 0.0, 1.0).normalized()
	print("nach dem Befehl in der Luft: hinauf %s, hinunter %s" % [up.in_flight(), down.in_flight()])
	for i in range(8):
		_um.tick_units(0.1)
	_aim(Vector3(69.0, 8.0, 64.0), 22.0)
	await _wait(0.5)
	await _shot("harpie_1_start")   # both still walking toward the cliff
	var ticks: int = 0
	while not up.in_flight() and ticks < 100:
		_um.tick_units(0.1)
		ticks += 1
	print("Abflug hinauf bei x=%.2f, hinunter fliegt: %s (x=%.2f)" % [up.position.x,
		down.in_flight(), down.position.x])
	for i in range(8):
		_um.tick_units(0.1)
	print("an der Klippe: hinauf y=%.2f, hinunter y=%.2f" % [up.position.y, down.position.y])
	await _wait(0.3)
	await _shot("harpie_2_klippe")
	_aim(Vector3(69.0, 8.0, 64.0), 16.0, 25.0)
	await _wait(0.3)
	await _shot("harpie_3_seitlich")
	print("Standbilder in ", ProjectSettings.globalize_path(_out))
	quit()


func _build_stage() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	root.add_child(sun)
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.02, 0.025, 0.05)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.environment.ambient_light_energy = 0.75
	root.add_child(env)
	_camera = Camera3D.new()
	_camera.fov = 75.0
	_camera.far = 2000.0
	root.add_child(_camera)
	_camera.make_current()


func _aim(pivot: Vector3, boom: float, pitch_deg: float = PITCH_DEG) -> void:
	var pitch: float = deg_to_rad(pitch_deg)
	_camera.look_at_from_position(
		pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(
		ProjectSettings.globalize_path(_out).path_join(shot_name + ".png"))
