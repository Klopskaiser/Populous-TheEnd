extends SceneTree

## ZWISCHENSEQUENZEN VON MISSION I.1 ALS BILDER (2026-12-22), NICHT Teil der Suite: spielt
## Anfang, Zeuge, Jagdtrupp und Ende im echten Spiel ab und speichert zu jeder Einstellung ein Bild. Fuer das
## Ende werden Halle und Wachen entfernt und die Woelfin vor das Totem gestellt.
##
##   godot --path . -s res://tests/diag_mission_cutscenes_look.gd -- <Ausgabeordner> [<Seite 0-7> [zeuge]]
##
## <Seite>: aus welcher Richtung sie ans Totem kommt, -1 = ohne das Ende. "zeuge": der Anfang
## wird uebersprungen. Ohne --headless.

var _out: String = "user://cutscenes"
var _side: int = 0
var _last: int = -1
var _part: String = "anfang"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_side = int(args[1])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1600, 900)
	var game_state: Node = root.get_node_or_null("GameState")
	game_state.match_config = MatchConfig.mission(MissionCatalog.WOLF_1)
	# The won mission must not land in the player's own campaign progress.
	CampaignProgress.path = "user://campaign_diag.cfg"
	CampaignProgress.reset_cache()
	change_scene_to_file("res://scenes/main.tscn")
	_run(game_state)


func _run(game_state: Node) -> void:
	while current_scene == null or current_scene.get_node_or_null("MissionDirector") == null:
		await process_frame
	var main: Node = current_scene
	var d = main.get_node("MissionDirector")
	var rig = main.get("_camera_rig")
	rig.edge_scroll_enabled = false
	while not d.in_cutscene():
		await process_frame
	if OS.get_cmdline_user_args().has("zeuge"):
		d.skip_cutscene()
	await _film(d, rig)
	for i in range(60):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/anfang_danach.png" % _out)
	print("  danach: %.0f m, Drehung %.2f, Leben %d, Leiste %s" % [rig.boom(), rig.rotation.y,
		d.shaman().health, main.get("_sidebar").visible])
	# The two hunts by ordinary orders: the witness, then the hunters.
	for part: String in ["zeuge", "jaeger"]:
		var hunt_start: int = Time.get_ticks_msec()
		while not d.in_cutscene():
			if d.shaman().hunt_animal != d.mission.quarry:
				d.commands.order_attack_animal([d.shaman()] as Array[Unit], d.mission.quarry)
			await process_frame
		print("  Jagd bis %s: %.1f s" % [part, (Time.get_ticks_msec() - hunt_start) / 1000.0])
		_part = part
		_last = -1
		await _film(d, rig)
	if _side < 0:
		quit()
		return

	# The end: nobody left, she comes to the totem from the chosen side.
	_part = "ende"
	_last = -1
	var m = d.mission
	var at: Vector3 = m.totem.center_world()
	for u in d.tribes[1].units.duplicate():
		u.take_damage(99999)
	m.hall.take_damage(99999)
	var a: float = TAU * float(_side) / 8.0
	var wolf: Unit = d.shaman()
	wolf.position = d.nav.cell_to_world(d.nav.nearest_walkable_cell(
		d.nav.world_to_cell(at + Vector3(cos(a), 0.0, sin(a)) * 5.5)))
	rig.rotation.y = 1.0   # the player had turned the view
	rig.set_view(wolf.position, 45.0)
	m.phase = m.Phase.TOTEM
	while not d.in_cutscene():
		await process_frame
	await _film(d, rig)
	print("Bilder in %s" % _out)
	quit()


## A picture in the middle of every step that takes time.
func _film(d, rig) -> void:
	while d.in_cutscene():
		if d._step_index != _last and d._step_time >= minf(d._step_length * 0.55, 2.5):
			_last = d._step_index
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%02d.png" % [_out, _part, _last])
			print("  %s %02d: %.1f m, %.0f Grad, %s" % [_part, _last, rig.boom(),
				rig.get_node("Pitch").rotation_degrees.x, d._steps[_last].keys() if d.in_cutscene() else []])
		await process_frame
