extends SceneTree

## VERSTÄRKTER WACHTURM (2026-12-28) — stills of the rotating platform with the Bolzenwerfer
## and its crew. NOT part of the suite. Needs a real renderer, run it WITHOUT --headless:
##   godot --path . -s res://tests/diag_tower_ballista_look.gd -- <output dir>
##
##   turm_1_reihe     destruction stages 0-3 with crew, camera like the game
##   turm_2_flach     aiming far, from the side
##   turm_3_steil     aiming at the foot of the wall, from the side
##   turm_4_nah       the platform from above right
##   turm_5_schuss    bolts in flight and a burst, camera like the game
##   turm_6_bau       build stages 1-4 and finished

const RTOWER: PackedScene = preload("res://scenes/buildings/reinforced_watchtower.tscn")
const WARRIOR: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const BRAVE: PackedScene = preload("res://scenes/units/brave.tscn")

var _out: String = "user://tower_ballista"
var _camera: Camera3D = null
var _um: UnitManager = null
var _bm: BuildingManager = null
var _keep: Array = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.6, 0.8)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.7
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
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
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1)]
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	_um = UnitManager.new()
	_um.setup(td, nav, tribes, null, wpm)
	var renderer: UnitRenderer = UnitRenderer.new()
	root.add_child(renderer)
	_um.unit_renderer = renderer
	root.add_child(_um)
	_um.set_physics_process(false)
	_um.set_process(false)
	_bm = BuildingManager.new()
	_bm.setup(td, nav, _um, wpm)
	_um.building_manager = _bm
	root.add_child(_bm)
	_bm.set_physics_process(false)
	_keep = [nav, tribes, wpm]
	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	root.add_child(terrain)

	var row: Array[ReinforcedWatchtower] = []
	for i in range(4):
		var t: ReinforcedWatchtower = _bm.place(RTOWER, tribes[0], Vector2i(50 + i * 6, 60), 0, true) as ReinforcedWatchtower
		for s in [FIREWARRIOR, WARRIOR, FIREWARRIOR]:
			t.admit_crew(_um.spawn_unit(s, 0, t.edge_spawn_position()))
		t.ballista.yaw = -0.6 + 0.5 * i
		row.append(t)
	for i in range(1, 4):
		row[i].apply_destruction_stages(i)
	for i in range(5):
		var b: Building = _bm.place(RTOWER, tribes[0], Vector2i(50 + i * 5, 80), 0, false)
		for c in b._flatten_remaining.keys():
			b.work_flatten(c, 100.0)
		b._flush_deformation()
		b.wood_delivered = b.wood_cost
		if i == 4:
			b.finish_construction()
		else:
			b.add_build_progress([0.1, 0.35, 0.6, 0.85][i])
	_settle(row)
	_look(Vector3(60.5, 7.5, 61.5), 24.0, 0.0, 55.0)
	await _shot("turm_1_reihe")
	_look(Vector3(62.5, 7.0, 81.5), 24.0, 0.0, 45.0)
	await _shot("turm_6_bau")

	var t0: ReinforcedWatchtower = row[0]
	var top: Vector3 = t0.center_world() + Vector3(0, 6.3, 0.5)
	t0.ballista.yaw = 0.0
	t0.ballista.tilt = 0.35
	_settle([t0])
	_look(top, 7.0, -PI * 0.5, 8.0)
	await _shot("turm_2_flach")
	t0.ballista.tilt = 1.5
	_look(top, 7.0, -PI * 0.5, 8.0)
	await _shot("turm_3_steil")
	t0.ballista.tilt = 0.6
	_look(top, 6.0, 0.6, 40.0)
	await _shot("turm_4_nah")

	var foes: Array[Unit] = []
	for i in range(7):
		var u: Unit = _um.spawn_unit(BRAVE, 1, t0.center_world() + Vector3(-6.0 + i * 0.7, 0.0, 6.0 + (i % 3) * 0.7))
		u.max_health = 900
		u.health = 900
		foes.append(u)
	for k in range(40):
		_um.tick(0.05)
		_um.tick_units(0.05)
		t0.tick(0.05)
		await process_frame
	_look(t0.center_world() + Vector3(-2.0, 1.5, 3.0), 20.0, 0.0, 55.0)
	await _shot("turm_5_schuss")
	print("Stills in ", ProjectSettings.globalize_path(_out))
	quit()


## Crew to their places at the present heading, without letting the ballista move.
func _settle(towers: Array) -> void:
	for t in towers:
		for i in range(t.crew.size()):
			t.crew[i].position = t.crew_slot_position(i)
			t.crew[i]._sync_soa_pos()
			t.crew[i].facing = t.ballista.heading()


func _look(at: Vector3, dist: float, yaw: float, pitch_deg: float) -> void:
	var p: float = deg_to_rad(pitch_deg)
	_camera.position = at + Vector3(sin(yaw) * cos(p), sin(p), cos(yaw) * cos(p)) * dist
	_camera.look_at(at)


func _shot(name: String) -> void:
	for i in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
