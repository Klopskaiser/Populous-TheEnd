extends SceneTree

## BOLZENWERFER MODEL — renders the crossbow flak with its moving parts (NOT part
## of the suite).
##
## Needs a real renderer, so run it WITHOUT --headless (a window opens for a few
## seconds and closes itself):
##   godot --path . -s res://tests/diag_flak_model.gd -- <output dir>
## Without an output dir the stills land in user://flak_model/.
##
## The model comes from tools/fahrzeuge/bolzenwerfer_turm_bauen.py (see LIESMICH.md
## there); after rebuilding run `--headless --import` once, then this script. It
## instantiates the REAL unit scene and sets the simulation state, so what moves
## here is what moves in the game (CrossbowFlak._tick_visual -> FlakRig).
##
## Stills:
##   1_spiel        flak between catapult and fire ram from the game camera (pitch 55),
##                  a 1.44 m post for scale (height of a unit sprite)
##   2_nah_vorn, 3_nah_hinten, 4_nah_rechts   close views, packed
##   5_verankern    setting down: deploy fraction 0 / 0.35 / 0.7 / 1
##   6_schuss, 7_schuss_oben   one cocking cycle: phase 0.02 / 0.2 / 0.48 (in the notch) / 0.6 / 0.8 / 1
##   8_nachladen    reload progress 0.08 / 0.3 / 0.6 / 0.92, then full again
##   9_farben       the four tribe colours and neutral grey
##   10_standard    the game's default zoom (boom 45), packed and set down, with a
##                  threefold enlarged crop
##   11_dampf       engine running: steam puffs after 2.5 s of firing
##   16_turm        set down, the turret swung -100 / -50 / 0 / +50 / +100 deg (game camera)
##   12_live_feuer, 13_live_nachladen, 14_live_fahrt, 15_live_wrack   a REAL crewed flak
##                  in a small simulated world (UnitManager ticking in the tree): firing
##                  at three tough enemies, reloading the empty magazine, driving off,
##                  0.3 s after its destruction
## messwerte.txt: nodes found, crank geometry read from the model, slider travel,
## turret yaw and frame heading in the live run.

