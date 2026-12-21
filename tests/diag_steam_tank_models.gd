extends SceneTree

## STEAM TANK MODELS — renders the two steam tank models (NOT part of the suite).
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens for a few
## seconds and closes itself):
##   godot --path . -s res://tests/diag_steam_tank_models.gd -- <output dir>
## Without an output dir the stills land in user://steam_tank_models/.
##
## The models come from tools/fahrzeuge/dampfpanzer_bauen.py (see LIESMICH.md there,
## "Dampfpanzer"); after rebuilding run `--headless --import` once, then this script.
## There is no unit scene for them yet: the raw GLBs are placed on a stage, the flag
## painted in a tribe colour, turret, elevation, sled and engine posed by hand with the
## formulas of the node contract; the crossbow of the Bolzenwerferpanzer is posed by
## FlakRig itself (same contract as the Bolzenwerfer, common parent = Elevation).
##
## Stills per tank (<tank> = bolzen / kanone):
##   <tank>_1_schraeg_vorn   front left, close
##   <tank>_2_seite          left side, low
##   <tank>_3_hinten         rear right
##   <tank>_4_turm           turret swung to +SWING (bolzen 100, kanone 80), weapon lowered fully (cannon: sled run
##                           back), engine turned, game camera pitch 55
##   <tank>_5_turm_rechts    turret swung to -SWING, weapon raised fully, front right
##   <tank>_6_seite_tief     left side, weapon lowered fully (cannon: sled run back), close
##   kanone_7_ruecklauf_*    sled at rest and run back, lowered, close from front left
##   kanone_8_nachrutschen   ball magazine after a shot: Ball_1 gone, Ball_2/3 half way down
##   kanone_9_nachladen      lid open (MagazineLid), magazine empty
##   kanone_10_magazin_voll  lid shut, three balls
##   kanone_11_ladeluke_offen breech hatch open, Ball_1 gone (hole in the chamber)
##   kanone_12_schornsteine_hinten the two bent chimneys from behind
##   bolzen_7_spannen_*      cocking phases 0.10 / 0.30 / rear dead centre / 0.80 (FlakRig)
##   bolzen_8_nachladen      magazine swung up, bolt stack 40 % (FlakRig.pose_magazine)
## 6_vergleich   both tanks beside crossbow_flak.glb and fire_ram.glb (x0.85, as in the
##               game) and a 1.44 m post (height of a unit sprite), front left
## 7_spiel       the same line-up from the game camera at its default zoom (boom 45, pitch 55,
##               fov 75), plus 7_spiel_ausschnitt (threefold enlarged crop)
## messwerte.txt: node check, bounding box (width x length x height), wheel radii.

const TANKS: Array = [
	["bolzen", "res://assets/models/units/steam_tank_crossbow.glb", 100.0],
	["kanone", "res://assets/models/units/steam_tank_cannon.glb", 80.0],
]
const FLAK_GLB: String = "res://assets/models/units/crossbow_flak.glb"
const RAM_GLB: String = "res://assets/models/units/fire_ram.glb"
const RAM_SCALE: float = 0.85    # FireRam.MODEL_SCALE
const TRIBE_COLOR: Color = Color(0.85, 0.15, 0.12)
const NODES_COMMON: Array[String] = ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR", "Turret", "TurretBody",
	"Elevation", "Muzzle", "Flywheel", "Pulley", "PulleyDrive", "Belt", "Piston", "ConRod", "Chimney", "Flag",
	"Body"]
const NODES_BOLZEN: Array[String] = ["Crank", "Rod", "Slider", "Limb_L", "Limb_R", "String_L", "String_R", "Bolt",
	"Magazine", "MagazineBolts"]
const NODES_KANONE: Array[String] = ["Sled", "Barrel", "Chimney2", "BallMagazine", "Ball_1", "Ball_2", "Ball_3",
	"MagazineLid", "BreechHatch"]
