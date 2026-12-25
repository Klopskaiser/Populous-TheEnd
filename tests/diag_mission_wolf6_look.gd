extends SceneTree

## BILDER ZU MISSION I.6 (2026-12-24), NICHT Teil der Suite: startet das echte Spiel mit "Der weite Sprung",
## laesst die Szenen laufen und speichert je Abschnitt Bilder. Zwischen den
## Abschnitten werden Uhr und Figuren gesetzt. Ohne --headless.
##
##   godot --path . -s res://tests/diag_mission_wolf6_look.gd -- <Ausgabeordner> [zweite]
##
## "zweite": ueberspringt alles bis zum Ende der Schlacht und zeigt nur die zweite Haelfte;
## "sprung": auch die Faehrte uebersprungen, nur Totem und Sprung.

var _out: String = "user://wolf6"
var _failures: int = 0
var d: Node = null
var m: RefCounted = null
var rig: Node3D = null


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1600, 900)
	await process_frame
	var progress: GDScript = load("res://scripts/missions/campaign_progress.gd")
	progress.path = "user://campaign_diag.cfg"   # not the player's own progress
	progress.reset_cache()
	root.get_node("GameState").match_config = load("res://scripts/core/match_config.gd").mission(&"wolf_6")
	change_scene_to_file("res://scenes/main.tscn")
	_run()


func _run() -> void:
	while current_scene == null or current_scene.get_node_or_null("MissionDirector") == null:
		await process_frame
	d = current_scene.get_node("MissionDirector")
	m = d.mission
	rig = current_scene.get_node("CameraRig")
	var phases: Dictionary = m.Phase
	while not d.in_cutscene():
		await process_frame
	if "zweite" in OS.get_cmdline_user_args() or "sprung" in OS.get_cmdline_user_args():
		await _skip_to_the_battle()
		await _second_half()
		return
	await _scene("1_anfang", 2.0, 20.0)
	_check(m.phase == phases.AMBUSH, "der Ueberfall beginnt")
	await _wait(2.0)
	await _view(m.wagon.position, 24.0, "2_wagen")
	d.commands.order_move(_men(&"warrior"), m.wagon.position, false, true)
	await _wait(5.0)
	await _view(m.wagon.position, 24.0, "3_kampf")
	await _until(func() -> bool: return m.phase != phases.AMBUSH, 40.0)
	_check(m.phase == phases.RETREAT, "die Wachen sind gefallen")
	await _wait(1.0)
	await _view(m.wagon.position, 24.0, "4_steine")
	d.commands.order_move([d.shaman()] as Array[Unit], _at("hollow"))
	Engine.time_scale = 2.0
	await _until(func() -> bool: return m.phase != phases.RETREAT, 60.0)
	Engine.time_scale = 1.0
	await _scene("5_ankunft", 2.0, 40.0)
	_check(m.phase == phases.BUILD and not d.shaman().in_world, "sie studiert die Steine")
	await _wait(1.0)
	await _shot("6_siedlung")
	await _view(_at("niche"), 16.0, "6b_nische")
	await _view(_at("trail_foot"), 40.0, "6c_linie")
	m.clock = 179.0
	await _wait(1.5)
	await _scene("7_tobt", 2.0, 20.0)
	Engine.time_scale = 4.0
	await _until(func() -> bool: return m.clock >= 240.0, 80.0)
	Engine.time_scale = 1.0
	await _view(_at("camp"), 40.0, "8_lager")
	await _view(m.engines[0].position, 30.0, "8b_katapult")
	m.clock = 419.0
	await _wait(1.5)
	await _scene("9_gespraech", 3.0, 60.0)
	_check(m.phase == phases.BATTLE, "die Schlacht beginnt")
	for u: Unit in _men(&"warrior"):
		if u.state == Unit.State.IDLE:
			d.commands.order_move([u] as Array[Unit], _at("gap_west"), false, true)
	await _wait(1.0)
	await _view(_at("line"), 46.0, "10_angriff")
	await _wait(9.0)
	await _view(_at("gap_west"), 40.0, "11_schlacht")
	for u: Unit in d.living(m.army).slice(3):
		u.take_damage(999999)
	await _wait(2.0)
	await _view(m.harpy.shaman().position if m.harpy.shaman() != null else _at("line"), 26.0, "12_flucht")
	await _second_half()