const FLAK_SCENE: PackedScene = preload("res://scenes/units/crossbow_flak.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const FIRE_RAM_SCENE: PackedScene = preload("res://scenes/units/fire_ram.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const TRIBE_COLOR: Color = Color(0.85, 0.15, 0.12)

var _out_dir: String = "user://flak_model"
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
	# 1: next to the other vehicles.
	_reset_stage()
	_add(SIEGE_SCENE, Vector3(-3.0, 0.0, 0.0), Vector3(0.6, 0.0, 1.0))
	var first: CrossbowFlak = _add(FLAK_SCENE, Vector3(0.0, 0.0, 0.0), Vector3(0.6, 0.0, 1.0)) as CrossbowFlak
	_add(FIRE_RAM_SCENE, Vector3(3.0, 0.0, 0.0), Vector3(0.6, 0.0, 1.0))
	_add_post(Vector3(1.5, 0.0, 0.3))
	_aim(Vector3(0.0, 0.5, 0.0), 9.0, 55.0)
	await _wait(0.4)
	await _shot("1_spiel")
	_measure(first)

	# 2-4: close.
	_reset_stage()
	_add(FLAK_SCENE, Vector3.ZERO, Vector3(0.7, 0.0, 1.0))
	_add_post(Vector3(1.6, 0.0, 0.0))
	_aim(Vector3(0.0, 0.7, 0.0), 4.6, 24.0)
	await _wait(0.1)
	await _shot("2_nah_vorn")
	_reset_stage()
	_add(FLAK_SCENE, Vector3.ZERO, Vector3(-0.7, 0.0, -1.0))
	_aim(Vector3(0.0, 0.7, 0.0), 4.6, 24.0)
	await _wait(0.1)
	await _shot("3_nah_hinten")
	_reset_stage()
	_add(FLAK_SCENE, Vector3.ZERO, Vector3(1.0, 0.0, 0.25))
	_aim(Vector3(0.0, 0.7, 0.0), 4.4, 30.0)
	await _wait(0.1)
	await _shot("4_nah_rechts")

	# 5: setting down (the left side with the crank faces the camera).
	_reset_stage()
	var fractions: Array[float] = [0.0, 0.35, 0.7, 1.0]
	for i in range(fractions.size()):
		var flak: CrossbowFlak = _add(FLAK_SCENE, Vector3((float(i) - 1.5) * 3.2, 0.0, 0.0),
			Vector3(-1.0, 0.0, 0.35)) as CrossbowFlak
		_deploy(flak, fractions[i])
		flak._tick_visual(0.0)
	_aim(Vector3(0.0, 0.6, 0.0), 11.0, 20.0)
	await _wait(0.1)
	await _shot("5_verankern")

	# 6 + 7: one cocking cycle.
	var phases: Array[float] = [0.02, 0.2, 0.48, 0.6, 0.8, 1.0]
	for view in [["6_schuss", 12.5, 12.0, Vector3(-1.0, 0.0, 0.0), 3.0],
			["7_schuss_oben", 13.0, 80.0, Vector3(0.0, 0.0, 1.0), 2.9]]:
		_reset_stage()
		for i in range(phases.size()):
			var flak: CrossbowFlak = _add(FLAK_SCENE,
				Vector3((float(i) - 2.5) * float(view[4]), 0.0, 0.0), view[3]) as CrossbowFlak
			_deploy(flak, 1.0)
			flak._cycle_len = 0.4
			flak._cycle_time = phases[i] * 0.4
			flak._tick_visual(0.0)
		_aim(Vector3(0.0, 0.7, 0.0), view[1], view[2])
		await _wait(0.1)
		await _shot(view[0])

	# 8: reloading.
	_reset_stage()
	var progress: Array[float] = [0.08, 0.3, 0.6, 0.92, 1.0]
	for i in range(progress.size()):
		var flak: CrossbowFlak = _add(FLAK_SCENE, Vector3((float(i) - 2.0) * 3.0, 0.0, 0.0),
			Vector3(-0.8, 0.0, 1.0)) as CrossbowFlak
		_deploy(flak, 1.0)
		if progress[i] < 1.0:
			flak.ammo = 0
			flak._reload_left = flak.reload_time() * (1.0 - progress[i])
		flak._tick_visual(0.0)
		flak._tick_visual(1.0)   # lets the shown bolt stack catch up
	_aim(Vector3(0.0, 0.7, 0.0), 11.5, 28.0)
	await _wait(0.1)
	await _shot("8_nachladen")

	# 9: tribe colours.
	_reset_stage()
	var colors: Array[Color] = []
	colors.append_array(Unit.TRIBE_COLORS)
	colors.append(CrewedVehicle.C_NEUTRAL_FLAG)
	for i in range(colors.size()):
		var flak: CrewedVehicle = _add(FLAK_SCENE, Vector3((float(i) - 2.0) * 3.0, 0.0, 0.0),
			Vector3(-0.5, 0.0, 1.0))
		flak._paint_flag(colors[i])
	_aim(Vector3(0.0, 0.6, 0.0), 12.0, 40.0)
	await _wait(0.1)
	await _shot("9_farben")

	# 10: default zoom of the game.
	_reset_stage()
	_add(SIEGE_SCENE, Vector3(-6.0, 0.0, 0.0), Vector3(0.4, 0.0, 1.0))
	_add(FLAK_SCENE, Vector3(-3.0, 0.0, 0.0), Vector3(0.4, 0.0, 1.0))
	var set_down: CrossbowFlak = _add(FLAK_SCENE, Vector3(0.0, 0.0, 0.0), Vector3(1.0, 0.0, -0.3)) as CrossbowFlak
	_deploy(set_down, 1.0)
	set_down._tick_visual(0.0)
	_add(FLAK_SCENE, Vector3(3.0, 0.0, 0.0), Vector3(-0.6, 0.0, -1.0))
	_add(FIRE_RAM_SCENE, Vector3(6.0, 0.0, 0.0), Vector3(0.4, 0.0, 1.0))
	_add_post(Vector3(1.6, 0.0, 0.6))
	_camera.fov = 75.0   # the game camera
	_aim(Vector3(0.0, 0.5, 0.0), 45.0, 55.0)
	await _wait(0.1)
	await _shot("10_standard", _camera.unproject_position(Vector3(0.0, 0.5, 0.0)))
	_camera.fov = 40.0

	# 11: the engine at work (2.5 s of firing).
	_reset_stage()
	var busy: CrossbowFlak = _add(FLAK_SCENE, Vector3.ZERO, Vector3(-0.8, 0.0, 1.0)) as CrossbowFlak
	_deploy(busy, 1.0)
	var t: float = 0.0
	while t < 2.5:
		# Nobody serves a vehicle on this stage, so the engine is driven directly.
		busy._engine_angle += CrossbowFlak.ENGINE_FIRE / 60.0
		busy._rig.pose_engine(busy._engine_angle)
		busy._tick_puffs(1.0 / 60.0, CrossbowFlak.ENGINE_FIRE / 60.0)
		t += 1.0 / 60.0
	_report.append("Dampf: Wolken sichtbar %d von %d" % [
		busy._puffs.filter(func(p: MeshInstance3D) -> bool: return p.visible).size(), busy._puffs.size()])
	_aim(Vector3(0.0, 1.1, 0.0), 5.5, 18.0)
	await _wait(0.05)
	await _shot("11_dampf")

	# 16: the turret swung within its arc; the frame stays put.
	_reset_stage()
	var yaws: Array[float] = [-100.0, -50.0, 0.0, 50.0, 100.0]
	for i in range(yaws.size()):
		var flak: CrossbowFlak = _add(FLAK_SCENE, Vector3((float(i) - 2.0) * 3.2, 0.0, 0.0),
			Vector3(0.0, 0.0, -1.0)) as CrossbowFlak
		_deploy(flak, 1.0)
		flak._turret_yaw = deg_to_rad(yaws[i])
		flak._tick_visual(0.0)
	_aim(Vector3(0.0, 0.6, 0.0), 13.0, 55.0)
	await _wait(0.1)
	await _shot("16_turm")

	await _live()

	var file: FileAccess = FileAccess.open(_out_dir.path_join("messwerte.txt"), FileAccess.WRITE)
	file.store_string("\n".join(_report) + "\n")
	file.close()
	print("\n".join(_report))
	quit()


## The real thing: a flak with a crew of four in a ticking world. It picks the
## enemies up by itself, sets down, fires its magazine empty, reloads; then it is
## ordered away and packs up.
func _live() -> void:
	_reset_stage()
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1)]
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	_stage.add_child(um)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(120.0, 120.0)
	ground.mesh = plane
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.46, 0.22)
	ground.material_override = mat
	ground.position = Vector3(40.0, 5.0, 60.0)
	_stage.add_child(ground)

	var flak: CrossbowFlak = um.spawn_unit(FLAK_SCENE, 0, Vector3(40.0, 0.0, 60.0)) as CrossbowFlak
	for i in range(4):
		var brave: Unit = um.spawn_unit(BRAVE_SCENE, 0, flak.position + Vector3(0.0, 0.0, 1.0 + 0.3 * float(i)))
		brave.order_crew(flak)
	var waited: float = 0.0
	while flak.active_crew_count() < 4 and waited < 8.0:
		await _wait(0.1)
		waited += 0.1
	_report.append("Live: Besatzung %d nach %.1f s, Motor %.1f rad/s (Leerlauf %.1f)" % [
		flak.active_crew_count(), waited, flak._engine_speed, CrossbowFlak.ENGINE_IDLE])
	for i in range(3):
		var foe: Unit = um.spawn_unit(BRAVE_SCENE, 1, Vector3(50.0, 0.0, 59.0 + float(i)))
		foe.max_health = 1000000
		foe.health = 1000000
	_look_at_flak(flak)
	waited = 0.0
	while flak.ammo > CrossbowFlak.MAGAZINE - 4 and waited < 6.0:
		await _wait(0.05)
		waited += 0.05
	_report.append("Live: Feuer nach %.2f s, Modus %d, Munition %d, Motor %.1f rad/s, Geschosse %d, Turm %.0f Grad, Wagen %s" % [
		waited, flak.mode, flak.ammo, flak._engine_speed, um.projectiles.size(), rad_to_deg(flak.turret_yaw()),
		str(flak._heading)])
	_look_at_flak(flak)
	await _shot("12_live_feuer")
	waited = 0.0
	while not (flak.is_reloading() and flak._reload_left < flak.reload_time() * 0.55) and waited < 20.0:
		await _wait(0.05)
		waited += 0.05
	_report.append("Live: Nachladen nach %.1f s, Rest %.2f von %.2f s, Stapel %.2f" % [
		waited, flak._reload_left, flak.reload_time(), flak._shown_fill])
	_look_at_flak(flak)
	await _shot("13_live_nachladen")
	for u in um.units.duplicate():
		if is_instance_valid(u) and u.tribe_id == 1:
			u.health = 1
			u.take_damage(1000, null)
	flak.order_move(Vector3(26.0, 5.0, 60.0))
	await _wait(1.6)
	_report.append("Live: Fahrt, Modus %d (0 = aufgenommen), Tempo-Motor %.1f rad/s, Rad %.2f rad" % [
		flak.mode, flak._engine_speed, flak._wheels[0].rotation.x if not flak._wheels.is_empty() else 0.0])
	_look_at_flak(flak)
	await _shot("14_live_fahrt")
	# Destroyed on land: VehicleWreck takes the model apart (every node is a piece).
	flak._destroy_vehicle(true)
	await _wait(0.3)
	_report.append("Live: Wrack, Modell sichtbar %s, Geschosse/Truemmer %d" % [
		str(flak._model.visible), um.projectiles.size()])
	await _shot("15_live_wrack")
	_stage.queue_free()
	_stage = null
	await process_frame
	tm.free()
	wpm.free()
	bm.free()