## Contract numbers from bau_protokoll_dampfpanzer.txt ("Vertrag"); swing per tank in TANKS.
const LID_TILT: float = 1.40
const HATCH_OPEN: float = 1.05    # BreechHatch.rotation.z when open (trapdoor into the barrel)
const ELEVATION_DEG: Vector2 = Vector2(-15.0, 10.0)
const RECOIL: float = 0.35

var _out_dir: String = "user://steam_tank_models"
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
	for tank in TANKS:
		var key: String = tank[0]
		var path: String = tank[1]
		var swing: float = tank[2]
		_reset_stage()
		var model: Node3D = _add(path, Vector3.ZERO, 0.0)
		if model == null:
			continue
		_measure(key, model)
		_add_post(Vector3(2.2, 0.0, -1.0))
		_aim(Vector3(0.0, 1.3, 0.0), 6.8, 22.0, 35.0)
		await _wait(0.1)
		await _shot(key + "_1_schraeg_vorn")
		_aim(Vector3(0.0, 1.4, 0.0), 7.5, 4.0, 90.0)
		await _wait(0.05)
		await _shot(key + "_2_seite")
		_aim(Vector3(0.0, 1.3, 0.0), 6.8, 24.0, 215.0)
		await _wait(0.05)
		await _shot(key + "_3_hinten")
		_pose(model, swing, ELEVATION_DEG.x, RECOIL, 1.0)
		_aim(Vector3(0.0, 1.2, 0.0), 8.0, 55.0, 160.0)
		await _wait(0.05)
		await _shot(key + "_4_turm")
		_pose(model, -swing, ELEVATION_DEG.y, 0.0, 2.5)
		_aim(Vector3(0.0, 1.3, 0.0), 6.8, 22.0, 325.0)
		await _wait(0.05)
		await _shot(key + "_5_turm_rechts")
		_pose(model, 0.0, ELEVATION_DEG.x, RECOIL, 4.0)
		_aim(Vector3(0.0, 1.7, 0.2), 3.6, 5.0, 90.0)
		await _wait(0.05)
		await _shot(key + "_6_seite_tief")
		if key == "kanone":
			for r: float in [0.0, RECOIL]:
				_pose(model, 0.0, ELEVATION_DEG.x, r, 0.0)
				_aim(Vector3(0.0, 1.7, 0.2), 3.2, 14.0, 60.0)
				await _wait(0.05)
				await _shot("kanone_7_ruecklauf_%.2f" % r)
			_pose(model, 0.0, 0.0, 0.0, 0.0)
			for step: Array in [["8_nachrutschen", 2, 0.5, 0.0], ["9_nachladen", 0, 0.0, 1.0],
					["10_magazin_voll", 3, 0.0, 0.0]]:
				_magazine(model, step[1], step[2], step[3])
				_aim(Vector3(0.0, 2.15, -0.1), 2.3, 40.0, 55.0)
				await _wait(0.05)
				await _shot("kanone_" + step[0])
			# Breech hatch open (trapdoor, swings into the barrel), Ball_1 gone: the hole must show.
			_magazine(model, 2, 0.0, 0.0)
			(model.find_child("BreechHatch", true, false) as Node3D).rotation.z = HATCH_OPEN
			_aim(Vector3(0.0, 1.95, -0.05), 1.3, 55.0, 60.0)
			await _wait(0.05)
			await _shot("kanone_11_ladeluke_offen")
			(model.find_child("BreechHatch", true, false) as Node3D).rotation.z = 0.0
			_magazine(model, 3, 0.0, 0.0)
			_aim(Vector3(0.0, 2.3, -1.3), 4.0, 12.0, 160.0)
			await _wait(0.05)
			await _shot("kanone_12_schornsteine_hinten")
		else:
			_pose(model, 0.0, 0.0, 0.0, 0.0)
			var rig: FlakRig = FlakRig.new()
			var ok: bool = rig.setup(model)
			_report.append(("  FlakRig.setup %s: Kurbel (y %.3f z %.3f), Pleuel %.3f, Schieber vorn z %.4f hinten "
				+ "z %.4f, Sehne in der Kerbe bei Phase %.4f, Kerbe z %.4f, entspannt z %.4f") % [
				"ok" if ok else "FEHLGESCHLAGEN", rig._axle.x, rig._axle.y, rig._rod_len, rig._z_front, rig._z_rear,
				rig._phase_rear, rig._nock_rest.z, rig._relaxed_z])
			if ok:
				var phases: Array[float] = [0.10, 0.30, rig._phase_rear, 0.80]
				for i in range(phases.size()):
					rig.pose_cycle(phases[i], 10.0, true)
					_aim(Vector3(0.0, 1.8, 0.25), 2.6, 18.0, 70.0)
					await _wait(0.05)
					await _shot("bolzen_7_spannen_%d_phase_%.2f" % [i, phases[i]])
				rig.pose_cycle(1.0, 10.0, true)
				rig.pose_magazine(1.0, 0.4)
				_aim(Vector3(0.0, 1.85, 0.3), 2.6, 22.0, 55.0)
				await _wait(0.05)
				await _shot("bolzen_8_nachladen")

	# 6 + 7: size comparison.
	_reset_stage()
	_add(TANKS[0][1], Vector3(-3.2, 0.0, 0.0), 0.0)
	_add(TANKS[1][1], Vector3(0.0, 0.0, 0.0), 0.0)
	_add(FLAK_GLB, Vector3(2.9, 0.0, 0.0), 0.0)
	var ram: Node3D = _add(RAM_GLB, Vector3(5.0, 0.0, 0.0), 0.0)
	if ram != null:
		ram.scale = Vector3.ONE * RAM_SCALE
	_add_post(Vector3(6.4, 0.0, 0.0))
	_aim(Vector3(1.6, 1.1, 0.0), 12.5, 14.0, 20.0)
	await _wait(0.1)
	await _shot("6_vergleich")
	_camera.fov = 75.0   # the game camera at its default zoom (boom 45), with a threefold crop
	_aim(Vector3(1.6, 0.6, 0.0), 45.0, 55.0, 180.0)
	await _wait(0.05)
	await _shot("7_spiel", _camera.unproject_position(Vector3(1.6, 0.6, 0.0)))

	var file: FileAccess = FileAccess.open(_out_dir.path_join("messwerte.txt"), FileAccess.WRITE)
	file.store_string("\n".join(_report) + "\n")
	file.close()
	print("\n".join(_report))
	quit()


