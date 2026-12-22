extends SceneTree

## JAGD MIT MAUS UND TASTE (2026-12-21, plans/10p), NICHT Teil der Suite: startet ein echtes
## Skirmish, stellt Braves und Krieger neben ein Rudel und gibt die Befehle ueber echte
## Eingabeereignisse: Rechtsklick auf ein Tier, dann Taste L und ein gezogenes Rechteck.
## Prueft Auftrag und weisse Ringe, schreibt Bilder (Ring, Rechteck, Brave mit Fleisch).
##
##   godot --path . -s res://tests/diag_hunt_look.gd -- <Ausgabeordner>
##
## Ohne --headless und ohne die Maus dabei zu bewegen.

var _out: String = "user://hunt"
var _failures: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	root.size = Vector2i(1600, 900)
	var game_state: Node = root.get_node_or_null("GameState")
	game_state.match_config = MatchConfig.skirmish(1, "island_large")
	change_scene_to_file("res://scenes/main.tscn")
	_run(game_state)


func _run(game_state: Node) -> void:
	while float(game_state.match_time) < 3.0:
		await process_frame
	var main: Node = current_scene
	var sel = main.get("_selection")   # untyped: -s scripts compile before the autoloads
	var um: UnitManager = main.get("_unit_manager") as UnitManager
	var nav: NavGrid = um.nav_grid
	var am = main.get("_animals")
	var rig = main.get("_camera_rig")
	(main.get_node("UI/Sidebar") as Control).visible = false
	var tribe: Tribe = game_state.get_tribe(0)
	var home: Vector3 = tribe.buildings[0].center_world()
	var herd: Array = []
	var best: float = INF
	for h: Array in am.herds:
		if h.size() >= 3 and h[0].position.distance_to(home) < best \
				and nav.same_island(home, h[0].position):
			best = h[0].position.distance_to(home)
			herd = h.duplicate()
	am.set_physics_process(false)   # they stand still while the mouse aims
	var c: Vector3 = Vector3.ZERO
	for a in herd:
		c += a.position / float(herd.size())
	var braves: Array[Unit] = []
	for i in range(3):
		braves.append(um.spawn_unit(load("res://scenes/units/brave.tscn"), 0, _ground(nav, c + Vector3(-7 + i, 0, 7))))
	var war: Unit = um.spawn_unit(load("res://scenes/units/warrior.tscn"), 0, _ground(nav, c + Vector3(-3, 0, 8)))
	# Room and people for the meat: at the start the population is full, and hunters wait then.
	for i in range(3):
		var cell: Vector2i = main._find_plot(nav.world_to_cell(home) + Vector2i(8, i * 6 - 6), Hut.FOOTPRINT, nav)
		var hut: Hut = um.building_manager.place(load("res://scenes/buildings/hut.tscn"), tribe, cell, 0, true, true) as Hut
		hut.upgrade_instantly(Balance.HUT_CREW_PER_STAGE.size() - 1)
		while i < 2 and hut.has_crew_room():
			hut.admit_crew(um.spawn_unit(load("res://scenes/units/brave.tscn"), 0, hut.edge_spawn_position()))
	rig.set_view(c, 24.0)
	await _frames(30)
	var cam: Camera3D = root.get_camera_3d()
	print("Rudel mit %d Tieren, %.0f m vom Dorf" % [herd.size(), best])

	# 1) Right-click on an animal: brave and warrior.
	sel.select_units([braves[0], war] as Array[Unit])
	var at: Vector2 = cam.unproject_position(herd[0].position + Vector3(0, 0.6, 0))
	_check(sel.cursor_badge(at) == GameCursor.Badge.SWORD, "Schwert am Mauszeiger ueber dem Tier")
	_mouse(MOUSE_BUTTON_RIGHT, at, true)
	await _frames(1)
	_mouse(MOUSE_BUTTON_RIGHT, at, false)
	await _frames(4)
	_check(braves[0].hunt_animal != null and war.hunt_animal == braves[0].hunt_animal,
		"Rechtsklick: Brave und Krieger jagen dasselbe Tier")
	_check(sel.tree_mark.active_marks() == 1, "ein weisser Ring blinkt (%d)" % sel.tree_mark.active_marks())
	await _shot("1_rechtsklick_ring")
	braves[0].order_move(braves[0].position)
	war.order_move(war.position)
	await _frames(60)

	# 2) Key L and a drawn rectangle.
	rig.set_view(c, 24.0)
	await _frames(20)
	sel.select_units(braves)
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_L
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(2)
	_check(sel.hunt_arm_active, "Taste L schaltet das Rechteck scharf")
	var box: Rect2 = Rect2(cam.unproject_position(herd[0].position), Vector2.ZERO)
	for a in herd:
		box = box.expand(cam.unproject_position(a.position))
	box = box.grow(60.0)
	_mouse(MOUSE_BUTTON_LEFT, box.position, true)
	await _frames(2)
	var mm: InputEventMouseMotion = InputEventMouseMotion.new()
	mm.position = box.end
	mm.global_position = box.end
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(mm)
	await _frames(2)
	await _shot("2_rechteck")
	_mouse(MOUSE_BUTTON_LEFT, box.end, false)
	await _frames(4)
	var hunting: int = 0
	for b in braves:
		if (b as Brave).has_hunt_area() and b.hunt_animal != null:
			hunting += 1
	# The few hut people of the start need one meat or none: the other braves wait.
	var waiting: int = braves.filter(func(b: Unit) -> bool: return (b as Brave).hunt_waiting).size()
	var housed: int = tribe.housed_breeders()
	_check(hunting == mini(3, int(ceil(housed / 10.0))) and hunting + waiting == 3,
		"%d Huettenleute: %d Braves jagen, %d warten" % [housed, hunting, waiting])
	print("       Hinweis am Mauszeiger: ", main.find_children("*", "CursorCountLabel", true, false)[0].text)
	_check(sel.tree_mark.active_marks() >= herd.size(), "Ringe um das Rudel (%d)" % sel.tree_mark.active_marks())
	await _shot("3_gebiet_ringe")

	# 3) The hunt itself, with the meat on the shoulder.
	am.set_physics_process(true)
	Engine.time_scale = 3.0
	var carrier: Brave = null
	var t0: float = float(game_state.match_time)
	while carrier == null and float(game_state.match_time) - t0 < 90.0:
		await process_frame
		for b in braves:
			if is_instance_valid(b) and (b as Brave).hunt_prey:
				carrier = b as Brave
	Engine.time_scale = 1.0
	_check(carrier != null, "ein Brave traegt Beute")
	if carrier != null:
		await _frames(10)
		rig.set_view(carrier.position, 9.0)
		await _frames(6)
		_check(carrier.anim_base_name == &"carry_meat_walk", "mit dem Fleisch-Sheet (%s)" % carrier.anim_base_name)
		await _shot("4_fleisch_tragen")
	Engine.time_scale = 4.0
	while tribe.hunt_meat_delivered == 0 and float(game_state.match_time) - t0 < 240.0:
		await process_frame
	_check(tribe.hunt_meat_delivered > 0, "Fleisch kommt an (%.0f s Spielzeit)" % (float(game_state.match_time) - t0))
	print("Fehler: %d" % _failures)
	quit(1 if _failures > 0 else 0)


func _ground(nav: NavGrid, p: Vector3) -> Vector3:
	return nav.cell_to_world(nav.nearest_walkable_cell(nav.world_to_cell(p)))


func _mouse(button: MouseButton, at: Vector2, pressed: bool) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = button
	e.position = at
	e.global_position = at
	e.pressed = pressed
	e.button_mask = (MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) \
		if pressed else 0
	Input.parse_input_event(e)


func _frames(n: int) -> void:
	for i in range(n):
		await process_frame


func _check(ok: bool, what: String) -> void:
	print("%s %s" % ["OK    " if ok else "FEHLER", what])
	if not ok:
		_failures += 1


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