## Camera on the flak's left side (the one with the crank), a little ahead.
func _look_at_flak(flak: CrossbowFlak) -> void:
	var head: Vector3 = flak._model_heading().normalized()
	var left: Vector3 = Vector3(head.z, 0.0, -head.x)
	var pivot: Vector3 = flak.position + Vector3(0.0, 0.7, 0.0) + head * 1.2
	_camera.look_at_from_position(pivot + left * 5.5 + head * 2.0 + Vector3(0.0, 2.6, 0.0), pivot, Vector3.UP)


func _measure(flak: CrossbowFlak) -> void:
	var rig: FlakRig = flak._rig
	if rig == null:
		_report.append("KEIN MODELL: der Platzhalter wird gezeigt (crossbow_flak.glb importiert?)")
		return
	_report.append("Mechanik vollstaendig: %s; Raeder %d, Anker %d, Schornstein %s, Riemen %s, Flag %s" % [
		str(rig.has_mechanism()), flak._wheels.size(), rig.anchors.size(), str(rig.chimney != null),
		str(rig._belt_mat != null), str(flak._flag_mesh != null)])
	for i in range(flak._wheels.size()):
		_report.append("  %-9s Radius %.3f m, Seite %+.3f m" % [
			flak._wheels[i].name, flak._wheel_radius[i], flak._wheel_side[i]])
	if not rig.has_mechanism():
		return
	_report.append("Turm: %s bei %s; Kurbel: Radius %.4f, Pleuel %.4f, Zapfen vorn z %.4f (Ruhe), hinten z %.4f, hinterer Totpunkt Phase %.4f" % [
		str(rig.turret != null), str(rig.turret.position) if rig.turret != null else "-",
		rig._pin0.length(), rig._rod_len, rig._z_front, rig._z_rear, rig._phase_rear])
	_report.append("Kerbe gespannt %s (Turmraum, erwartet x 0, y 0.37, z -0.150); entspannt z %.4f, Klaue %.4f vor dem Zapfen" % [
		str(rig._nock_rest), rig._relaxed_z, rig._claw_off])
	var lo: float = INF
	var hi: float = -INF
	for i in range(101):
		var z: float = rig.slider_z(float(i) / 100.0)
		lo = minf(lo, z)
		hi = maxf(hi, z)
	_report.append("Schlitten ueber eine Umdrehung: z %.4f .. %.4f (Ruhelage %.4f = vorn)" % [lo, hi, rig._z_front])
	for i in range(2):
		_report.append("  %s: Spitze %s, Sehne lang %.4f" % [rig.limbs[i].name, str(rig._string_tip[i]),
			rig.strings[i].transform.basis.z.length()])