## Rest transforms per model (for the sled and the engine).
var _rest: Dictionary = {}
var _ball_rest: Dictionary = {}


## Ball magazine of the cannon tank by the contract: `balls` loaded (Ball_1..Ball_n in their
## rest slots); during `slide` (0..1) after a shot Ball_1 is gone and Ball_2..Ball_n+1 move one
## slot down (NACHRUTSCH = Ball_1 rest - Ball_2 rest); `lid` 0..1 opens MagazineLid.
func _magazine(model: Node3D, balls: int, slide: float, lid: float) -> void:
	if not _ball_rest.has(model):
		var keep: Array[Vector3] = []
		for k in range(1, 4):
			keep.append((model.find_child("Ball_%d" % k, true, false) as Node3D).position)
		_ball_rest[model] = keep
	var rest: Array = _ball_rest[model]
	var step: Vector3 = (rest[0] as Vector3) - (rest[1] as Vector3)
	for k in range(1, 4):
		var ball: Node3D = model.find_child("Ball_%d" % k, true, false) as Node3D
		if slide > 0.0:
			ball.visible = k >= 2 and k <= balls + 1
			ball.position = (rest[k - 1] as Vector3) + step * slide
		else:
			ball.visible = k <= balls
			ball.position = rest[k - 1]
	(model.find_child("MagazineLid", true, false) as Node3D).rotation.x = -lid * LID_TILT


