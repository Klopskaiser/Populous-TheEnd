extends SceneTree

## ANIMAL FARM LOOK — renders the animal farm model (tools/gebaeude/modelle/tierfarm.py,
## assets/models/buildings/animal_farm.glb) to PNG stills (NOT part of the suite).
## There is no building scene for it yet: the raw GLB is placed on a stage, the tribe
## emblems tinted (Building.tint_emblem_surfaces), the inner skeleton built with
## BuildingSkeleton.create and the work effects with BuildingWorkFx.create, as
## Building._try_load_custom_model does.
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens for some seconds):
##   godot --path . -s res://tests/diag_animal_farm_look.gd -- <output dir>
## Without an output dir the stills land in user://animal_farm_look/.
##
## Stills (prefix farm_):
##   1_schraeg_vorn     front left, close, blue
##   2_spiel            game pitch (55 deg) from the south, close
##   3_standard         the game's default zoom (boom 45, pitch 55, fov 75), plus
##                      3_standard_ausschnitt (threefold enlarged crop, nearest)
##   4_oben             straight down (RTS plan view)
##   5_seite_ost        from the east, low
##   6_hinten_rot       from the north-west, red
##   7_zerfall          destruction stages 0-3 side by side, game pitch
##   8_zerfall_2, 9_zerfall_3   stages 2 and 3 close, front left
##   10_tiere_gedreht   every tier_* node turned by 90 deg about its own origin: each
##                      animal must turn on the spot (origin under the animal)
##   11_arbeit          work effects running (6 s warm-up), front left
##   12_lager           meat store with 4 of 10 pieces shown (meat_01..04) and five full
##                      wood piles (WoodPile sprites, 5 wood each) on WOOD_SLOTS, game pitch,
##                      plus 13_lager_standard (default zoom) with its _ausschnitt
##   14_arbeit_pose     work pose (since 2026-12-21): deer heads lowered (<deer>_kopf turned
##                      by GRAZE_DEG about its local z), monkey 1 lifted by HOP_M, the tail
##                      of monkey 2 swung by TAIL_DEG about its local x; game pitch, plus
##                      15_arbeit_pose_seite (low, from the south-east)
##   16_schlaf          sleeping: awake animals hidden, the <animal>_schlaf nodes shown, game
##                      pitch, plus 17_schlaf_standard (default zoom) with its _ausschnitt
## All other stills show the awake animals only (the game never shows both).
## messwerte.txt: animal, head/tail, sleeping and meat nodes (position, bottom of the mesh),
## triangles, bounding box.

const GLB: String = "models/buildings/animal_farm.glb"
const KIND: StringName = &"animal_farm"
const ANIMALS: Array[String] = ["tier_hirsch_1", "tier_reh_1", "tier_reh_2",
	"tier_affe_1", "tier_affe_2"]
## Grazing: head node (child of the deer, origin in the neck joint) and its angle about the
## node's local z (negative = muzzle down), from tools/gebaeude/modelle/tierfarm.py.
const GRAZE_DEG: Dictionary = {"tier_hirsch_1_kopf": -87.0, "tier_reh_1_kopf": -86.0,
	"tier_reh_2_kopf": -48.0}
const HOP_NODE: String = "tier_affe_1"
const HOP_M: float = 0.25
const TAIL_NODE: String = "tier_affe_2_schwanz"
const TAIL_DEG: float = 15.0
const SLEEP_SUFFIX: String = "_schlaf"
## Meat store nodes; the number is the fill order (the game shows the first n).
const MEAT_COUNT: int = 10
## Wood store slots proposed for the game (model space, game axes x/z): kept free in the model.
const WOOD_SLOTS: Array[Vector2] = [Vector2(-0.40, 1.95), Vector2(-1.25, 1.95), Vector2(-2.10, 1.95),
	Vector2(-2.95, 1.95), Vector2(-2.95, 1.25)]
const WORK_WARMUP: float = 6.0

var _out_dir: String = "user://animal_farm_look"
var _stage: Node3D = null
var _camera: Camera3D = null
var _report: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	root.size = Vector2i(1600, 900)
	_build_world()
	_run()