## Puts the flak into the deploy state `fraction` (0 = packed, 1 = set down).
func _deploy(flak: CrossbowFlak, fraction: float) -> void:
	if fraction >= 1.0:
		flak.mode = CrossbowFlak.Mode.DEPLOYED
	elif fraction <= 0.0:
		flak.mode = CrossbowFlak.Mode.PACKED
	else:
		flak.mode = CrossbowFlak.Mode.DEPLOYING
		flak._mode_timer = flak.deploy_time() * (1.0 - fraction)


## A real unit scene on the stage, looking along `heading`, flag in tribe colour.
func _add(scene: PackedScene, at: Vector3, heading: Vector3) -> CrewedVehicle:
	var vehicle: CrewedVehicle = scene.instantiate() as CrewedVehicle
	vehicle.position = at
	_stage.add_child(vehicle)
	heading = heading.normalized()
	vehicle.facing = heading
	if vehicle is FireRam:
		(vehicle as FireRam)._heading = heading
	if vehicle is CrossbowFlak:
		(vehicle as CrossbowFlak)._heading = heading
	vehicle._tick_visual(0.0)
	vehicle._paint_flag(TRIBE_COLOR)
	return vehicle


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


func _aim(pivot: Vector3, boom: float, pitch_deg: float) -> void:
	var pitch: float = deg_to_rad(pitch_deg)
	_camera.look_at_from_position(
		pivot + Vector3(0.0, sin(pitch), cos(pitch)) * boom, pivot, Vector3.UP)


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
