extends SceneTree

## BILDER ZU MISSION I.5 (2026-12-24), NICHT Teil der Suite: startet das echte Spiel mit "Der Dornenring",
## setzt die Figuren von Ziel zu Ziel (niemand laeuft, niemand rodet) und speichert je Abschnitt ein Bild.
## Prueft nebenbei, dass jeder Abschnitt im echten Spiel erreicht wird und am Ende der Sieg steht. Die
## Ramme brennt die Bresche wirklich. Ohne --headless.
##
##   godot --path . -s res://tests/diag_mission_wolf5_look.gd -- <Ausgabeordner> [anfang|ende]
##
## "anfang" hoert mit der Schlacht auf, "ende" beginnt mit ihr (die Bresche ist schon da).

var _out: String = "user://wolf5"
var _part: String = ""
var _failures: int = 0
var d: Node = null
var m: RefCounted = null
var rig: Node3D = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 1:
		_part = args[1]
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1600, 900)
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
	rig = current_scene.get_node("CameraRig")
	while not d.in_cutscene():
		await process_frame
	await _wait(2.5)
	await _shot("1_titel")
	d.skip_cutscene()
	if _part == "ende":
		await _wait(0.5)
		var middle: Vector3 = d.cell_pos(m.sites["ring_south"] + Vector2i(0, -7))
		for bush: TreeResource in d.tree_manager.thorns_near(middle, 6.5, middle):
			d.tree_manager._remove_tree(bush)
		await _wait(2.5)
	else:
		if not await _first_part():
			return
	if _part == "anfang":
		_finish()
		return

	var limit: float = 0.0
	limit = d.time + 20.0
	while m.phase == MissionWolf5.Phase.BATTLE and d.time < limit:   # recruits still come out of the barracks
		for u: Unit in m.fighters():
			u.garrison_housed = false
			u.take_damage(999999)
		await _wait(0.5)
	await _wait(2.0)
	_check(m.phase == MissionWolf5.Phase.TALK and m.captain.at_mercy, "das Heer ist geschlagen, der Hauptmann kniet")
	await _view(m.captain.position, 20.0, "8_hauptmann")
	_put(d.shaman(), m.captain.position + Vector3(1.5, 0, 2.5))
	await _wait(1.0)
	d.skip_cutscene()
	_check(not d.in_choice() and m._hinted, "er schickt sie zur Foersterei, noch keine Frage")
	await _wait(1.0)
	_put(d.shaman(), m.lodge.center_world() + Vector3(0, 0, 5))
	await _view(m.lodge.center_world(), 22.0, "9b_foersterei")
	_check(not m.has_forester, "hingehen allein bringt die Plaene nicht")
	m.lodge.take_damage(999999)
	await _wait(2.6)
	await _shot("9c_luege")
	limit = d.time + 60.0
	while not d.was_said(&"w5_flight") and d.time < limit:   # the scene plays
		await process_frame
	await _wait(1.5)
	await _shot("9d_flucht")
	while m._pace == 0.0 and d.time < limit:
		await process_frame
	for i in range(4):
		await _wait(0.35)
		await _shot("9e_verfolgung_%d" % (i + 1))
	while not d.was_said(&"w5_beg_lie") and d.time < limit:
		await process_frame
	await _wait(0.5)
	await _shot("9f_eingeholt")
	while not d.in_choice() and d.time < limit:
		await process_frame
	_check(d.in_choice(), "das Fenster fragt nach dem Hauptmann")
	await create_timer(1.0).timeout
	await _shot("9g_frage")
	d.choose(1)
	await _wait(1.5)
	await _shot("9h_verschont")
	limit = d.time + 20.0
	while m.phase == MissionWolf5.Phase.TALK and d.time < limit:
		await process_frame
		if d.in_cutscene():
			d.skip_cutscene()
	_check(m.phase == MissionWolf5.Phase.LEAVE, "mit den Plaenen der Foersterei geht es zum Aufbruch")
	_put(d.shaman(), m.pits)
	for u: Unit in m.followers():
		if u.in_world:
			_put(u, m.pits + Vector3(randf_range(-4, 4), 0, 4))
	await _wait(1.5)
	await _view(m.pits, 24.0, "10_aufbruch")
	limit = d.time + 40.0
	while d.result == 0 and d.time < limit:
		await process_frame
		if d.in_cutscene():
			d.skip_cutscene()
	_check(d.result == 1, "Sieg, Mitnahme %s" % m.carry_over())
	await create_timer(2.5).timeout
	await _shot("11_sieg")
	_finish()


