extends SceneTree

## MISSION I.3 "UNTER EIGENEM DACH" ALS BILDER (2026-12-23), NICHT Teil der Suite: Ankunft im
## Nebel, Dorf, Auftritt der Patrouille, Rast, Spiegel im Totem und Abschied.
##
##   godot --path . -s res://tests/diag_mission_wolf3_look.gd -- <Ausgabeordner> <dorf|patrouille|spiegel|abschied>
##
## Ohne --headless. Dauer je Teil rund eine Minute.

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")

var _out: String = "user://wolf3"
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
	game_state.match_config = MatchConfig.mission(MissionCatalog.WOLF_3)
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
	if _part == "dorf":
		await _film(d, "a_ankunft", 3.0)
		rig.set_view(d.cell_pos(m.sites["village"]), 45.0)
		await _wait(0.5)
		await _shot("a_nebel")
	d.skip_cutscene()
	d.set_weather(Weather.Kind.SUNNY, 0.1)
	await _wait(1.0)
	var village: Vector2i = m.sites["village"]
	for i in range(5):
		d.place(HUT_SCENE, 0, village + Vector2i(-16 + i * 7, -12 + (i % 2) * 5))
	d.spawn_group(BRAVE_SCENE, 0, village, 50 - m.followers().size())
	while not d.in_cutscene():
		await process_frame
	if _part == "patrouille":
		await _film(d, "b_patrouille", 3.0)
		while not m.is_resting():
			await _wait(0.5)
		await _wait(3.0)
		rig.set_view(m.fires[0], 16.0)
		await _wait(0.5)
		await _shot("c_rast")
	d.skip_cutscene()
	await _wait(1.0)
	var at: Vector3 = m.totem.center_world()
	if _part == "spiegel":
		d.bring_back(d.shaman(), at + Vector3(1.0, 0.0, 7.0))
		while not d.in_cutscene():
			await process_frame
		await _film(d, "d_spiegel", 2.0)
	if _part == "abschied":
		m.mirror_seen = true
		for u in m.patrol:
			u.take_damage(99999)
		while not d.in_cutscene():
			await process_frame
		await _film(d, "e_bleib", 4.0)
		d.bring_back(d.shaman(), at + Vector3(1.0, 0.0, 6.0))
		while not d.in_cutscene():
			await process_frame
		await _film(d, "f_abschied", 2.2)
		await _wait(2.0)
		await _shot("g_ende")
	print("Bilder in %s" % _out)
	quit()


## One picture every `gap` seconds until the running cutscene ends.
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
