extends SceneTree

## NAHZOOM DER KAMERA IM ECHTEN SPIEL (2026-12-22), NICHT Teil der Suite: startet Mission
## I.1, dreht mit echten Radereignissen bis ganz heran und wieder hinaus, vergleicht die
## Ansicht ab 8 m mit der bisherigen (Neigung -55 Grad) und faehrt eine Zwischensequenz
## bis in den Nahbereich (mit angehaltener Welt).
##
##   godot --path . -s res://tests/diag_near_zoom_look.gd -- <Ausgabeordner>
##
## Ohne --headless und ohne die Maus dabei zu bewegen.

var _out: String = "user://near_zoom"
var _failures: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1600, 900)
	var game_state: Node = root.get_node_or_null("GameState")
	game_state.match_config = MatchConfig.mission(MissionCatalog.WOLF_1)
	change_scene_to_file("res://scenes/main.tscn")
	_run(game_state)


func _run(game_state: Node) -> void:
	while float(game_state.match_time) < 1.0:
		await process_frame
	var main: Node = current_scene
	var rig = main.get("_camera_rig")   # untyped: -s scripts compile before the autoloads
	var cam: Camera3D = root.get_camera_3d()
	var pitch: Node3D = rig.get_node("Pitch")
	var d = main.get_node("MissionDirector")
	d.skip_cutscene()
	rig.edge_scroll_enabled = false
	var wolf: Unit = d.shaman()
	rig.set_view(wolf.position, 45.0)
	await _frames(5)

	# In with the wheel, a picture at some distances; the ordinary range must not tilt.
	var stops: Dictionary = {}
	var ticks: int = 0
	while rig.boom() > rig.near_boom + 0.001 and ticks < 60:
		_wheel(MOUSE_BUTTON_WHEEL_UP)
		ticks += 1
		await _frames(2)
		var b: float = rig.boom()
		stops[b] = [pitch.rotation_degrees.x, pitch.position.y]
		if b >= rig.min_boom:
			_check(is_equal_approx(pitch.rotation_degrees.x, -55.0) and pitch.position.y == 0.0,
				"%.1f m: bisherige Sicht" % b)
		else:
			print("  %.1f m: Neigung %.1f Grad" % [b, pitch.rotation_degrees.x])
		for want: float in [9.0, 8.0, 6.0, 5.0, 4.0]:
			if is_equal_approx(b, want):
				await _shot("rad_%d_m" % int(want))
	_check(is_equal_approx(rig.boom(), rig.near_boom), "das Rad reicht bis %.1f m" % rig.near_boom)
	while rig.boom() < 20.0:
		_wheel(MOUSE_BUTTON_WHEEL_DOWN)
		await _frames(2)
	_check(is_equal_approx(pitch.rotation_degrees.x, -55.0) and pitch.position.y == 0.0,
		"wieder draussen bei %.0f m: bisherige Sicht" % rig.boom())

	# The camera never dips into the ground, wherever the view goes, in every direction.
	var td: TerrainData = d.td
	var worst: float = INF
	var steepest: float = 0.0
	for key in d.mission.sites:
		var at: Vector3 = d.cell_pos(d.mission.sites[key])
		for i in range(8):
			rig.rotation.y = TAU * float(i) / 8.0
			rig.set_view(at, rig.near_boom)
			var p: Vector3 = cam.global_position
			worst = minf(worst, p.y - td.get_height(p.x, p.z))
			steepest = minf(steepest, pitch.rotation_degrees.x)
	_check(worst > 0.5, "kleinster Abstand zum Boden %.2f m, steilste Neigung %.1f Grad" % [worst, steepest])
	rig.rotation.y = 0.0

	# Frame time of the views (the flat one has more of the world in the picture).
	for b: float in [45.0, 8.0, 4.0]:
		rig.set_view(wolf.position, b)
		await _frames(60)
		var t0: int = Time.get_ticks_usec()
		await _frames(120)
		print("  Bildzeit bei %.0f m: %.1f ms" % [b, float(Time.get_ticks_usec() - t0) / 120000.0])
	rig.set_view(wolf.position, 45.0)

	# A frozen cutscene that ends close to the hunters, then to a building.
	var hunter: Unit = MissionDirector.living(d.mission.hunters)[0]
	var hall: Building = d.mission.hall
	d.see(hunter.position, 20.0, 60.0)
	d.see(hall.center_world(), 25.0, 60.0)
	await _frames(20)
	d.play_cutscene([
		{"cam": hunter.position, "boom": 20.0, "time": 0.5},
		{"cam": hunter.position, "boom": 4.0, "time": 2.0},
		{"call": func() -> void: print("  Sequenz: %.1f m, %.1f Grad" % [rig.boom(), pitch.rotation_degrees.x])},
		{"wait": 1.0},
		{"cam": hall.center_world(), "boom": 7.0, "time": 1.0},
		{"wait": 1.0},
	], true)
	await create_timer(1.7, true).timeout
	await _shot("sequenz_1_fahrt")
	await create_timer(1.3, true).timeout
	_check(is_equal_approx(rig.boom(), 4.0) and pitch.rotation_degrees.x > -50.0,
		"Sequenz mit angehaltener Welt ist geneigt (%.1f Grad)" % pitch.rotation_degrees.x)
	await _shot("sequenz_2_jaeger")
	await create_timer(1.9, true).timeout
	await _shot("sequenz_3_halle")
	while d.in_cutscene():
		await process_frame
	await _frames(3)
	_check(is_equal_approx(pitch.rotation_degrees.x, -55.0) and pitch.position.y == 0.0,
		"nach der Sequenz (%.0f m): bisherige Sicht" % rig.boom())
	print("Nahzoom: %d Fehler, Bilder in %s" % [_failures, _out])
	quit(1 if _failures > 0 else 0)


func _wheel(button: MouseButton) -> void:
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = true
	ev.position = Vector2(800, 300)
	ev.global_position = ev.position
	Input.parse_input_event(ev)


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("  Bild %s" % name)


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["OK" if ok else "FEHLER", what])
	if not ok:
		_failures += 1