func _run() -> void:
	await process_frame
	_reset_stage()
	var farm: Node3D = _add(Vector3.ZERO, 0)
	if farm == null:
		_finish()
		return
	_measure(farm)
	_add_post(Vector3(4.0, 0.0, 2.0))
	_aim(Vector3(0.0, 1.0, 0.0), 12.5, 33.0, 25.0, 40.0)
	await _wait(0.1)
	await _shot("1_schraeg_vorn")
	_aim(Vector3(0.0, 0.8, 0.0), 14.0, 55.0, 0.0, 40.0)
	await _wait(0.05)
	await _shot("2_spiel")
	_aim(Vector3(0.0, 0.6, 0.0), 45.0, 55.0, 0.0, 75.0)
	await _wait(0.05)
	await _shot("3_standard", _camera.unproject_position(Vector3(0.0, 0.6, 0.0)))
	_aim(Vector3(0.0, 0.0, 0.0), 14.0, 89.0, 0.0, 40.0)
	await _wait(0.05)
	await _shot("4_oben")
	_aim(Vector3(0.0, 1.0, 0.0), 12.5, 22.0, 90.0, 40.0)
	await _wait(0.05)
	await _shot("5_seite_ost")
	Building.tint_emblem_surfaces(farm, Unit.TRIBE_COLORS[1])
	_aim(Vector3(0.0, 1.0, 0.0), 12.5, 33.0, 215.0, 40.0)
	await _wait(0.05)
	await _shot("6_hinten_rot")

	# Destruction stages 0..3 side by side (skeleton like in the game).
	_reset_stage()
	var rows: Array[Node3D] = []
	for i in range(4):
		var m: Node3D = _add(Vector3(-12.0 + 8.0 * float(i), 0.0, 0.0), 0)
		var sk: BuildingSkeleton = BuildingSkeleton.create(KIND, m)
		if sk == null:
			_report.append("KEIN SKELETT fuer %s" % KIND)
		else:
			sk.show_destruction_stage(i)
		rows.append(m)
	_aim(Vector3(0.0, 0.6, 0.0), 30.0, 55.0, 0.0, 40.0)
	await _wait(0.1)
	await _shot("7_zerfall")
	_aim(Vector3(4.0, 1.0, 0.0), 12.5, 33.0, 25.0, 40.0)
	await _wait(0.05)
	await _shot("8_zerfall_2")
	_aim(Vector3(12.0, 1.0, 0.0), 12.5, 33.0, 25.0, 40.0)
	await _wait(0.05)
	await _shot("9_zerfall_3")

	# Animals turned about their own origin.
	_reset_stage()
	farm = _add(Vector3.ZERO, 0)
	for n in ANIMALS:
		var a: Node3D = farm.find_child(n, true, false) as Node3D
		if a != null:
			a.rotate_y(PI * 0.5)
	_aim(Vector3(1.5, 0.4, 0.0), 8.5, 60.0, 0.0, 40.0)
	await _wait(0.05)
	await _shot("10_tiere_gedreht")

	# Work effects.
	_reset_stage()
	farm = _add(Vector3.ZERO, 0)
	var fx: BuildingWorkFx = BuildingWorkFx.create(KIND, 17)
	if fx == null:
		_report.append("KEINE EFFEKTE fuer %s" % KIND)
	else:
		farm.add_child(fx)
		fx.set_working(true, 0.0)
	await _wait(WORK_WARMUP)
	_aim(Vector3(0.0, 1.6, 0.0), 14.0, 35.0, 25.0, 40.0)
	await _wait(0.05)
	await _shot("11_arbeit")

	# Meat store partly filled, wood store full.
	_reset_stage()
	farm = _add(Vector3.ZERO, 0)
	for i in range(MEAT_COUNT):
		var m: Node3D = farm.find_child("meat_%02d" % (i + 1), true, false) as Node3D
		if m != null:
			m.visible = i < 4
	for slot in WOOD_SLOTS:
		var pile: WoodPile = WoodPile.new()
		pile.amount = WoodPile.MAX_AMOUNT
		pile.position = Vector3(slot.x, 0.0, slot.y)
		_stage.add_child(pile)
	_aim(Vector3(0.0, 0.8, 0.0), 14.0, 55.0, 0.0, 40.0)
	await _wait(0.1)
	await _shot("12_lager")
	_aim(Vector3(0.0, 0.6, 0.0), 45.0, 55.0, 0.0, 75.0)
	await _wait(0.05)
	await _shot("13_lager_standard", _camera.unproject_position(Vector3(0.0, 0.6, 0.0)))

	# Work pose: heads down, monkey 1 up, tail of monkey 2 swung.
	_reset_stage()
	farm = _add(Vector3.ZERO, 0)
	for n in GRAZE_DEG:
		var head: Node3D = farm.find_child(n, true, false) as Node3D
		if head == null:
			_report.append("FEHLT: Knoten %s" % n)
		else:
			head.rotate_object_local(Vector3(0.0, 0.0, 1.0), deg_to_rad(float(GRAZE_DEG[n])))
	var hop: Node3D = farm.find_child(HOP_NODE, true, false) as Node3D
	if hop != null:
		hop.position.y += HOP_M
	var tail: Node3D = farm.find_child(TAIL_NODE, true, false) as Node3D
	if tail == null:
		_report.append("FEHLT: Knoten %s" % TAIL_NODE)
	else:
		tail.rotate_object_local(Vector3(1.0, 0.0, 0.0), deg_to_rad(TAIL_DEG))
	_aim(Vector3(1.5, 0.5, -0.4), 8.5, 55.0, 0.0, 40.0)
	await _wait(0.05)
	await _shot("14_arbeit_pose")
	_aim(Vector3(1.5, 0.5, -0.4), 7.0, 20.0, 140.0, 40.0)
	await _wait(0.05)
	await _shot("15_arbeit_pose_seite")

	# Sleeping.
	_reset_stage()
	farm = _add(Vector3.ZERO, 0)
	_show_sleeping(farm, true)
	_aim(Vector3(1.5, 0.5, -0.4), 8.5, 55.0, 0.0, 40.0)
	await _wait(0.05)
	await _shot("16_schlaf")
	_aim(Vector3(0.0, 0.6, 0.0), 45.0, 55.0, 0.0, 75.0)
	await _wait(0.05)
	await _shot("17_schlaf_standard", _camera.unproject_position(Vector3(1.5, 0.5, -0.4)))
	_finish()


