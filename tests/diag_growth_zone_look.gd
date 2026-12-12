extends SceneTree

## BAUMWACHSTUM — Wachstumskreis des Zaubers mit Ring und grünen Funken
## (GrowthZoneLook, TreeManager._rebuild_zone_mesh) als PNG-Standbilder (NICHT
## Teil der Suite).
##
## Ohne --headless aufrufen (ein Fenster oeffnet sich fuer einige Sekunden):
##   godot --path . -s res://tests/diag_growth_zone_look.gd -- <Ausgabeordner>
## Ohne Ordner landen die Bilder in user://growth_zone_look/.
##
## Bilder (Kamera wie im Spiel: Neigung -55 Grad, fov 75):
##   wachstum_1_spielhoehe   der Kreis mit ein paar jungen Baeumen aus Spielhoehe
##   wachstum_2_nah          naeher dran
##   wachstum_3_nah_b        wie 2, 0,4 s spaeter (die Funken steigen)

const PITCH_DEG: float = 55.0
const GROUND_Y: float = 5.0
const CENTRE: Vector3 = Vector3(64, GROUND_Y, 64)

var _out: String = "user://growth_zone_look"
var _camera: Camera3D = null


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
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	get_root().add_child(tm)
	tm.set_physics_process(false)
	_build_stage()
	for off in [Vector3(-1.5, 0, -1), Vector3(1.8, 0, 0.5), Vector3(-0.5, 0, 2.2), Vector3(5.5, 0, -1)]:
		tm.spawn_tree(nav.world_to_cell(CENTRE + off), 1)
	# Five seconds into the zone: the motes are fully faded in.
	tm.add_growth_zone(CENTRE, Balance.TREE_GROWTH_SPELL_DURATION - 5.0)
	tm._rebuild_zone_mesh()
	_aim(CENTRE, 30.0)
	await _wait(1.0)
	await _shot("wachstum_1_spielhoehe")
	_aim(CENTRE + Vector3(0, 0.6, 0), 12.0)
	await _wait(0.3)
	await _shot("wachstum_2_nah")
	await _wait(0.4)
	await _shot("wachstum_3_nah_b")
	print("Stills in ", ProjectSettings.globalize_path(_out))
	quit()


func _build_stage() -> void:
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(300, 300)
	ground.mesh = plane
	ground.position = CENTRE
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.52, 0.3)
	ground.material_override = gm
	get_root().add_child(ground)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	get_root().add_child(sun)
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.02, 0.025, 0.05)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.environment.ambient_light_energy = 0.75
	get_root().add_child(env)
	_camera = Camera3D.new()
	_camera.fov = 75.0
	_camera.far = 2000.0
	get_root().add_child(_camera)
	_camera.make_current()


func _aim(pivot: Vector3, boom: float, pitch_deg: float = PITCH_DEG) -> void:
	var pitch: float = deg_to_rad(pitch_deg)
	_camera.look_at_from_position(
		pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png(
		ProjectSettings.globalize_path(_out).path_join(shot_name + ".png"))
