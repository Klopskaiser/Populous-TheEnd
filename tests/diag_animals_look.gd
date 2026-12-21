extends SceneTree

## ANIMALS LOOK (user spec 2026-12-21) — starts Mission I.1 "Gejagt" in the Dornwildnis
## and photographs its animals: a deer herd and a monkey troop grazing, the herd on the
## move, then fleeing from a hunter (NOT part of the suite).
##
## Needs a real renderer, so run it WITHOUT --headless:
##   godot --path . -s res://tests/diag_animals_look.gd -- <output dir> [fog=1] [skirmish=<map id>] [harm=1]
## Without an output dir the stills land in user://animals_look/. Without fog=1 the
## match runs without fog of war, so the herds far from the player can be seen.
## skirmish=<map id>: a skirmish against one AI on that map with the animals turned on
## (MatchConfig.animals, prepared for the skirmish, 2026-12-21) instead of the mission.
##
## Stills (camera like the game, pitch -55 degrees):
##   1_rudel_nah        the deer herd from close by (boom 14)
##   2_rudel_standard   the same herd at the game's default zoom (boom 45)
##   3_affen_nah        a monkey troop from close by
##   4_affen_standard   the troop at the default zoom
##   5_weiter           the herd 40 s later (it grazed and moved on)
##   6_flucht           a hunter of the village walks up: the herd runs
##   7_flucht_spaeter   2.5 s later
##   8_jungtier         a young one born (reproduction; into the fled herd once it is calm
##                      among trees again, else into another), from close by
## harm=1 (plans/10p stage 1b) instead of 2-8: harm to the herd near the camera —
##   9a_brennt          one animal set alight runs off burning
##   9b_fliegt          one thrown, in the air
##   9c_rollt           one tumbling after its landing / on the ground
##   9d_leiche          the dead lying there (no blob shadow)
##   9e_sinkt           a corpse sinking after CORPSE_DURATION
## Mission cutscenes and the title card are skipped, and the wolf is kept at full health
## (the hunters would end the match within 20 s, which pauses the game).
## The console prints where the herds stand, their states and the frame time.

## Loaded at run time: a preload here (before the autoloads) breaks the cached scene
## for the whole match, the huts then spawn nothing.
const BRAVE_PATH: String = "res://scenes/units/brave.tscn"

var _out_dir: String = "user://animals_look"
## Mission cutscenes pause the tree; the diag skips every one as it starts.
var _director: Node = null
## The wolf: the hunters would kill her within 20 s and end the match (tree paused);
## the diag keeps her at full health.
var _wolf: Unit = null
var _title: Control = null
var _fog: bool = false
var _skirmish_map: String = ""
var _harm: bool = false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "fog=1":
			_fog = true
		elif a == "harm=1":
			_harm = true
		elif a.begins_with("skirmish="):
			_skirmish_map = a.trim_prefix("skirmish=")
		elif not a.contains("="):
			_out_dir = a
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	root.size = Vector2i(1600, 900)
	var game_state: Node = root.get_node_or_null("GameState")
	var config: MatchConfig = MatchConfig.mission(&"wolf_1")
	if _skirmish_map != "":
		config = MatchConfig.skirmish(1, _skirmish_map)
		config.animals = true
	config.fog_of_war = _fog
	game_state.match_config = config
	change_scene_to_file("res://scenes/main.tscn")
	_run(game_state)


