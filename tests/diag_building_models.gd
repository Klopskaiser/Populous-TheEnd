extends SceneTree

## BUILDING MODELS — renders the fire-ram workshop, the watchtower, the ritual
## chamber and the wood depot (Holzstation) from tools/gebaeude/gebaeude_bauen.py to PNG stills (NOT part of the
## suite). After rebuilding the models run `--headless --import` once, then:
##   godot --path . -s res://tests/diag_building_models.gd -- <output dir>
## WITHOUT --headless (it needs a real renderer). Without an output dir the stills
## land in user://building_models/.
##
## Stills (camera like the game: pitch -55 degrees, entrance towards the camera):
##   1_spiel   all three for tribe 0 (blue) in the front row, tribe 1 (red) behind,
##             the red workshop turned east; 1.44 m posts (a unit sprite) for scale
##   2_ramme, 3_turm, 4_ritual   close-ups of the blue ones; on the tower two posts
##             stand where the crew stands (Watchtower.crew_slot_position)
##   5_seite   the same row from the south-east, low
##   6-10      the tribe emblems up close (blue and red)
##   14_bruestung, 15_first   the tribe paint up close (tower railing, workshop ridge)
##   16_holzstation, 17_holzstation_ost   the wood depot full (25 wood = five real
##             WoodPile sprites on its slots) next to an empty one, from the south and
##             from the east (the piles are billboards, the rack must not hide them)
##   18_holzstapel   loose piles with 1..5 wood, each on its own 1 m tile (dark
##             tile marks), from the game camera: the full pile must fit its tile
##   11-13_standard   the game's default zoom (CameraRig boom 45) from the south, the
##             east and the north (Q/E yaw): the emblems are the only colour marker,
##             one has to show from every side; each also as <name>_ausschnitt, the
##             buildings cut out and blown up 3x (nearest, so the pixels stay honest)

const PITCH_DEG: float = 55.0
const RAM_SCENE: PackedScene = preload("res://scenes/buildings/fire_ram_workshop.tscn")
const TOWER_SCENE: PackedScene = preload("res://scenes/buildings/watchtower.tscn")
const RITUAL_SCENE: PackedScene = preload("res://scenes/buildings/ritual_chamber.tscn")
const DEPOT_SCENE: PackedScene = preload("res://scenes/buildings/wood_depot.tscn")
const UNIT_HEIGHT: float = 1.44

