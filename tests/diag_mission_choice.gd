extends SceneTree

## ENTSCHEIDUNGSFENSTER (2026-12-24), NICHT Teil der Suite: startet Mission I.1, stellt die Frage aus I.5 und
## bedient das Fenster mit echten Tasten und Mausklicks. Prueft, dass die Welt steht, dass Esc, Leertaste, ein
## Klick daneben und ein zu frueher Druck nichts tun, und speichert Bilder (ohne --headless).
##
##   godot --path . -s res://tests/diag_mission_choice.gd -- <Ausgabeordner>

var _out: String = "user://choice"
var _failures: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1600, 900)
	var game_state: Node = root.get_node_or_null("GameState")
	game_state.match_config = MatchConfig.mission(MissionCatalog.WOLF_1)
	CampaignProgress.path = "user://campaign_diag.cfg"   # not the player's own progress
	CampaignProgress.reset_cache()
	change_scene_to_file("res://scenes/main.tscn")
	_run()


func _run() -> void:
	while current_scene == null or current_scene.get_node_or_null("MissionDirector") == null:
		await process_frame
	var d = current_scene.get_node("MissionDirector")
	while not d.in_cutscene():
		await process_frame
	d.skip_cutscene()
	await _frames(40)

	d.ask(&"captain", "Was geschieht mit dem Hauptmann?",
		[{"id": &"kill", "text": "Töte ihn."}, {"id": &"spare", "text": "Lass ihn laufen."}])
	await process_frame
	_key(KEY_1)
	await process_frame
	_check(d.in_choice(), "ein zu frueher Tastendruck zaehlt nicht")
	var before: float = d.time
	await create_timer(1.0).timeout
	_check(paused and d.time == before, "die Welt steht")
	for k in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_3]:
		_key(k)
		await process_frame
	_click(Vector2(40, 700))
	await _frames(3)
	_check(d.in_choice() and paused, "Esc, Leertaste, Enter, die 3 und ein Klick daneben tun nichts")
	await _shot("entscheidung_1_zwei")
	_key(KEY_2)
	await _frames(2)
	_check(d.answer(&"captain") == &"spare" and not paused and not d.in_cutscene(), "Taste 2: verschont, es geht weiter")
	await _frames(40)

	d.ask(&"long", "Die Wächter der Furt haben sich ergeben. Was soll mit ihnen geschehen?",
		[{"id": &"a", "text": "Sie kommen mit und arbeiten für das Rudel."},
		{"id": &"b", "text": "Sie dürfen gehen, aber ihre Waffen, ihr Holz und ihre Vorräte bleiben hier im Lager zurück."},
		{"id": &"c", "text": "Niemand verlässt das Lager."}])
	await create_timer(1.0).timeout
	await _shot("entscheidung_2_drei")
	var third: Button = current_scene.find_child("Choice", true, false).get("_answers").get_child(2)
	_click(third.get_global_rect().get_center())
	await _frames(3)
	_check(d.answer(&"long") == &"c" and not paused, "Mausklick auf die dritte Antwort")
	await _frames(40)
	await _shot("entscheidung_3_danach")
	print("ENTSCHEIDUNG: %s" % ("OK" if _failures == 0 else "%d FEHLER" % _failures))
	quit(0 if _failures == 0 else 1)


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _key(code: Key) -> void:
	for down in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e)


func _click(at: Vector2) -> void:
	for down in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		root.push_input(e, true)


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failures += 1


func _shot(shot_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(_out).path_join(shot_name + ".png"))
