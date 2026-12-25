extends SceneTree

## SZENEN VON MISSION I.5 ALS BILDER (2026-12-24), NICHT Teil der Suite: spielt die Zwischensequenzen im
## echten Spiel ab und speichert am Ende jeder Einstellung ein Bild. Dazwischen werden die Figuren versetzt.
## Ohne --headless.
##
##   godot --path . -s res://tests/diag_mission_wolf5_scenes.gd -- <Ausgabeordner> anfang|ende|aufbruch [kill]
##
## "anfang": Landung, Huegel, Plaene. "ende": Sieg ueber das Heer, Gespraech, Foersterei mit Flucht.
## "aufbruch": der Hauptmann ist tot, Foersterei ohne Luege, Witterung und Sprung.

const SPEED: float = 4.0

var _out: String = "user://wolf5_szenen"
var _part: String = "anfang"
var _shots: int = 0
var d: Node = null
var m: RefCounted = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_part = args[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1280, 720)
	CampaignProgress.path = "user://campaign_diag.cfg"   # not the player's own progress
	CampaignProgress.reset_cache()
	root.get_node("GameState").match_config = MatchConfig.mission(MissionCatalog.WOLF_5)
	change_scene_to_file("res://scenes/main.tscn")
	_run()


func _run() -> void:
	while current_scene == null or current_scene.get_node_or_null("MissionDirector") == null:
		await process_frame
	d = current_scene.get_node("MissionDirector")
	m = d.mission
	current_scene.get_node("CameraRig").edge_scroll_enabled = false
	while not d.in_cutscene():
		await process_frame
	Engine.time_scale = SPEED
	if _part == "anfang":
		await _film("1_landung")
		_put(d.shaman(), d.cell_pos(m.sites["hill"]))
		await _film("2_huegel")
		_put(m.followers()[0], d.cell_pos(m.sites["old_workshop"]) + Vector3(0, 0, 5))
		await _film("3_plaene")
	else:
		d.skip_cutscene()
		await _wait(0.5)
		var middle: Vector3 = d.cell_pos(m.sites["ring_south"] + Vector2i(0, -7))
		for bush: TreeResource in d.tree_manager.thorns_near(middle, 6.5, middle):
			d.tree_manager._remove_tree(bush)
		while m.phase != MissionWolf5.Phase.TALK:
			for u: Unit in m.fighters():
				u.garrison_housed = false
				u.take_damage(999999)
			await _wait(0.3)
		if _part == "aufbruch":
			await _leave()
			return
		await _film("4_sieg")
		_put(d.shaman(), m.captain.position + Vector3(1.5, 0, 2.5))
		await _film("5_gespraech")
		m.lodge.take_damage(999999)
		await _film("6_foersterei")
	_finish()


func _leave() -> void:
	m.captain.spare_life = false
	m.captain.strike_down()
	d.skip_cutscene()
	m.captain = null
	m._talked = true
	m._point_to_lodge()
	m.lodge.take_damage(999999)
	await _film("6b_ohne_luege")
	await _film("7_witterung")
	_put(d.shaman(), m.pits)
	for u: Unit in m.followers():
		if u.in_world:
			_put(u, m.pits + Vector3(randf_range(-5, 5), 0, randf_range(2, 6)))
	await _wait(8.0)
	await _shot("8_erwacht")
	await _film("9_sprung")
	_finish()


func _finish() -> void:
	print("Szenen %s: %d Bilder" % [_part, _shots])
	quit(0)


## Waits for the next scene and takes a picture at the end of every step that takes time.
func _film(title: String) -> void:
	var limit: int = Time.get_ticks_msec() + 25000
	while not d.in_cutscene() and Time.get_ticks_msec() < limit:
		await process_frame
	var step: int = -1
	var count: int = 0
	while d.in_cutscene():
		if d.in_choice():
			await create_timer(0.5, true, false, true).timeout
			await _shot("%s_%02d_frage" % [title, count])
			d.choose(0 if OS.get_cmdline_user_args().has("kill") else 1)
			continue
		if d._step_index != step and d._step_length - d._step_time < 0.25:
			step = d._step_index
			count += 1
			await _shot("%s_%02d" % [title, count])
		await process_frame


func _put(u: Unit, at: Vector3) -> void:
	u.position = at
	u._snap_to_ground()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	_shots += 1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(_out).path_join(shot_name + ".png"))
