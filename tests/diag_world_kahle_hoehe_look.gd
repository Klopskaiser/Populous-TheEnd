extends SceneTree

## KAHLE HOEHE ALS BILDER (2026-12-24, Mission I.6), NICHT Teil der Suite. Ohne --headless:
##
##   godot --path . -s res://tests/diag_world_kahle_hoehe_look.gd -- <Ordner> [oben|orte|spiel|tempo]
##
##   oben    die ganze Welt von oben, ohne Nebel
##   orte    Landung, Festung, Lager, Serpentinen, Mulde, Baeume, Totem in der Kamera des Spiels, ohne Nebel
##   spiel   der Anfang, wie der Spieler ihn sieht

var _out: String = "user://kahle_hoehe"
var _part: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_part = args[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1600, 900)
	var game_state: Node = root.get_node_or_null("GameState")
	game_state.match_config = MatchConfig.mission(MissionCatalog.WOLF_6)
	CampaignProgress.path = "user://campaign_diag.cfg"
	CampaignProgress.reset_cache()
	change_scene_to_file("res://scenes/main.tscn")
	_run()


func _run() -> void:
	var begin: int = Time.get_ticks_msec()
	while current_scene == null or current_scene.get_node_or_null("MissionDirector") == null:
		await process_frame
	print("  geladen nach %.1f s" % [(Time.get_ticks_msec() - begin) / 1000.0])
	var main: Node = current_scene
	var d = main.get_node("MissionDirector")
	var m = d.mission
	var rig = main.get("_camera_rig")
	rig.edge_scroll_enabled = false
	await _wait(1.0)
	print("  Baeume %s, Bilder/s %d" % [m.trees, Engine.get_frames_per_second()])
	if _part == "" or _part == "spiel":
		await _shot("spiel_landung")
	d.reveal(d.cell_pos(Vector2i(216, 216)), 230.0)
	d.see(d.cell_pos(Vector2i(216, 216)), 230.0, 600.0)
	await _wait(1.5)
	if _part == "" or _part == "orte":
		for view in [["landing", 36.0], ["ramp_foot", 44.0], ["fort", 60.0], ["fort", 95.0], ["wood", 40.0],
				["camp", 50.0], ["trail_foot", 70.0], ["line", 40.0], ["hollow", 70.0], ["niche", 34.0],
				["clump", 36.0], ["cleft", 36.0], ["totem", 36.0]]:
			await _view(rig, d.cell_pos(m.sites[view[0]]), view[1], "ort_%s_%d" % [view[0], int(view[1])])
	if _part == "tempo":
		for key in ["landing", "fort", "trail_foot", "hollow"]:
			rig.set_view(d.cell_pos(m.sites[key]), 60.0)
			await _wait(1.5)
			var from: int = Time.get_ticks_usec()
			for i in range(60):
				await process_frame
			print("  %s: %.1f ms je Bild" % [key, (Time.get_ticks_usec() - from) / 60000.0])
	if _part == "" or _part == "oben":
		var cam: Camera3D = Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 436.0
		cam.far = 900.0
		root.add_child(cam)
		cam.position = Vector3(216.0, 300.0, 216.0)
		cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		cam.make_current()
		await _wait(1.0)
		await _shot("oben_ganz")
	print("Bilder in %s" % _out)
	quit()


func _view(rig, at: Vector3, boom: float, title: String) -> void:
	rig.set_view(at, boom)
	await _wait(0.9)
	await _shot(title)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(title: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, title])
	print("  %s" % title)