## The game shows either the awake animal or its sleeping node, never both.
func _show_sleeping(model: Node3D, sleeping: bool) -> void:
	for n in ANIMALS:
		var awake: Node3D = model.find_child(n, true, false) as Node3D
		var asleep: Node3D = model.find_child(n + SLEEP_SUFFIX, true, false) as Node3D
		if awake != null:
			awake.visible = not sleeping
		if asleep != null:
			asleep.visible = sleeping


func _finish() -> void:
	var file: FileAccess = FileAccess.open(_out_dir.path_join("messwerte.txt"), FileAccess.WRITE)
	file.store_string("\n".join(_report) + "\n")
	file.close()
	print("\n".join(_report))
	quit()


func _measure(model: Node3D) -> void:
	var to_model: Transform3D = model.global_transform.affine_inverse()
	var names: Array[String] = []
	for n in ANIMALS:
		names.append(n)
		names.append(n + SLEEP_SUFFIX)
	for n in GRAZE_DEG:
		names.append(n)
	names.append(TAIL_NODE)
	for n in names:
		var a: MeshInstance3D = model.find_child(n, true, false) as MeshInstance3D
		if a == null:
			_report.append("FEHLT: Knoten %s" % n)
			continue
		var box: AABB = a.get_aabb()
		var pos: Vector3 = (to_model * a.global_transform).origin
		_report.append("%s (unter %s): Ursprung (%.2f, %.2f, %.2f), Drehung %s Grad, Netz unten %.3f oben %.3f, Mitte (%.2f, %.2f)" % [
			n, a.get_parent().name, pos.x, pos.y, pos.z, str(a.rotation_degrees.round()), box.position.y,
			box.end.y, box.get_center().x, box.get_center().z])
	for i in range(MEAT_COUNT):
		var n: String = "meat_%02d" % (i + 1)
		var m: MeshInstance3D = model.find_child(n, true, false) as MeshInstance3D
		if m == null:
			_report.append("FEHLT: Knoten %s" % n)
			continue
		var p: Vector3 = (to_model * m.global_transform).origin
		_report.append("%s: Ursprung (%.2f, %.2f, %.2f), Netz unten %.3f oben %.3f" % [
			n, p.x, p.y, p.z, m.get_aabb().position.y, m.get_aabb().end.y])
	var tris: int = 0
	var box_all: AABB = AABB()
	var first: bool = true
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m as MeshInstance3D
		var local: AABB = (to_model * mi.global_transform) * mi.get_aabb()
		box_all = local if first else box_all.merge(local)
		first = false
		for s in range(mi.mesh.get_surface_count()):
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			tris += idx.size() / 3
	_report.append("Dreiecke im Spiel: %d; Masse %.2f breit x %.2f tief x %.2f hoch, x %.2f..%.2f, z %.2f..%.2f" % [
		tris, box_all.size.x, box_all.size.z, box_all.end.y, box_all.position.x, box_all.end.x,
		box_all.position.z, box_all.end.z])