## Turret yaw (deg, positive = to the left), elevation (deg, muzzle up), sled recoil (m)
## and engine shaft angle (rad), by the node contract (LIESMICH.md "Dampfpanzer").
func _pose(model: Node3D, yaw_deg: float, elevation_deg: float, recoil: float, shaft: float) -> void:
	if not _rest.has(model):
		var keep: Dictionary = {}
		for n: String in ["Sled", "Flywheel", "Piston", "ConRod"]:
			var node: Node3D = model.find_child(n, true, false) as Node3D
			if node != null:
				keep[n] = node.position
		_rest[model] = keep
	var rest: Dictionary = _rest[model]
	(model.find_child("Turret", true, false) as Node3D).rotation.y = deg_to_rad(yaw_deg)
	(model.find_child("Elevation", true, false) as Node3D).rotation.x = -deg_to_rad(elevation_deg)
	var sled: Node3D = model.find_child("Sled", true, false) as Node3D
	if sled != null:
		sled.position = (rest["Sled"] as Vector3) - Vector3(0.0, 0.0, recoil)
	# Engine: crank radius = rest pin ahead of the shaft, rod length = pin to crosshead.
	var shaft_pos: Vector3 = rest["Flywheel"]
	var pin0: Vector3 = rest["ConRod"]
	var head0: Vector3 = rest["Piston"]
	var r: float = pin0.z - shaft_pos.z
	var l: float = head0.z - pin0.z
	(model.find_child("Flywheel", true, false) as Node3D).rotation.x = shaft
	(model.find_child("Pulley", true, false) as Node3D).rotation.x = shaft
	var s: float = r * sin(shaft)
	var rod: Node3D = model.find_child("ConRod", true, false) as Node3D
	rod.position = Vector3(pin0.x, shaft_pos.y - s, shaft_pos.z + r * cos(shaft))
	rod.rotation.x = -asin(s / l)
	var piston: Node3D = model.find_child("Piston", true, false) as Node3D
	piston.position.z = head0.z - (r * (1.0 - cos(shaft)) + l - sqrt(l * l - s * s))


func _measure(key: String, model: Node3D) -> void:
	var wanted: Array[String] = []
	wanted.append_array(NODES_COMMON)
	wanted.append_array(NODES_BOLZEN if key == "bolzen" else NODES_KANONE)
	var missing: PackedStringArray = PackedStringArray()
	for n in wanted:
		if model.find_child(n, true, false) == null:
			missing.append(n)
	var box: AABB = _bounds(model)
	_report.append("%s: Knoten %s; Masse %.3f breit x %.3f lang x %.3f hoch (Boden %.3f), z %.3f..%.3f" % [
		key, "vollstaendig" if missing.is_empty() else "FEHLEN " + ", ".join(missing),
		box.size.x, box.size.z, box.end.y, box.position.y, box.position.z, box.end.z])
	for n in ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]:
		var w: Node3D = model.find_child(n, true, false) as Node3D
		if w != null:
			var axle: Vector3 = (model.global_transform.affine_inverse() * w.global_transform).origin
			_report.append("  %s Achse (%.3f, %.3f, %.3f) -> Radius %.3f, Drehung %s" % [
				n, axle.x, axle.y, axle.z, axle.y, str(w.rotation)])
	var turret: Node3D = model.find_child("Turret", true, false) as Node3D
	if turret != null:
		var kids: PackedStringArray = PackedStringArray()
		for c in turret.get_children():
			kids.append(c.name)
		_report.append("  Turret bei %s, Kinder: %s" % [str(turret.position), ", ".join(kids)])
	var muzzle: Node3D = model.find_child("Muzzle", true, false) as Node3D
	if muzzle != null:
		_report.append("  Muzzle bei %s (Eltern %s)" % [str(muzzle.global_position), muzzle.get_parent().name])
	var elev: Node3D = model.find_child("Elevation", true, false) as Node3D
	if elev != null:
		var kids: PackedStringArray = PackedStringArray()
		for c in elev.get_children():
			kids.append(c.name)
		_report.append("  Elevation bei %s (Eltern %s), Kinder: %s" % [str(elev.position), elev.get_parent().name,
			", ".join(kids)])
	for n: String in ["Sled", "Barrel", "BallMagazine", "Ball_1", "Ball_2", "Ball_3", "MagazineLid", "BreechHatch", "Chimney", "Chimney2", "Crank", "Rod",
			"Slider", "Piston", "ConRod", "Flywheel"]:
		var node: Node3D = model.find_child(n, true, false) as Node3D
		if node != null:
			_report.append("  %s bei %s (Eltern %s)" % [n, str(node.position), node.get_parent().name])
	var tris: int = 0
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (m as MeshInstance3D).mesh
		for s in range(mesh.get_surface_count()):
			var arrays: Array = mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			tris += idx.size() / 3 if idx.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	_report.append("  Dreiecke im Spiel: %d" % tris)