## From the landing to the breach. False: it failed, the program ends.
func _first_part() -> bool:
	await _wait(1.5)
	await _view(_at("landing"), 34.0, "2_landung")

	_put(d.shaman(), _at("hill"))
	await _wait(1.5)
	_check(m.phase == MissionWolf5.Phase.SIEGE, "auf dem Huegel beginnt der Aufbau des Heers")
	await _wait(3.0)
	await _shot("3_huegel_szene")
	d.skip_cutscene()
	await _wait(1.0)
	d.reveal(_at("muster"), 60.0)
	await _view(_at("muster"), 62.0, "4_lager")

	var people: Array[Unit] = m.followers()
	_put(people[0], _at("old_workshop") + Vector3(0, 0, 5))
	await _wait(1.5)
	_check(m.has_plans, "die Plaene sind gefunden")
	await _view(_at("old_workshop"), 30.0, "5_dorf")

	var lane: Vector3 = _at("ring_south")
	var ram: Unit = d.unit_manager.spawn_unit(load("res://scenes/units/fire_ram.tscn"), 0, lane + Vector3(0, 0, -1.5))
	for i in range(1, 7):
		_put(people[i], lane + Vector3(-4 + i, 0, 0.8))
	d.commands.order_crew(people.slice(1, 4), ram)
	await _wait(4.0)
	var near: Array[TreeResource] = d.tree_manager.thorns_near(d.cell_pos(m.sites["ring_south"] + Vector2i(0, -7)), 6.0, ram.position)
	_check(not near.is_empty() and ram.order_burn_thorns(near[0]), "die Ramme nimmt den Auftrag an")
	await _wait(4.0)
	await _view(lane, 26.0, "6_ramme")
	Engine.time_scale = 4.0
	var limit: float = d.time + 70.0
	var clicks: int = 1
	while m.phase == MissionWolf5.Phase.SIEGE and d.time < limit:
		await process_frame
		if not ram.burns_thorns():   # one click clears a pocket, the rows behind it need another
			near = d.tree_manager.thorns_near(d.cell_pos(m.sites["ring_south"] + Vector2i(0, -7)), 6.0, ram.position)
			if not near.is_empty() and ram.order_burn_thorns(near[0]):
				clicks += 1
	print("  Auftraege an die Ramme: %d" % clicks)
	Engine.time_scale = 1.0
	_check(m.phase == MissionWolf5.Phase.BATTLE, "die Bresche ist offen (%.0f s nach dem Start)" % d.time)
	if _failures > 0:
		print("  Ramme %s, Besatzung %d, brennt %s, Leute %d" % [ram.position if is_instance_valid(ram) else "weg",
			ram.active_crew_count() if is_instance_valid(ram) else 0, is_instance_valid(ram) and ram.burns_thorns(),
			m.followers().size()])
		await _view(lane, 26.0, "7_keine_bresche")
		quit(1)   # the rest needs the breach
		return false
	await _wait(3.0)
	await _view(m.breach + Vector3(0, 0, -10), 36.0, "7_schlacht")
	return true


func _finish() -> void:
	print("MISSION I.5 %s: %s" % [_part, "OK" if _failures == 0 else "%d FEHLER" % _failures])
	quit(0 if _failures == 0 else 1)


func _at(site: String) -> Vector3:
	return d.cell_pos(m.sites[site])


func _put(u: Unit, at: Vector3) -> void:
	u.position = at
	u._snap_to_ground()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _view(at: Vector3, boom: float, shot_name: String) -> void:
	rig.set_view(at, boom)
	await _wait(0.6)
	await _shot(shot_name)


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failures += 1


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(_out).path_join(shot_name + ".png"))
