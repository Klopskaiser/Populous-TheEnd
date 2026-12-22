extends SceneTree

## STAMPEDE UND GOETTERVISION IM ECHTEN SKIRMISH (2026-12-22), NICHT Teil der Suite: startet
## eine Partie mit abgeschalteten wilden Tieren, waehlt die Zauber ueber die Tasten U und O,
## zielt und klickt mit echten Eingabeereignissen und laesst dann die Plage laufen (Zeitraffer).
##
##   godot --path . -s res://tests/diag_stampede_look.gd -- <Ausgabeordner> [<Minuten Plage, sonst 6>]
##
## Ohne --headless und ohne die Maus dabei zu bewegen.

var _out: String = "user://stampede"
var _failures: int = 0
var _minutes: int = 6


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		_minutes = int(args[1])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1600, 900)
	var game_state: Node = root.get_node_or_null("GameState")
	var config: MatchConfig = MatchConfig.skirmish(1, "island_large")
	config.animals = false
	game_state.match_config = config
	change_scene_to_file("res://scenes/main.tscn")
	_run(game_state)


func _run(game_state: Node) -> void:
	while float(game_state.match_time) < 3.0:
		await process_frame
	var main: Node = current_scene
	var am = main.get("_animals")   # untyped: -s scripts compile before the autoloads
	var rig = main.get("_camera_rig")
	var um: UnitManager = main.get("_unit_manager") as UnitManager
	var trees = main.get("_tree_manager")
	var tribe: Tribe = game_state.get_tribe(0)
	_check(am != null and am.animals.is_empty(), "ohne wilde Tiere laeuft der Manager leer mit")
	# The tree nearest to the shaman that she can cast on.
	var shaman: Unit = tribe.shaman
	var best: Vector3 = shaman.position
	var best_d: float = INF
	for t in trees.trees:
		var d: float = t.position.distance_to(shaman.position)
		if t.wood_yield() > 0 and trees.count_trees_near(t.position, 8.0) >= 4 and d < best_d:
			best_d = d
			best = t.position
	var at: Vector3 = um.nav_grid.cell_to_world(um.nav_grid.nearest_walkable_cell(um.nav_grid.world_to_cell(best)))
	for id in [&"stampede", &"god_vision"]:
		tribe.get_spell(id).charges = 2
	rig.set_view(at, 26.0)
	await _frames(30)
	var cam: Camera3D = root.get_camera_3d()
	var wood: int = _wood(trees)
	var count: int = trees.trees.size()
	_key(KEY_U)
	await _frames(2)
	_mouse_move(cam.unproject_position(at))
	await _frames(6)
	await _shot("1_zielen")
	_click(cam.unproject_position(at))
	for i in range(900):
		if not am.animals.is_empty():
			break
		await process_frame
	_check(am.animals.size() == Balance.STAMPEDE_ANIMALS, "%d Tiere da" % am.animals.size())
	await _frames(40)
	await _shot("2_beschworen")
	print("Baeume %d, Holz %d, Platz wild %d, Plage %d" % [count, wood, am.animal_cap(), am.animal_cap(true)])
	await _fight_and_whirl(main, am, rig, um, at)
	# Göttervision on the far side of the map.
	var far: Vector3 = Vector3.INF
	for b in um.building_manager.buildings:
		if is_instance_valid(b) and b.tribe_id == 1:
			far = b.center_world()
			break
	rig.set_view(far, 45.0)
	await _frames(30)
	await _shot("3_vision_vorher")
	_key(KEY_O)
	await _frames(2)
	_mouse_move(cam.unproject_position(far))
	await _frames(6)
	_click(cam.unproject_position(far))
	await _frames(90)
	_check(tribe.get_spell(&"god_vision").charges == 1, "Göttervision gewirkt")
	await _shot("4_vision")
	Engine.time_scale = 8.0
	for minute in range(1, _minutes + 1):
		var until: float = float(game_state.match_time) + 60.0
		while float(game_state.match_time) < until:
			await process_frame
		print("%d min: %d Tiere, %d Baeume, Holz %d" % [minute, am.alive_count(), trees.trees.size(), _wood(trees)])
	Engine.time_scale = 1.0
	rig.set_view(at, 40.0)
	await _frames(20)
	await _shot("5_nach_der_plage")
	print("Fertig, %d Fehler" % _failures)
	quit(1 if _failures > 0 else 0)


## A warrior (hit points of a hundred) strikes a hind, a stag and a monkey: they fight back
## (series of pictures over one blow). Then a tornado takes up the rest.
func _fight_and_whirl(main: Node, am, rig, um: UnitManager, at: Vector3) -> void:
	var foes: Array[Unit] = []
	for kind in [Animal.Kind.DEER, Animal.Kind.STAG, Animal.Kind.MONKEY]:
		for a: Animal in am.animals:
			if a.kind != kind or not a.is_alive() or a.state == Animal.State.FIGHT:
				continue
			var war: Unit = um.spawn_unit(load("res://scenes/units/warrior.tscn"), 1,
				a.position + Vector3(1.2, 0, 0.4))
			war.max_health = 100000
			war.health = 100000
			a.max_health = 100000
			a.health = 100000
			am.hurt(a, 1, war)
			foes.append(war)
			rig.set_view(a.position, 9.0)
			await _frames(45)
			_check(a.state == Animal.State.FIGHT, "%s wehrt sich" % Animal.NAMES[kind])
			for i in range(4):
				await _shot("fight_%d_%d" % [kind, i])
				await _frames(5)
			break
	for war in foes:
		war.health = 0
		war._die()
	rig.set_view(at, 24.0)
	var vortex: TornadoVortex = TornadoVortex.new()
	var target: Vector3 = am.animals[am.animals.size() - 1].position
	vortex.setup(0, target, um, um.terrain_data, um.building_manager)
	um.register_projectile(vortex)
	rig.set_view(target, 22.0)
	var most: int = 0
	for i in range(90):
		await process_frame
		var riding: int = 0
		for a: Animal in am.animals:
			riding += 1 if a.carrier != null else 0
		if riding > most:
			most = riding
			await _shot("tornado")
	_check(most > 0, "%d Tiere kreisen zugleich im Wirbelsturm" % most)
	await _frames(400)


func _wood(trees) -> int:
	var sum: int = 0
	for t in trees.trees:
		sum += t.wood_yield()
	return sum


func _key(code: Key) -> void:
	for down in [true, false]:
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = code
		key.pressed = down
		Input.parse_input_event(key)


func _mouse_move(at: Vector2) -> void:
	root.warp_mouse(at)
	var mm: InputEventMouseMotion = InputEventMouseMotion.new()
	mm.position = at
	mm.global_position = at
	Input.parse_input_event(mm)


func _click(at: Vector2) -> void:
	for down in [true, false]:
		var mb: InputEventMouseButton = InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = down
		mb.position = at
		mb.global_position = at
		Input.parse_input_event(mb)


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("  Bild %s" % name)


func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["OK" if ok else "FEHLER", what])
	if not ok:
		_failures += 1