func _bounds(model: Node3D) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	var to_model: Transform3D = model.global_transform.affine_inverse()
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m as MeshInstance3D
		var local: AABB = (to_model * mi.global_transform) * mi.get_aabb()
		box = local if first else box.merge(local)
		first = false
	return box


## The raw GLB on the stage, rotated by `yaw_deg` about y, flag in tribe colour.
func _add(path: String, at: Vector3, yaw_deg: float) -> Node3D:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		_report.append("FEHLT: %s (importiert?)" % path)
		return null
	var model: Node3D = scene.instantiate() as Node3D
	model.position = at
	model.rotation.y = deg_to_rad(yaw_deg)
	_stage.add_child(model)
	var flag: MeshInstance3D = model.find_child("Flag", true, false) as MeshInstance3D
	if flag != null and flag.mesh != null:
		for i in range(flag.mesh.get_surface_count()):
			var src: BaseMaterial3D = flag.mesh.surface_get_material(i) as BaseMaterial3D
			var mat: StandardMaterial3D = StandardMaterial3D.new()
			mat.albedo_color = TRIBE_COLOR
			mat.roughness = 1.0
			if src != null:
				mat.albedo_texture = src.albedo_texture
				mat.cull_mode = src.cull_mode
			flag.set_surface_override_material(i, mat)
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
	env.background_color = Color(0.04, 0.05, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.75
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	root.add_child(world_env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(120.0, 120.0)
	ground.mesh = plane
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.46, 0.22)
	mat.roughness = 1.0
	ground.material_override = mat
	root.add_child(ground)
	_camera = Camera3D.new()
	_camera.fov = 40.0
	root.add_child(_camera)
	_camera.make_current()


## Camera `boom` metres from `pivot`, `pitch_deg` above the ground, at azimuth `az_deg`
## (0 = in front of the model, i.e. on its +z side; 90 = on its left, +x).
func _aim(pivot: Vector3, boom: float, pitch_deg: float, az_deg: float) -> void:
	var pitch: float = deg_to_rad(pitch_deg)
	var az: float = deg_to_rad(az_deg)
	var dir: Vector3 = Vector3(sin(az) * cos(pitch), sin(pitch), cos(az) * cos(pitch))
	_camera.look_at_from_position(pivot + dir * boom, pivot, Vector3.UP)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String, crop_centre: Vector2 = Vector2(-1.0, -1.0)) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png(_out_dir.path_join(shot_name + ".png"))
	if crop_centre.x < 0.0:
		return
	var size: Vector2i = Vector2i(520, 300)
	var corner: Vector2i = (Vector2i(crop_centre) - size / 2).clamp(Vector2i.ZERO, img.get_size() - size)
	var cut: Image = img.get_region(Rect2i(corner, size))
	cut.resize(size.x * 3, size.y * 3, Image.INTERPOLATE_NEAREST)
	cut.save_png(_out_dir.path_join(shot_name + "_ausschnitt.png"))