var _out_dir: String = "user://building_models"
var _camera: Camera3D = null
var _keep: Array = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	root.size = Vector2i(1600, 900)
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
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1)]
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, null, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	root.add_child(bm)
	bm.set_physics_process(false)
	root.add_child(wpm)   # the depot's stock are real piles, they must be in the tree
	_keep = [nav, tribes, wpm, um]

	var ram: Building = _finished(bm, RAM_SCENE, tribes[0], Vector2i(30, 30), 0)
	var tower: Building = _finished(bm, TOWER_SCENE, tribes[0], Vector2i(37, 32), 0)
	var ritual: Building = _finished(bm, RITUAL_SCENE, tribes[0], Vector2i(43, 32), 0)
	_finished(bm, RAM_SCENE, tribes[1], Vector2i(29, 20), 1)
	_finished(bm, TOWER_SCENE, tribes[1], Vector2i(37, 22), 0)
	_finished(bm, RITUAL_SCENE, tribes[1], Vector2i(43, 22), 0)
	var depot: WoodDepot = _finished(bm, DEPOT_SCENE, tribes[0], Vector2i(35, 37), 0) as WoodDepot
	depot.store_wood(WoodDepot.CAPACITY)
	_finished(bm, DEPOT_SCENE, tribes[0], Vector2i(37, 37), 0)
	var red_depot: WoodDepot = _finished(bm, DEPOT_SCENE, tribes[1], Vector2i(35, 25), 0) as WoodDepot
	red_depot.store_wood(12)
	_post(depot.center_world() + Vector3(-1.2, 0.0, 0.0))
	for i in range(WoodPile.MAX_AMOUNT):
		var at: Vector3 = Vector3(40.5 + 2.0 * float(i), 5.0, 40.5)
		_tile(at)
		var pile: WoodPile = wpm.create_pile_at(at)
		wpm.add_to_pile(pile, i + 1)
	for b in [ram, tower, ritual]:
		var c: Vector3 = (b as Building).center_world()
		_post(c + Vector3(float((b as Building).footprint.x) * 0.5 + 0.5, 0.0, 0.0))
	for i in range(2):
		_post((tower as Watchtower).crew_slot_position(i))

	var terrain: Terrain = Terrain.new()
	terrain.build(td)
	root.add_child(terrain)

	_aim(Vector3(39.0, 5.0, 29.0), 30.0)
	await _wait(0.5)
	await _shot("1_spiel")
	_aim(ram.center_world() + Vector3(0.0, 1.2, 0.0), 11.0)
	await _wait(0.2)
	await _shot("2_ramme")
	_aim(tower.center_world() + Vector3(0.0, 2.5, 0.0), 11.0)
	await _wait(0.2)
	await _shot("3_turm")
	_aim(ritual.center_world() + Vector3(0.0, 0.6, 0.0), 8.0)
	await _wait(0.2)
	await _shot("4_ritual")
	_camera.look_at_from_position(Vector3(52.0, 9.0, 44.0), Vector3(39.0, 6.5, 32.0), Vector3.UP)
	await _wait(0.2)
	await _shot("5_seite")
	# 6-10: the tribe emblems up close (Building.tint_emblem_surfaces), blue and red.
	var red_tower: Building = bm.get_children().filter(
		func(n: Node) -> bool: return n is Watchtower and (n as Building).tribe_id == 1)[0]
	var red_ritual: Building = bm.get_children().filter(
		func(n: Node) -> bool: return n is RitualChamber and (n as Building).tribe_id == 1)[0]
	var close: Array = [
		["6_zeichen_ramme", ram, Vector3(0.0, 2.85, 2.73)],
		["7_zeichen_turm", tower, Vector3(0.0, 2.62, 0.79)],
		["8_zeichen_ritual", ritual, Vector3(0.0, 1.28, -0.98)],
		["9_zeichen_turm_rot", red_tower, Vector3(0.0, 2.62, 0.79)],
		["10_zeichen_ritual_rot", red_ritual, Vector3(0.0, 1.28, -0.98)],
	]
	for c in close:
		var at: Vector3 = (c[1] as Building).center_world() + (c[2] as Vector3)
		_camera.look_at_from_position(at + Vector3(0.4, 1.2, 2.2), at, Vector3.UP)
		await _wait(0.15)
		await _shot(c[0])
	# 14: the tribe paint up close (Werkstattfirst, Farbkleckse an der Turmbruestung)
	var tc: Vector3 = tower.center_world()
	_camera.look_at_from_position(tc + Vector3(1.6, 6.6, 3.2), tc + Vector3(0.0, 4.9, 0.0), Vector3.UP)
	await _wait(0.15)
	await _shot("14_bruestung")
	var rc: Vector3 = ram.center_world()
	_camera.look_at_from_position(rc + Vector3(4.0, 6.0, 5.0), rc + Vector3(0.0, 2.6, 0.0), Vector3.UP)
	await _wait(0.15)
	await _shot("15_first")
	var dc: Vector3 = depot.center_world() + Vector3(1.0, 0.5, 0.0)
	_aim(dc, 7.0)
	await _wait(0.15)
	await _shot("16_holzstation")
	_aim(dc, 7.0, deg_to_rad(90.0))
	await _wait(0.15)
	await _shot("17_holzstation_ost")
	_aim(Vector3(44.5, 5.3, 40.5), 4.0)
	await _wait(0.15)
	await _shot("18_holzstapel")
	for v in [["11_standard_sued", 0.0], ["12_standard_ost", 90.0], ["13_standard_nord", 180.0]]:
		_aim(Vector3(38.0, 5.0, 27.0), 45.0, deg_to_rad(v[1]))
		await _wait(0.15)
		await _shot(v[0], _camera.unproject_position(Vector3(38.0, 5.0, 27.0)))
	print("Stills in ", ProjectSettings.globalize_path(_out_dir))
	quit()


func _finished(bm: BuildingManager, scene: PackedScene, tribe: Tribe, cell: Vector2i,
		orientation: int) -> Building:
	var b: Building = bm.place(scene, tribe, cell, orientation, false)
	for c in b._flatten_remaining.keys():
		b.work_flatten(c, 100.0)
	b._flush_deformation()
	b.wood_delivered = b.wood_cost
	b.finish_construction()
	return b


## A thin dark post as tall as a unit sprite, standing on `foot`.
func _post(foot: Vector3) -> void:
	var post: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.12, UNIT_HEIGHT, 0.12)
	post.mesh = box
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.9, 0.2)
	post.material_override = mat
	post.position = foot + Vector3(0.0, UNIT_HEIGHT * 0.5, 0.0)
	root.add_child(post)


## A flat dark 1 m x 1 m tile mark under `centre` (to measure a pile against).
func _tile(centre: Vector3) -> void:
	var mark: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.98, 0.02, 0.98)
	mark.mesh = box
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.3, 0.2)
	mark.material_override = mat
	mark.position = centre + Vector3(0.0, 0.01, 0.0)
	root.add_child(mark)


## yaw 0 looks north from the south; positive yaw swings the camera east.
func _aim(pivot: Vector3, boom: float, yaw: float = 0.0) -> void:
	var pitch: float = deg_to_rad(PITCH_DEG)
	var back: Vector3 = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_camera.look_at_from_position(pivot + back * boom, pivot, Vector3.UP)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String, crop_centre: Vector2 = Vector2(-1.0, -1.0)) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png(_out_dir.path_join(shot_name + ".png"))
	if crop_centre.x < 0.0:
		return
	var size: Vector2i = Vector2i(400, 260)
	var corner: Vector2i = (Vector2i(crop_centre) - size / 2).clamp(
		Vector2i.ZERO, img.get_size() - size)
	var cut: Image = img.get_region(Rect2i(corner, size))
	cut.resize(size.x * 3, size.y * 3, Image.INTERPOLATE_NEAREST)
	cut.save_png(_out_dir.path_join(shot_name + "_ausschnitt.png"))
