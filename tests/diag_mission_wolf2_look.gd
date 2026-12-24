extends SceneTree

## MISSION I.2 "FUNKENFLUG" ALS BILDER (2026-12-22), NICHT Teil der Suite: ueberspringt die
## Eroeffnung, fotografiert die Orte der Karte, sprengt den ersten Kaefig, oeffnet den Weg
## zum Sprungstein und spielt das Ende ab. Die Eroeffnung selbst zeigt
## `-- mission=wolf_2 mission-shots=<Ordner>` (MissionShots).
##
##   godot --path . -s res://tests/diag_mission_wolf2_look.gd -- <Ausgabeordner> [orte|ende]
##
## Ohne --headless. Dauer je Teil rund eine Minute.

var _out: String = "user://wolf2"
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
	game_state.match_config = MatchConfig.mission(MissionCatalog.WOLF_2)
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
	await _wait(0.5)
	d.skip_cutscene()
	await _wait(1.5)
	var m = d.mission
	var wolf: Unit = d.shaman()
	await _shot("leiste")
	if _part != "ende":
		rig.set_view(wolf.position, 22.0)
		await _shot("start_nah")
		var places: Dictionary = {"cage_1": 24.0, "mill_a": 34.0, "cage_2": 30.0, "catapult_1": 34.0,
			"cage_3": 34.0, "barracks": 34.0, "gate": 40.0, "cage_4": 28.0, "stone": 30.0, "muster": 45.0}
		for place in places:
			var at: Vector3 = d.nav.cell_to_world(m.sites[place])
			d.bring_back(wolf, d.nav.cell_to_world(d.nav.nearest_walkable_cell(
				d.nav.world_to_cell(at + Vector3(4.0, 0.0, 4.0)))))
			wolf.health = wolf.max_health
			rig.set_view(at, places[place])
			await _wait(1.0)
			await _shot("ort_%s" % place)
	if _part != "orte":
		await _end(d, m, rig, wolf)
	print("Bilder in %s" % _out)
	quit()


func _end(d, m, rig, wolf: Unit) -> void:
	var at: Vector3 = m.cages[0].center_world()
	d.bring_back(wolf, at + Vector3(7.0, 0.0, 5.0))
	rig.set_view(at, 20.0)
	await _wait(0.5)
	m.cages[0].break_open(wolf.position)
	await _wait(0.25)
	await _shot("kaefig_auf")
	await _wait(2.5)
	await _shot("befreit")
	for u in d.tribes[1].units.duplicate():
		if not (u is CrewedVehicle):
			u.take_damage(99999)
	for cage in m.cages:
		if is_instance_valid(cage):
			cage.break_open(wolf.position)
	for c in m.catapults:
		if is_instance_valid(c):
			c.ignite(c.position)
	var waited: float = 0.0
	while m.phase != m.Phase.STONE:
		await _wait(0.5)
		waited += 0.5
		if waited > 30.0:
			print("  Weg zum Stein nicht offen: Phase %d, Kaefige %d, Katapulte %d" % [
				m.phase, m._open_cages, m._burnt])
			return
	for u in m.pursuers:
		u.take_damage(99999)
	d.bring_back(wolf, m.stone_pos + Vector3(4.0, 0.0, 6.0))
	rig.set_view(m.stone_pos, 24.0)
	await _wait(1.5)
	await _shot("stein_dunkel")
	var i: int = 0
	for u in m.followers():
		if i < 14:
			var a: float = TAU * float(i) / 14.0
			d.bring_back(u, m.stone_pos + Vector3(cos(a), 0.0, sin(a)) * 7.0)
		i += 1
	d.bring_back(wolf, m.stone_pos + Vector3(0.0, 0.0, 3.0))
	await _wait(4.0)
	await _shot("stein_glut")
	while not d.in_cutscene():
		await process_frame
	var n: int = 0
	while d.in_cutscene():
		await _shot("ende_%02d" % n)
		n += 1
		await _wait(1.2)
	await _wait(2.0)
	await _shot("endbildschirm")


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(title: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, title])
	print("  %s" % title)
