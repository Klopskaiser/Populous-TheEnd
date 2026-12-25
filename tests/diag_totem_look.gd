extends SceneTree

## TOTEM LOOK — renders the totem at rest and at work (NOT part of the suite; needs a real
## renderer, so WITHOUT --headless):
##   godot --path . -s res://tests/diag_totem_look.gd -- <output dir>
## Four totems: blue with a sacrifice inside, red at rest (both CALM), yellow WARNING at
## work, green ANGRY at rest. The follower inside is a stand-in `trainee`, the simulation
## does not run. Prints the triangles of the model and of the old box pole.
##   1_ruhe_arbeit      close-up of blue (at work) and red (at rest), camera like the game
##   2_ablauf_<n>       eight moments of the blue one, WAKE and beating
##   3_standard         the default zoom (boom 45); 3_standard_ausschnitt blown up 3x
##   4_wieder_ruhe      the blue one after the work (must look like the red one)
##   5_gedreht          entrances E/N/W at work

const SCENE: PackedScene = preload("res://scenes/buildings/totem.tscn")
const PITCH_DEG: float = 55.0

var _out: String = "user://totem_look"
var _camera: Camera3D = null
var _keep: Array = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1280, 720)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.36, 0.34, 0.33)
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
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(200.0, 200.0)
	ground.mesh = plane
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.40, 0.37, 0.34)
	ground.material_override = mat
	ground.position = Vector3(64.0, 5.0, 64.0)
	root.add_child(ground)
	_camera = Camera3D.new()
	_camera.fov = 60.0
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
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1), Tribe.new(2), Tribe.new(3)]
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, null, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	root.add_child(bm)
	bm.set_physics_process(false)
	root.add_child(wpm)
	_keep = [nav, tribes, wpm, um]

	var totems: Array[Totem] = []
	for i in range(4):
		var t: Totem = bm.place(SCENE, tribes[i], Vector2i(52 + i * 7, 60), 0, true) as Totem
		t.set_mood([Totem.Mood.CALM, Totem.Mood.CALM, Totem.Mood.WARNING, Totem.Mood.ANGRY][i])
		totems.append(t)
	var turned: Array[Totem] = []
	for i in range(3):
		turned.append(bm.place(SCENE, tribes[i], Vector2i(54 + i * 8, 30), i + 1, true) as Totem)
	print("Modell: %s, %d Dreiecke, %d Flaechen; Quader-Totem: %d Dreiecke" % [
		totems[0]._has_custom_model, _triangles(totems[0]._mesh_root),
		_surfaces(totems[0]._mesh_root), _old_triangles()])

	var blue: Totem = totems[0]
	for t in [blue, totems[2]] + turned:
		_work(t, true)
	var at: Vector3 = blue.center_world() + Vector3.UP * 2.8
	_look(at, 9.0)
	for n in range(8):
		await _wait(0.6)
		_shot("2_ablauf_%d" % (n + 1), 0)
	_look((blue.center_world() + totems[1].center_world()) * 0.5 + Vector3.UP * 2.4, 11.5)
	await _wait(0.1)
	_shot("1_ruhe_arbeit", 0)
	_look((blue.center_world() + totems[3].center_world()) * 0.5, 45.0)
	await _wait(0.1)
	_shot("3_standard", 3)
	_look(turned[1].center_world() + Vector3.UP * 2.0, 17.0)
	await _wait(0.1)
	_shot("5_gedreht", 0)
	_work(blue, false)
	_look((blue.center_world() + totems[1].center_world()) * 0.5 + Vector3.UP * 2.4, 11.5)
	await _wait(6.5)
	_shot("4_wieder_ruhe", 0)
	quit()


func _work(t: Totem, on: bool) -> void:
	if on:
		var b: Brave = Brave.new()
		_keep.append(b)
		t.trainee = b
	else:
		t.trainee = null
	if t._work_fx != null:
		t._work_fx.set_working(on, 100.0)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw


func _look(at: Vector3, boom: float) -> void:
	var p: float = deg_to_rad(PITCH_DEG)
	_camera.position = at + Vector3(0.0, sin(p), cos(p)) * boom
	_camera.look_at(at)


func _shot(name: String, cut_zoom: int) -> void:
	var img: Image = root.get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	if cut_zoom > 0:
		var size: Vector2i = Vector2i(560, 240)
		var cut: Image = img.get_region(Rect2i((img.get_size() - size) / 2 - Vector2i(0, 30), size))
		cut.resize(size.x * cut_zoom, size.y * cut_zoom, Image.INTERPOLATE_NEAREST)
		cut.save_png(_out.path_join(name + "_ausschnitt.png"))


func _meshes(node: Node) -> Array[MeshInstance3D]:
	var list: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		list.append(node)
	for c in node.get_children():
		list.append_array(_meshes(c))
	return list


func _triangles(node: Node) -> int:
	var n: int = 0
	for mi in _meshes(node):
		n += mi.mesh.get_faces().size() / 3
	return n


func _surfaces(node: Node) -> int:
	var n: int = 0
	for mi in _meshes(node):
		n += mi.mesh.get_surface_count()
	return n


## The box pole that stood here before (still built when the model is missing).
func _old_triangles() -> int:
	var t: Totem = OldTotem.new()
	t._create_visuals()
	var n: int = _triangles(t._mesh_root)
	t.free()
	return n


class OldTotem extends Totem:
	func asset_kind() -> StringName:
		return &""