func _skip_to_the_battle() -> void:
	d.skip_cutscene()
	for u: Unit in d.living(m.guards):
		u.take_damage(999999)
	await _wait(1.5)
	m._settle_down()
	d.skip_cutscene()
	await _wait(1.0)
	for i in range(3):
		d.place(m.HUT_SCENE, 0, m.sites["hollow"] + Vector2i(-14 + 7 * i, 4))
	m.raged = true
	m._meet(false)
	d.skip_cutscene()
	await _wait(2.0)
	for u: Unit in d.living(m.army).slice(3):
		u.take_damage(999999)


func _second_half() -> void:
	var phases: Dictionary = m.Phase
	await _until(func() -> bool: return m.phase == phases.DEER, 40.0)
	if "sprung" in OS.get_cmdline_user_args():
		d.skip_cutscene()
	else:
		await _scene("13_naechstes_heer", 1.5, 60.0)
	if "sprung" in OS.get_cmdline_user_args():
		d.bring_back(d.shaman(), m._stand())
	_check(m.phase == phases.DEER and m.guide != null, "das Reh wartet")
	await _shot("14_reh")
	var i: int = 0
	var t0: float = d.time
	while m.phase == phases.DEER and i < 60:
		d.commands.order_move([d.shaman()] as Array[Unit], m.guide.animal.position)
		await _wait(1.0)
		i += 1
		if i % 6 == 0:
			await _view(d.shaman().position, 26.0, "15_faehrte_%d" % i)
	print("  Faehrte: %.0f s" % (d.time - t0))
	if "sprung" in OS.get_cmdline_user_args():
		d.skip_cutscene()
	else:
		await _scene("16_totem", 2.0, 30.0)
	_check(m.phase == phases.TOTEM, "sie sammelt Kraft")
	t0 = d.time
	if "sprung" not in OS.get_cmdline_user_args():
		await _wait(6.0)
		await _view(_at("totem"), 24.0, "17_kraft")
	print("  %.1f Kraft je Sekunde bei %d Leuten, %d Bilder/s" % [m.power_rate(), m.followers().size(), Engine.get_frames_per_second()])
	if "sprung" in OS.get_cmdline_user_args():
		m.power = m.POWER_NEEDED * 0.75
	Engine.time_scale = 3.0
	await _until(func() -> bool: return m.power > m.POWER_NEEDED * 0.75, 300.0)
	Engine.time_scale = 1.0
	await _view(_at("totem"), 24.0, "17_kraft_voll")
	if "sprung" in OS.get_cmdline_user_args():
		m.power = m.POWER_NEEDED - 1.0
	await _until(func() -> bool: return m.phase == phases.JUMP, 200.0)
	print("  Kraft: %.0f s, %d Leute, %d Mann der Wellen, der vorderste noch %.0f m von der Siedlung" % [d.time - t0,
		m.followers().size(), m.raiders.size(), m.raiders.map(func(u: Unit) -> float: return d.flat_distance(u.position, _at("hollow"))).min()])
	await _scene("18_sprung", 1.2, 80.0)
	_check(d.result == 1, "Sieg")
	await create_timer(2.5).timeout
	await _shot("19_sieg")
	_finish()


## A picture every `every` seconds while the scene runs.
func _scene(shot_name: String, every: float, longest: float) -> void:
	var t: float = 0.0
	var i: int = 0
	while d.in_cutscene() and t < longest:
		await _wait(every)
		t += every
		i += 1
		await _shot("%s_%d" % [shot_name, i])
	_check(not d.in_cutscene(), "Szene %s dauert %.0f s" % [shot_name, t])


func _until(done: Callable, longest: float) -> void:
	var limit: float = d.time + longest
	while not done.call() and d.time < limit:
		await process_frame


func _men(kind: StringName) -> Array[Unit]:
	var out: Array[Unit] = []
	for u: Unit in m.followers():
		if u.unit_kind() == kind and u.in_world:
			out.append(u)
	return out


func _finish() -> void:
	print("MISSION I.6: %s" % ["OK" if _failures == 0 else "%d FEHLER" % _failures])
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
	print("  %5.1f s  %-22s %3d Bilder/s, Rechnen %.1f ms, Simulation %.1f ms" % [Time.get_ticks_msec() / 1000.0, shot_name,
		Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(_out).path_join(shot_name + ".png"))