## The raw GLB on the stage, emblems in the colour of `tribe`.
func _add(at: Vector3, tribe: int) -> Node3D:
	var model: Node3D = AssetLibrary.instantiate_model(GLB)
	if model == null:
		_report.append("FEHLT: %s (importiert?)" % GLB)
		return null
	model.position = at
	_stage.add_child(model)
	Building.tint_emblem_surfaces(model, Unit.TRIBE_COLORS[tribe])
	_show_sleeping(model, false)
	return model


func _add_post(at: Vector3) -> void:
	var post: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.5, 1.44, 0.05)
	post.mesh = box
	post.position = at + Vector3(0.0, 0.72, 0.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.85, 0.6)
	post.material_override = mat
	_stage.add_child(post)


func _reset_stage() -> void:
	if _stage != null:
		_stage.queue_free()
	_stage = Node3D.new()
	root.add_child(_stage)


func _build_world() -> void:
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
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(160.0, 160.0)
	ground.mesh = plane
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.46, 0.22)
	mat.roughness = 1.0
	ground.material_override = mat
	root.add_child(ground)
	_camera = Camera3D.new()
	_camera.far = 2000.0
	root.add_child(_camera)
	_camera.make_current()


## Camera `boom` metres from `pivot`, `pitch_deg` above the ground, at azimuth `az_deg`
## (0 = in front of the model, i.e. on its +z side, where the entrance is; 90 = east, +x).
func _aim(pivot: Vector3, boom: float, pitch_deg: float, az_deg: float, fov: float) -> void:
	_camera.fov = fov
	var pitch: float = deg_to_rad(pitch_deg)
	var az: float = deg_to_rad(az_deg)
	var dir: Vector3 = Vector3(sin(az) * cos(pitch), sin(pitch), cos(az) * cos(pitch))
	var up: Vector3 = Vector3.UP if pitch_deg < 85.0 else Vector3.FORWARD
	_camera.look_at_from_position(pivot + dir * boom, pivot, up)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String, crop_centre: Vector2 = Vector2(-1.0, -1.0)) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png(_out_dir.path_join("farm_" + shot_name + ".png"))
	if crop_centre.x < 0.0:
		return
	var size: Vector2i = Vector2i(400, 260)
	var corner: Vector2i = (Vector2i(crop_centre) - size / 2).clamp(Vector2i.ZERO, img.get_size() - size)
	var cut: Image = img.get_region(Rect2i(corner, size))
	cut.resize(size.x * 3, size.y * 3, Image.INTERPOLATE_NEAREST)
	cut.save_png(_out_dir.path_join("farm_" + shot_name + "_ausschnitt.png"))
