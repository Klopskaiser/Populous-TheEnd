extends SceneTree

## THORNS — the thorn bush next to the magic thorns, a magic hedge and a fire ram burning its
## way through, as PNG stills (NOT part of the suite). Without --headless:
##   godot --path . -s res://tests/diag_thorns_look.gd -- <output dir>
## Without a dir the stills land in user://thorns_look/.
##
##   dornen_1_vergleich   thorn bush (left) and magic thorns in the three stages, braves for scale
##   dornen_2_nah         the two bushes close up
##   dornen_3_spiel       hedges of both kinds from the game's default zoom
##   dornen_4_ramme       the ram burning the magic hedge
##   dornen_5_bresche     the breach it leaves

const GROUND_Y: float = 5.0
const TICK: float = 1.0 / 30.0

var _out: String = "user://thorns_look"
var _camera: Camera3D = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] != "":
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1600, 900)
	_run()


func _run() -> void:
	await process_frame
	var td: TerrainData = TerrainData.new()
	for vz in range(td.size + 1):
		for vx in range(td.size + 1):
			td.set_vertex_height(vx, vz, GROUND_Y)
	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	root.add_child(terrain)
	var nav: NavGrid = NavGrid.new(td)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	root.add_child(tm)
	tm.set_physics_process(false)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [Tribe.new(0), Tribe.new(1)] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var ur: UnitRenderer = UnitRenderer.new()
	root.add_child(ur)
	um.unit_renderer = ur
	root.add_child(um)
	um.set_physics_process(false)
	_light()
	var fx: StatusFxRenderer = StatusFxRenderer.new()
	root.add_child(fx)
	fx.setup(um, tm)

	tm.spawn_tree(Vector2i(40, 40), 2, TreeResource.TreeType.THORN)
	for s in range(3):
		tm.spawn_tree(Vector2i(45 + s * 5, 40), 2 - s, TreeResource.TreeType.MAGIC_THORN)
	for x in [42, 47, 52]:
		um.spawn_unit(load("res://scenes/units/brave.tscn"), 0, nav.cell_to_world(Vector2i(x, 42)))
	# Hedges, three deep: normal on the left, magic on the right.
	for row in range(3):
		for i in range(10):
			tm.spawn_tree(Vector2i(44 + i * 2, 70 + row * 2), 2, TreeResource.TreeType.THORN)
			tm.spawn_tree(Vector2i(66 + i * 2, 70 + row * 2), 2, TreeResource.TreeType.MAGIC_THORN)
	var ram: FireRam = um.spawn_unit(load("res://scenes/units/fire_ram.tscn"), 0,
		nav.cell_to_world(Vector2i(75, 84))) as FireRam
	for i in range(3):
		var b: Unit = um.spawn_unit(load("res://scenes/units/brave.tscn"), 0, ram.position + Vector3(1, 0, i))
		b.order_crew(ram)

	_aim(nav.cell_to_world(Vector2i(47, 41)), 13.0, 40.0)
	await _shot("dornen_1_vergleich")
	_aim(nav.cell_to_world(Vector2i(42, 40)) + Vector3(0.5, 0.9, 0), 6.0, 22.0)
	await _shot("dornen_2_nah")
	_aim(nav.cell_to_world(Vector2i(65, 74)), 34.0, 55.0)
	await _shot("dornen_3_spiel")
	for i in range(300):
		_tick(um, tm)
	var bush: TreeResource = tm.tree_at(Vector2i(76, 72))
	print("Befehl angenommen: ", ram.order_burn_thorns(bush))
	_aim(nav.cell_to_world(Vector2i(75, 76)), 20.0, 45.0)
	var ticks: int = 0
	var shot: bool = false
	while ram.state == Unit.State.ATTACK and ticks < 6000:
		_tick(um, tm)
		ticks += 1
		if not shot and ram._flame_time > 0.0 and ram._flame_time < 0.6 and tm.trees.size() < 62:
			shot = true
			ram._tick_visual(TICK)
			await _shot("dornen_4_ramme")
	for i in range(90):
		_tick(um, tm)
	await _shot("dornen_5_bresche")
	print("Bresche nach %.0f s mit %d Leuten, %d Buesche stehen" % [ticks * TICK, ram.active_crew_count(), tm.trees.size()])
	print("Bilder in ", ProjectSettings.globalize_path(_out))
	quit()


func _tick(um: UnitManager, tm: TreeManager) -> void:
	for u in um.units.duplicate():
		if is_instance_valid(u):
			u.tick(TICK)
	um.tick(TICK)
	tm.tick(TICK)


func _light() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.6, 0.8)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.environment.ambient_light_energy = 0.7
	root.add_child(env)
	_camera = Camera3D.new()
	_camera.fov = 60.0
	_camera.far = 2000.0
	root.add_child(_camera)
	_camera.make_current()


func _aim(pivot: Vector3, boom: float, pitch_deg: float) -> void:
	var pitch: float = deg_to_rad(pitch_deg)
	_camera.look_at_from_position(pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


func _shot(shot_name: String) -> void:
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(_out).path_join(shot_name + ".png"))
