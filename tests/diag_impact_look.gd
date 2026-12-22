extends SceneTree

## IMPACT LOOK — the shattering siege stones (ImpactBurst) as PNG stills (NOT part of the
## suite). Needs a real renderer, so run it WITHOUT --headless:
##   godot --path . -s res://tests/diag_impact_look.gd -- <output dir>
##
## Stills (camera like the game: pitch -55 degrees; the yellow post is 1.44 m, a unit):
##   zeit_<n>      left to right stone, iron ball, firestorm stone on grass, splash in the
##                 water, at ages 0.05 / 0.15 / 0.35 / 0.7 / 1.2 s from close by
##   standard_<n>  the same at the game's default zoom (boom 45)
##   haus_<n>      a real shot at a hut: the burst shows on the wall towards the shooter
## The console prints the frame time with 40 bursts alive and with none.

const PITCH_DEG: float = 55.0
const AGES: Array[float] = [0.05, 0.15, 0.35, 0.7, 1.2]

var _out_dir: String = "user://impact_look"
var _camera: Camera3D = null
var _td: TerrainData = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	root.size = Vector2i(1600, 900)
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
	_td = TerrainData.new()
	for vz in range(_td.verts):
		for vx in range(_td.verts):
			var h: float = 6.0 + 0.2 * sin(float(vx) * 0.7) * cos(float(vz) * 0.6)
			if vx > 72:
				h = 0.5   # the sea in the east
			elif vx < 50:
				h = 6.0 + float(50 - vx) * 0.5   # a slope in the west
			_td.set_vertex_height(vx, vz, h)
	var terrain: Terrain = Terrain.new()
	terrain.build(_td)
	root.add_child(terrain)
	var post: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.1, 1.44, 0.1)
	post.mesh = box
	post.position = Vector3(64.5, 6.72, 62.5)
	root.add_child(post)
	var n: int = 0
	for age: float in AGES:
		n += 1
		var made: Array[ImpactBurst] = []
		made.append(_burst(46.0, ImpactBurst.Style.STONE, SiegeShot.BURST_POWER_STONE, age))
		made.append(_burst(54.0, ImpactBurst.Style.STONE, SiegeShot.BURST_POWER_STONE, age))
		made.append(_burst(61.0, ImpactBurst.Style.IRON, SiegeShot.BURST_POWER_IRON, age))
		made.append(_burst(68.0, ImpactBurst.Style.STONE, FireballBolt.BURST_POWER, age))
		made.append(_burst(76.0, ImpactBurst.Style.STONE, SiegeShot.BURST_POWER_STONE, age))
		_aim(Vector3(61.0, 6.0, 62.0), 14.0)
		await _shot("zeit_%d" % n)
		_aim(Vector3(61.0, 6.0, 62.0), 45.0)
		await _shot("standard_%d" % n)
		for b in made:
			b.queue_free()
		await process_frame
	await _house()
	await _measure()
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


## A burst frozen at `age`.
func _burst(x: float, style: ImpactBurst.Style, power: float, age: float) -> ImpactBurst:
	var b: ImpactBurst = ImpactBurst.create(root, Vector3(x, _td.get_height(x, 62.0), 62.0),
		style, power, _td)
	b.set_process(false)
	b.set_instance_shader_parameter(&"age", age)
	return b


## A real catapult shot from the south-west at an enemy hut.
func _house() -> void:
	var nav: NavGrid = NavGrid.new(_td)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(_td)
	var um: UnitManager = UnitManager.new()
	um.setup(_td, nav, [Tribe.new(0), Tribe.new(1)] as Array[Tribe], null, wpm)
	um.set_physics_process(false)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(_td, nav, um, wpm)
	bm.set_physics_process(false)
	for n: Node in [wpm, um, bm]:
		root.add_child(n)
	var hut: Building = bm.place(load("res://scenes/buildings/hut.tscn"), um.tribes[1],
		Vector2i(58, 72), 0, true)
	var to: Vector3 = hut.center_world()
	var shot: SiegeShot = SiegeShot.new()
	shot.setup(0, to + Vector3(-9.0, 0.0, 7.0), to, null, um, _td, bm)
	um.register_projectile(shot)
	while is_instance_valid(shot) and not shot.done:
		shot.tick(1.0 / 30.0)
	_aim(to, 14.0)
	for i in range(4):
		await create_timer(0.09).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_out_dir.path_join("haus_%d.png" % (i + 1)))
	print("Einschlag am Haus: %d Splitterwolke(n)" % ImpactBurst.alive_count())


func _measure() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for count: int in [0, 5, ImpactBurst.MAX_ALIVE]:
		var made: Array[ImpactBurst] = []
		for i in range(count):
			made.append(_burst(48.0 + float(i % 10) * 2.4, ImpactBurst.Style.STONE, 1.0, 0.3))
			made.back().position.z += float(i / 10) * 3.0 - 4.0
		for i in range(30):
			await process_frame
		var gpu: float = 0.0
		var cpu: float = 0.0
		for i in range(200):
			await process_frame
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
		print("%2d Einschlaege: GPU %.3f ms, CPU %.3f ms, Zeichenaufrufe %d" % [count, gpu / 200.0,
			cpu / 200.0, RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		for b in made:
			b.queue_free()
		await process_frame


func _aim(pivot: Vector3, boom: float) -> void:
	var pitch: float = deg_to_rad(PITCH_DEG)
	_camera.look_at_from_position(
		pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


func _shot(shot_name: String) -> void:
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out_dir.path_join(shot_name + ".png"))