func _run(game_state: Node) -> void:
	while float(game_state.match_time) < 0.5:
		await process_frame
	var main: Node = current_scene
	# Skip the opening cutscene; the title card is hidden (it covers the screen centre).
	_director = main.get_node_or_null("MissionDirector")
	var tribes: Array = game_state.get("tribes")
	_wolf = (tribes[0] as Tribe).shaman
	var hud: Node = main.get_node_or_null("UI/MissionHud")
	if hud != null:
		_title = hud.get("_title_box") as Control
	_skip_cutscenes()
	var am: Node = main.get("_animals")   # untyped: AnimalManager uses the Events autoload
	var rig: Node3D = main.get("_camera_rig")
	var um: UnitManager = main.get("_unit_manager") as UnitManager
	if am == null:
		print("FEHLER: keine Tiere in der Welt")
		quit(1)
		return
	var deer: Array = []
	var monkeys: Array = []
	for herd: Array in am.herds:
		if herd.is_empty():
			continue
		if (herd[0] as Animal).is_monkey():
			monkeys.append(herd)
		else:
			deer.append(herd)
	print("Rudel: %d Hirsche, %d Affen" % [deer.size(), monkeys.size()])
	var herd: Array = _nearest_herd(deer, rig.global_position)
	var troop: Array = _nearest_herd(monkeys, rig.global_position)

	rig.set_view(_centre(herd), 14.0)
	await _wait(1.5)
	_report("Rudel", herd)
	await _shot("1_rudel_nah")
	if _harm:
		await _harm_shots(am, rig, herd)
		quit()
		return
	rig.set_view(_centre(herd), 45.0)
	await _wait(0.4)
	await _shot("2_rudel_standard")
	if not troop.is_empty():
		rig.set_view(_centre(troop), 12.0)
		await _wait(0.8)
		_report("Affen", troop)
		await _shot("3_affen_nah")
		rig.set_view(_centre(troop), 45.0)
		await _wait(0.4)
		await _shot("4_affen_standard")

	Engine.time_scale = 4.0
	await _wait(40.0)
	Engine.time_scale = 1.0
	rig.set_view(_centre(herd), 20.0)
	await _wait(0.4)
	_report("Rudel nach 40 s", herd)
	await _shot("5_weiter")

	# A hunter of the village (tribe 1) walks into the herd.
	var c: Vector3 = _centre(herd)
	var nav: NavGrid = game_state.get("nav_grid") as NavGrid
	var from: Vector2i = nav.nearest_walkable_cell(nav.world_to_cell(c + Vector3(14.0, 0.0, 0.0)))
	var hunter: Unit = um.spawn_unit(load(BRAVE_PATH) as PackedScene, 1, nav.cell_to_world(from))
	hunter.order_move(c)
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 12000:
		await process_frame
		_skip_cutscenes()
		var fleeing: bool = false
		for a: Animal in herd:
			fleeing = fleeing or a.state == Animal.State.FLEE
		if fleeing:
			break
	await _wait(0.5)
	rig.set_view(_centre(herd), 18.0)
	await _wait(0.1)
	_report("Flucht", herd)
	await _shot("6_flucht")
	await _wait(2.5)
	rig.set_view(_centre(herd), 18.0)
	await _wait(0.1)
	_report("Flucht +2,5 s", herd)
	await _shot("7_flucht_spaeter")

	# A young one: the herd calms down, gets room for one more, the mother walks to a
	# tree beside the herd, eats one wood (the tree shrinks) and gives birth.
	hunter.take_damage(100000)   # the hunter is gone (its body no longer scares: dead)
	# Tried every half second for up to 45 s: the herd has to calm down and needs a tree
	# with wood within ANIMAL_FEED_RADIUS (it may have fled onto open ground; then it
	# wanders back). The fled herd first, then any other one.
	var young: Animal = null
	var order: Array = [am.get("herds").find(herd)]
	for h in range(am.get("herds").size()):
		if not order.has(h):
			order.append(h)
	var t_birth: int = Time.get_ticks_msec()
	var mother: Animal = null
	var eat_shot: bool = false
	var before: int = 0
	while young == null and Time.get_ticks_msec() - t_birth < 45000:
		await _wait(0.5)
		if mother == null or mother.state != Animal.State.FEED:
			if mother != null and int(am.get("animals").size()) > before:
				young = am.get("animals")[am.get("animals").size() - 1]
				break
			if mother != null:
				var t: TreeResource = mother.get_meta("diag_tree") as TreeResource
				print("Fressen abgebrochen: Abstand %.2f m, Baum %s" % [
					Vector2(mother.position.x - t.position.x, mother.position.z - t.position.z).length(),
					("Stufe %d, sperrt %d" % [t.stage, t.blocked_cells()]) if is_instance_valid(t) and not t.felled_flag else "weg"])
			mother = null
			for h in order:
				am.set("capacity", int(am.call("alive_count")) + 1)
				before = am.get("animals").size()
				mother = am.call("start_feeding", h)
				if mother != null:
					herd = am.get("herds")[h]
					mother.set_meta("diag_tree", mother.feed_tree)
					print("Mutter geht zum Baum (Stufe %d, %s, sperrt %d)" % [mother.feed_tree.stage,
						TreeResource.TreeType.keys()[mother.feed_tree.type], mother.feed_tree.blocked_cells()])
					break
		elif not eat_shot and not mother.is_moving():
			eat_shot = true
			rig.set_view(mother.position, 8.0)
			await _wait(0.6)
			_report("Mutter frisst am Baum", herd)
			await _shot("8a_frisst")
	print("Jungtier: %s" % ("geboren" if young != null else "keins (Bedingungen nicht erfüllt)"))
	if young != null:
		rig.set_view(young.position, 10.0)
		await _wait(0.6)
		_report("Mit Jungtier", herd)
		await _shot("8_jungtier")

	var frames: int = 0
	var start: int = Time.get_ticks_usec()
	while frames < 60:
		await process_frame
		frames += 1
	print("Bildzeit: %.2f ms" % (float(Time.get_ticks_usec() - start) / 1000.0 / frames))
	quit()


