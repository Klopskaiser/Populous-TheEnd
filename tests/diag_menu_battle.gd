extends SceneTree

## MENU BATTLE — the battle behind the main menu (user spec 2026-12-12), NOT part of
## the suite. Starts the main menu as the game does, lets the background battle run
## and logs every 10 game seconds: units and vehicles per side, projectiles, ground
## still off its original heights, repairs, spells, frame rate. Then starts a
## skirmish from the menu and checks that nothing of the battle is left.
##
##   godot --path . --headless -s res://tests/diag_menu_battle.gd -- seconds=300 speed=4
##   godot --path . -s res://tests/diag_menu_battle.gd -- seconds=60 shots=<dir>
## Without --headless it saves a still every 15 s (shots=<dir>, default
## user://menu_battle) and the frame rate means something. Untyped on purpose:
## scripts that use the autoloads do not compile as types of a -s script.

const MENU_SCENE: String = "res://scenes/ui/main_menu.tscn"

var _failures: int = 0
var _out_dir: String = "user://menu_battle"


func _initialize() -> void:
	var args: Dictionary = {}
	for arg in OS.get_cmdline_user_args():
		if arg.contains("="):
			args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	var seconds: float = float(args.get("seconds", "120"))
	var speed: float = float(args.get("speed", "1"))
	_out_dir = String(args.get("shots", _out_dir))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	change_scene_to_file(MENU_SCENE)
	_run(seconds, speed)


func _run(seconds: float, speed: float) -> void:
	var game_state: Node = root.get_node("GameState")
	var audio: Node = root.get_node("AudioManager")
	# Wait for the battle (built one frame after the menu).
	var battle: Node = null
	for i in range(120):
		await process_frame
		var menu: Node = current_scene
		if menu != null:
			battle = menu.find_child("MenuBattle", true, false)
		if battle != null:
			break
	_expect(battle != null, "the menu runs a background battle")
	if battle == null:
		quit(1)
		return
	var menu: Node = current_scene
	var um: Node = battle.get("_unit_manager")
	_expect(audio.world_muted, "the world sound is muted behind the menu")
	_expect(not (menu.find_child("UI", true, false) as CanvasLayer).visible, "the match HUD is hidden")
	if speed > 1.0:
		Engine.time_scale = speed
		Engine.max_physics_steps_per_frame = int(speed) * 4
	var headless: bool = DisplayServer.get_name() == "headless"
	var t0: float = float(game_state.match_time)
	var next_log: float = 0.0
	var next_shot: float = 3.0
	var max_total: int = 0
	var max_projectiles: int = 0
	var max_damaged: int = 0
	var fps_sum: float = 0.0
	var fps_n: int = 0
	var fps_min: float = INF
	var fps_min_at: float = 0.0
	var shot: int = 0
	while float(game_state.match_time) - t0 < seconds:
		await process_frame
		var t: float = float(game_state.match_time) - t0
		var total: int = battle.alive_count(0) + battle.alive_count(1)
		max_total = maxi(max_total, total)
		max_projectiles = maxi(max_projectiles, um.projectiles.size())
		if t > 5.0 and speed <= 1.0:
			var fps: float = Engine.get_frames_per_second()
			fps_sum += fps
			fps_n += 1
			if fps < fps_min:
				fps_min = fps
				fps_min_at = t
			if fps < 30.0:
				print("  t=%.1f s: %.0f FPS (Zauber %d, Achse %d, Reparaturen %d, Einheiten %d)" % [
					t, fps, battle.spells_cast, battle.axis_changes, battle.repairs_started, total])
		if t >= next_log:
			next_log += 10.0
			var damaged: int = battle.damaged_vertices()
			max_damaged = maxi(max_damaged, damaged)
			print("t=%5.0f s  Einheiten %3d/%3d  Fahrzeuge %d/%d  Knoten-Einheiten %4d  Projektile %3d  Boden verändert %4d Ecken (Kacheln offen %d)  Reparaturen %d  Zauber %d  Achse %d  im Bild %d  ausgelassen %d  Spawnabstand %.0f/%.0f  FPS %.0f" % [
				t, battle.alive_count(0), battle.alive_count(1), battle.vehicle_count(0),
				battle.vehicle_count(1), um.units.size(), um.projectiles.size(), damaged,
				battle.dirty_tiles(), battle.repairs_started, battle.spells_cast,
				battle.axis_changes, battle.spawns_in_view, battle.spawns_skipped,
				battle.mean_spawn_distance(0), battle.mean_spawn_distance(1),
				Engine.get_frames_per_second()])
		if not headless and t >= next_shot:
			next_shot += 15.0
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(_out_dir.path_join("menu_%02d.png" % shot))
			shot += 1
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 2
	var cap: int = 2 * int(battle.MAX_UNITS)
	_expect(max_total <= cap, "units stay bounded: at most %d alive (cap %d)" % [max_total, cap])
	_expect(um.units.size() <= cap + 80, "unit nodes (corpses included) stay bounded: %d" % um.units.size())
	_expect(max_projectiles < 400, "projectiles stay bounded: at most %d" % max_projectiles)
	_expect(battle.spells_cast > 0, "the shamans cast (%d spells)" % battle.spells_cast)
	print("Längste Spawnsuche: %.1f ms" % (battle.max_search_usec / 1000.0))
	_expect(battle.spawns_in_view == 0, "reinforcements appear out of the picture (%d in view, %d skipped, %d axis turns, %d units spawned)" % [
		battle.spawns_in_view, battle.spawns_skipped, battle.axis_changes, battle.spawned_units])
	print("Boden: höchstens %d Ecken verändert, jetzt %d, %d Reparaturen" % [
		max_damaged, battle.damaged_vertices(), battle.repairs_started])
	if fps_n > 0:
		print("FPS: Mittel %.0f, Minimum %.0f bei t=%.0f s" % [fps_sum / float(fps_n), fps_min, fps_min_at])

	# Start a match from the menu: nothing of the battle may survive.
	var old_td: RefCounted = game_state.terrain_data
	var battle_id: int = battle.get_instance_id()
	menu._launch(MatchConfig.skirmish(1))
	for i in range(10):
		await process_frame
	_expect(not is_instance_id_valid(battle_id), "the background battle is freed")
	_expect(current_scene != null and current_scene.name == "Main", "the match runs")
	_expect(game_state.terrain_data != old_td, "the match has its own world")
	_expect(not audio.world_muted, "the world sound is back on")
	_expect(current_scene.find_child("MenuBattle", true, false) == null, "no MenuBattle in the match")
	var main_um: Node = current_scene.get("_unit_manager")
	_expect(main_um.units.size() < 60, "only the skirmish's own units (%d)" % main_um.units.size())
	_expect(game_state.tribes.size() == 2 and game_state.match_config.mode == MatchConfig.Mode.SKIRMISH,
		"GameState holds the match (%d tribes)" % game_state.tribes.size())
	print("MENU BATTLE: %s (%d Fehler)" % ["OK" if _failures == 0 else "FEHLER", _failures])
	quit(0 if _failures == 0 else 1)


func _expect(cond: bool, msg: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + msg)
	if not cond:
		_failures += 1
