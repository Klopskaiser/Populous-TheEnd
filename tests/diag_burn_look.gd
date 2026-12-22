extends SceneTree

## BRENNEN — die gemeinsame 2D-Flamme (StatusFxRenderer) an Golems, Fahrzeugen,
## Braves und einem Baum als PNG-Standbilder (NICHT Teil der Suite).
##
## Ohne --headless aufrufen (ein Fenster oeffnet sich fuer einige Sekunden):
##   godot --path . -s res://tests/diag_burn_look.gd -- <Ausgabeordner>
## Ohne Ordner landen die Bilder in user://burn_look/.
##
## Aufstellung (links nach rechts): drei Braves, kleiner Golem, Katapult,
## Feuerramme (brennt und spuckt ihren Flammenstrahl), Luftschiff, Baum; dahinter ein ausgewachsener Golem und ein
## Daemonengolem. Alle brennen dauerhaft (Brandzeit kuenstlich hoch, kein Tick).
##
## Bilder (Kamera wie im Spiel: Neigung -55 Grad, fov 75):
##   brennen_1_uebersicht        alles aus Spielhoehe
##   brennen_2_golem_gross       der grosse Golem nah, flacher von vorn (20 Grad)
##   brennen_3_fahrzeuge         Katapult, Feuerramme, Luftschiff nah
##   brennen_4_klein             Braves und kleiner Golem nah
##   brennen_5_golem_gross_b     wie 2, 0,23 s spaeter (Flackern vergleichen)

const PITCH_DEG: float = 55.0
const GROUND_Y: float = 5.0

var _out: String = "user://burn_look"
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
	for i in range(td.heights.size()):
		td.heights[i] = GROUND_Y
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1)]
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	get_root().add_child(tm)
	tm.set_physics_process(false)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	_um = UnitManager.new()
	_um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, _um, wpm)
	_um.building_manager = bm
	var ur: UnitRenderer = UnitRenderer.new()
	get_root().add_child(ur)
	_um.unit_renderer = ur
	get_root().add_child(_um)
	_um.set_physics_process(false)
	_build_stage()
	var fx: StatusFxRenderer = StatusFxRenderer.new()
	get_root().add_child(fx)
	fx.setup(_um, tm)

	# Front row.
	for i in range(3):
		var b: Unit = _um.spawn_unit(load("res://scenes/units/brave.tscn"), 0,
			Vector3(40.0 + float(i) * 1.6, GROUND_Y, 70.0))
		b._burn_time = 9999.0
	var small: Golem = _golem("res://scenes/units/golem.tscn", Vector3(50, GROUND_Y, 70), 0)
	small._burn_time = 9999.0
	var cat: CrewedVehicle = _um.spawn_unit(load("res://scenes/units/siege_engine.tscn"), 0,
		Vector3(60, GROUND_Y, 70)) as CrewedVehicle
	cat._vehicle_burn = 9999.0
	var ram: FireRam = _um.spawn_unit(load("res://scenes/units/fire_ram.tscn"), 1,
		Vector3(68, GROUND_Y, 70)) as FireRam
	ram._fire_hits = 2
	# Its flame beam as well (same material), pointing at the camera's right.
	ram.facing = Vector3(1, 0, 0)
	ram._heading = ram.facing
	ram.rotation.y = atan2(ram.facing.x, ram.facing.z)
	ram._show_flame_cone(true)
	ram._tick_visual(0.016)
	var ship: Airship = _um.spawn_unit(load("res://scenes/units/airship.tscn"), 0,
		Vector3(77, GROUND_Y, 70)) as Airship
	ship._hull_on_fire = true
	var tree: TreeResource = tm.spawn_tree(nav.world_to_cell(Vector3(86, GROUND_Y, 70)), 3)
	tree.ignite()
	tree._burn_time = 9999.0
	# Back row: the big ones.
	var big: Golem = _golem("res://scenes/units/golem.tscn", Vector3(52, GROUND_Y, 48), 99)
	big._burn_time = 9999.0
	var demon: Golem = _golem("res://scenes/units/demon_golem.tscn",
		Vector3(80, GROUND_Y, 46), 99)
	demon._burn_time = 9999.0
	print("Golem gross %.1f m (Flamme x%.1f), klein %.1f m (x%.1f)" % [
		big.height_m(), big.burn_fx_scale(), small.height_m(), small.burn_fx_scale()])

	_aim(Vector3(64, GROUND_Y + 4.0, 62), 62.0)
	await _wait(0.6)
	await _shot("brennen_1_uebersicht")
	_aim(big.position + Vector3(0, big.height_m() * 0.45, 0), big.height_m() * 2.2, 20.0)
	await _wait(0.3)
	await _shot("brennen_2_golem_gross")
	await _wait(0.23)
	await _shot("brennen_5_golem_gross_b")
	_aim(Vector3(68, GROUND_Y + 1.5, 70), 22.0)
	await _wait(0.3)
	await _shot("brennen_3_fahrzeuge")
	_aim(Vector3(46, GROUND_Y + 1.0, 70), 12.0)
	await _wait(0.3)
	await _shot("brennen_4_klein")
	print("Stills in ", ProjectSettings.globalize_path(_out))
	quit()


## A golem shown at its final size for `kills` credited kills (0 = fresh).
func _golem(scene: String, at: Vector3, kills: int) -> Golem:
	var g: Golem = _um.spawn_unit(load(scene), 0, at) as Golem
	for i in range(kills):
		if g.is_full_size():
			break
		g._credit_kill()
	g._stretch_queued = false
	g._rise = 1.0
	g._shown_size = g.size_factor()
	if g._model != null:
		g._model.scale = g.model_scale() * g._shown_size
	g.facing = Vector3(0.3, 0, 1).normalized()
	g.snap_heading()
	g.tick(0.016)
	return g


func _build_stage() -> void:
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(300, 300)
	ground.mesh = plane
	ground.position = Vector3(64, GROUND_Y, 64)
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
