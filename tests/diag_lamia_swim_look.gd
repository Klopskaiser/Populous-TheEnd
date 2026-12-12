extends SceneTree

## LAMIA SCHWIMMT — die Lamia im Wasser (Unit._swim_drop, Balance.LAMIA_SWIM_SINK_FRAC)
## neben sich selbst an Land, als PNG-Standbilder (NICHT Teil der Suite).
##
## Ohne --headless aufrufen (ein Fenster oeffnet sich fuer einige Sekunden):
##   godot --path . -s res://tests/diag_lamia_swim_look.gd -- <Ausgabeordner>
## Ohne Ordner landen die Bilder in user://lamia_swim_look/.
##
## Aufstellung: ein See mit flachem Strand. Am Ufer stehen eine Lamia und ein Brave,
## im Wasser schwimmen zwei Lamien (eine steht, eine schwimmt los).
##   lamia_1_spielhoehe   aus Spielhoehe (Neigung 55 Grad, 30 m)
##   lamia_2_nah          naeher (14 m)
##   lamia_3_flach        flacher von der Seite (25 Grad, 12 m)

const PITCH_DEG: float = 55.0
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const LAKE_FROM: int = 60
const LAKE_TO: int = 100

var _out: String = "user://lamia_swim_look"
var _camera: Camera3D = null
var _um: UnitManager = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] != "":
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	_run()


func _lake_height(x: int) -> float:
	var d: int = maxi(LAKE_FROM - x, x - LAKE_TO)
	return 0.5 if d <= 0 else minf(5.0, 0.5 + 1.2 * float(d))


func _run() -> void:
	await process_frame
	var td: TerrainData = TerrainData.new()
	for z in range(td.verts):
		for x in range(td.verts):
			td.set_vertex_height(x, z, _lake_height(x))
	var nav: NavGrid = NavGrid.new(td)
	var lamia: Tribe = Tribe.new(0)
	lamia.shaman_kind = ShamanKind.LAMIA
	var tribes: Array[Tribe] = [lamia, Tribe.new(1)]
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
	var wfx: WaterFxRenderer = WaterFxRenderer.new()
	root.add_child(wfx)
	wfx.setup(_um)
	_build_stage()

	var shore: Unit = _um.spawn_unit(SHAMAN_SCENE, 0, Vector3(54.0, 0.0, 64.0))
	shore.facing = Vector3(0.3, 0.0, 1.0).normalized()
	var brave: Unit = _um.spawn_unit(BRAVE_SCENE, 0, Vector3(53.0, 0.0, 66.5))
	brave.facing = Vector3(0.3, 0.0, 1.0).normalized()
	var swim: Unit = _um.spawn_unit(SHAMAN_SCENE, 0, Vector3(54.0, 0.0, 61.0))
	swim.position = Vector3(64.0, 0.0, 64.0)
	swim._snap_to_ground()
	swim.facing = Vector3(0.3, 0.0, 1.0).normalized()
	var mover: Unit = _um.spawn_unit(SHAMAN_SCENE, 0, Vector3(54.0, 0.0, 59.0))
	mover.position = Vector3(66.0, 0.0, 60.0)
	mover._snap_to_ground()
	mover.order_move(Vector3(90.0, 0.0, 60.0))
	print("Lamia im Wasser: y=%.2f, tiefer gezeichnet um %.2f m" % [swim.position.y, swim._swim_drop])
	for i in range(6):
		_um.tick_units(0.1)
	_aim(Vector3(60.0, 2.5, 63.0), 30.0)
	await _wait(0.5)
	await _shot("lamia_1_spielhoehe")
	_aim(Vector3(60.0, 2.5, 63.0), 14.0)
	await _wait(0.3)
	await _shot("lamia_2_nah")
	_aim(Vector3(60.0, 2.5, 63.0), 12.0, 25.0)
	await _wait(0.3)
	await _shot("lamia_3_flach")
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