## Stage 1b stills: fire, a throw, a tumble and corpses in the herd near the camera.
func _harm_shots(am: Node, rig: Node3D, herd: Array) -> void:
	var victims: Array = herd.duplicate()
	if victims.size() < 3:
		print("FEHLER: Rudel zu klein für die Schadensbilder")
		return
	var a_fire: Animal = victims[0]
	var a_throw: Animal = victims[1]
	var a_dead: Animal = victims[2]
	am.call("ignite", a_fire, a_fire.position + Vector3(-2.0, 0.0, 0.0), null, false)
	am.call("throw_animal", a_throw, Vector3(3.0, 9.0, 1.0), 2)
	am.call("hurt", a_dead, 1000)
	await _wait(0.3)
	rig.set_view(a_fire.position, 14.0)
	await _wait(0.1)
	_report("Schaden", victims)
	await _shot("9a_brennt")
	rig.set_view(a_throw.position, 14.0)
	await _wait(0.05)
	print("Flughöhe %.2f m" % a_throw.lift)
	await _shot("9b_fliegt")
	var t0: int = Time.get_ticks_msec()
	while a_throw.state == Animal.State.FLY and Time.get_ticks_msec() - t0 < 4000:
		await process_frame
	if a_throw.state != Animal.State.ROLL:
		am.call("start_roll", a_throw, a_throw.facing, 1.5)
	rig.set_view(a_throw.position, 12.0)
	await _wait(0.1)
	_report("Rollen", victims)
	await _shot("9c_rollt")
	rig.set_view(a_dead.position, 10.0)
	await _wait(0.3)
	await _shot("9d_leiche")
	var t1: int = Time.get_ticks_msec()
	while a_dead.lift > -Balance.CORPSE_SINK_DEPTH * 0.45 and Time.get_ticks_msec() - t1 < 10000:
		await process_frame
	rig.set_view(a_dead.position, 10.0)
	await process_frame
	print("Leiche sinkt: %.2f m" % a_dead.lift)
	await _shot("9e_sinkt")


func _nearest_herd(herds: Array, pos: Vector3) -> Array:
	var best: Array = []
	var best_d: float = INF
	for h: Array in herds:
		var d: float = _centre(h).distance_to(pos)
		if d < best_d:
			best_d = d
			best = h
	return best


func _centre(herd: Array) -> Vector3:
	var s: Vector3 = Vector3.ZERO
	for a: Animal in herd:
		s += a.position
	return s / float(maxi(1, herd.size()))


func _report(label: String, herd: Array) -> void:
	var parts: PackedStringArray = []
	for a: Animal in herd:
		parts.append("%s %s (%.0f, %.0f)" % [Animal.NAMES[a.kind],
			["frisst", "zieht", "flieht", "frisst Holz", "fliegt", "rollt", "tot"][a.state],
			a.position.x, a.position.z])
	print("%s: %s" % [label, ", ".join(parts)])


func _wait(seconds: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(seconds * 1000.0 / maxf(Engine.time_scale, 1.0)):
		await process_frame
		_skip_cutscenes()


func _skip_cutscenes() -> void:
	if _director != null and is_instance_valid(_director):
		_director.call("skip_cutscene")
	if _wolf != null and is_instance_valid(_wolf):
		_wolf.health = _wolf.max_health
	if _title != null and is_instance_valid(_title):
		_title.visible = false   # the mission's title card would cover the screen centre


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img: Image = root.get_texture().get_image()
	var path: String = _out_dir.path_join(name + ".png")
	img.save_png(path)
	print("Bild: ", ProjectSettings.globalize_path(path))
