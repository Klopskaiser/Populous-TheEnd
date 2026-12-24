extends SceneTree

## MISSION I.4 "DIE HINTERTÜR" ALS BILDER (2026-12-23), NICHT Teil der Suite.
##
##   godot --path . -s res://tests/diag_mission_wolf4_look.gd -- <Ordner> <anfang|holz|raub|marsch|ende>
##
## Ohne --headless. Dauer je Teil hoechstens rund eine Minute.

var _out: String = "user://wolf4"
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
	game_state.match_config = MatchConfig.mission(MissionCatalog.WOLF_4)
	# The won mission must not land in the player's own campaign progress.
	CampaignProgress.path = "user://campaign_diag.cfg"
	CampaignProgress.reset_cache()
	change_scene_to_file("res://scenes/main.tscn")
	_run()


func _run() -> void:
	while current_scene == null or current_scene.get_node_or_null("MissionDirector") == null:
		await process_frame
	var main: Node = current_scene
	var d = main.get_node("MissionDirector")
	var rig = main.get("_camera_rig")
	rig.edge_scroll_enabled = false
	while not d.in_cutscene():
		await process_frame
	var m = d.mission
	var kinds: Array[String] = []
	for b in d.tribes[1].buildings:
		kinds.append(String(b.asset_kind()))
	print("  Gebaeude der Harpie: %s" % [kinds])
	if _part == "anfang":
		await _film(d, "a_anfang", 3.0)
		await _view(rig, d.cell_pos(m.sites["camp"]), 45.0, "a_lager")
		await _view(rig, WorldFurtwacht.water_point(d.td, Vector3(4.0, 8.0, 0.0), 0.0), 34.0, "a_quelle")
	d.skip_cutscene()
	await _wait(0.6)
	if _part == "holz":
		d.bring_back(d.shaman(), m.woodcutter.position + Vector3(2.0, 0.0, 3.0))
		while not d.in_cutscene():
			await process_frame
		await _film(d, "b_holz", 3.0)
		await _view(rig, d.cell_pos(m.sites["trail_mid"]), 45.0, "b_pfad")
	if _part == "raub":
		m._show_the_way()
		var at: Vector3 = m.hall.center_world()
		d.see(at, 40.0, 60.0)
		await _view(rig, at, 40.0, "c_basis")
		d.see(d.cell_pos(m.sites["left_base"]), 40.0, 60.0)
		await _view(rig, d.cell_pos(m.sites["left_base"]), 50.0, "c_links")
		d.bring_back(d.shaman(), m.guard.position + Vector3(4.0, 0.0, 2.0))
		await _wait(1.6)
		await _view(rig, m.guard.position, 18.0, "c_bemerkt")
		m.hall.take_damage(99999)
		while not d.in_cutscene():
			await process_frame
		await _film(d, "c_raub", 2.0)
		await _wait(1.0)
		await _shot("c_danach")
	if _part == "marsch":
		m.learned = true
		m.raise_alarm()
		await _wait(1.0)
		await _shot("d_uhr")
		m.alarm_left = 0.4
		await _view(rig, d.cell_pos(m.sites["ford_2"]), 40.0, "d_los")
		await _wait(9.0)
		await _shot("d_furt")
		await _wait(12.0)
		await _view(rig, d.cell_pos(m.sites["camp"]), 45.0, "d_lager")
	if _part == "ende":
		m.learned = true
		m.phase = m.Phase.STAND
		m.raise_alarm()
		for u in m.army():
			u.take_damage(99999)
		while not d.in_cutscene():
			await process_frame
		await _film(d, "e_sieg", 3.0)
		for u in m.followers():
			d.bring_back(u, m.stone_pos + Vector3(3.0, 0.0, 4.0))
		d.bring_back(d.shaman(), m.stone_pos + Vector3(0.0, 0.0, 4.0))
		m.glow = 11.0
		while not d.in_cutscene():
			await process_frame
		await _film(d, "e_abzug", 2.5)
		await _wait(2.0)
		await _shot("e_ende")
	print("Bilder in %s" % _out)
	quit()


func _view(rig, at: Vector3, boom: float, title: String) -> void:
	rig.set_view(at, boom)
	await _wait(0.7)
	await _shot(title)


func _film(d, title: String, gap: float) -> void:
	var n: int = 0
	while d.in_cutscene():
		await _wait(gap)
		await _shot("%s_%02d" % [title, n])
		n += 1


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(title: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, title])
	print("  %s" % title)
