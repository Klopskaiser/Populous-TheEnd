extends SceneTree

## CURSOR BADGE (2026-12-12), NOT part of the suite: starts a real skirmish, selects
## the player's braves and asks SelectionManager.cursor_badge over the things a
## right-click can hit (screen positions from the game camera, the real raycast):
## open ground, an own tree, a construction site, an intact training camp, an own
## hut, an enemy brave. Then the same with nothing selected.
##
##   godot --path . --headless -s res://tests/diag_cursor_badge.gd

const B = GameCursor.Badge
const NAMES: Array[String] = ["NONE", "WALK", "SWORD", "HAMMER", "AXE", "SHIELD"]
var _failures: int = 0


func _initialize() -> void:
	var game_state: Node = root.get_node_or_null("GameState")
	game_state.match_config = MatchConfig.skirmish(1, "island")
	change_scene_to_file("res://scenes/main.tscn")
	_run(game_state)


func _run(game_state: Node) -> void:
	while float(game_state.match_time) < 1.0:
		await process_frame
	var main: Node = current_scene
	var sel = main.get("_selection")   # untyped: -s scripts compile before the autoloads
	var bm: BuildingManager = main.get("_building_manager") as BuildingManager
	var um: UnitManager = main.get("_unit_manager") as UnitManager
	var tm = main.get("_tree_manager")
	var tc = main.get("_tribe_commands")
	var tribe: Tribe = game_state.get_tribe(0)
	var site: Building = null
	for b in tribe.buildings:
		if b is ReincarnationSite:
			site = b
	var base: Vector3 = site.center_world()
	var rig: Node3D = main.get_node_or_null("CameraRig") as Node3D
	rig.global_position = Vector3(base.x, rig.global_position.y, base.z)
	var nav: NavGrid = bm.nav_grid
	var cell: Vector2i = nav.world_to_cell(base)
	# What a right-click can hit, a little away from the circle.
	# Headless the real mouse sits at (0, 0), over the sidebar: hide it, the badge is
	# asked for explicit screen positions here.
	(main.get_node("UI/Sidebar") as Control).visible = false
	var camp: Building = bm.place(load("res://scenes/buildings/warrior_camp.tscn"), tribe,
		_free_cell(tc, cell + Vector2i(10, 4), Vector2i(4, 4)), 0, true, true)
	# A site with trees in front shows the axe (felling is the click then): find one
	# with no tree around it.
	var temple: Building = bm.place(load("res://scenes/buildings/temple.tscn"), tribe,
		_free_cell(tc, cell + Vector2i(-12, 4), Vector2i(4, 4), tm), 0, false)
	var enemy: Unit = um.spawn_unit(load("res://scenes/units/brave.tscn"), 1, base + Vector3(4.0, 0.0, 8.0))
	var hut: Building = null
	for b in tribe.buildings:
		if b is Hut:
			hut = b
	var tree = null
	var best: float = INF
	for t in tm.trees:
		var d: float = t.position.distance_to(base)
		if d < best and not t.felled_flag:
			best = d
			tree = t
	for i in range(6):
		await physics_frame
	await process_frame
	var braves: Array[Unit] = []
	for u in tribe.units:
		if u is Brave:
			braves.append(u)
	sel.select_units(braves)
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	if tree != null:
		rig.global_position = Vector3(tree.position.x, rig.global_position.y, tree.position.z)
		await process_frame
		_expect(sel.cursor_badge(cam.unproject_position(tree.position + Vector3(0, 1.5, 0))), B.AXE, "tree")
		rig.global_position = Vector3(base.x, rig.global_position.y, base.z)
		await process_frame
	_expect(sel.cursor_badge(cam.unproject_position(camp.center_world() + Vector3(0, 1.0, 0))), B.SHIELD, "training camp")
	_expect(sel.cursor_badge(cam.unproject_position(temple.center_world() + Vector3(0, 0.3, 0))), B.HAMMER, "construction site")
	if hut != null:
		var want: int = B.SHIELD if (hut as Hut).has_crew_room() else B.WALK
		_expect(sel.cursor_badge(cam.unproject_position(hut.center_world() + Vector3(0, 1.0, 0))), want, "own hut")
	_expect(sel.cursor_badge(cam.unproject_position(enemy.position + Vector3(0, 0.7, 0))), B.SWORD, "enemy brave")
	var open_cell: Vector2i = _free_cell(tc, cell + Vector2i(0, -10), Vector2i(5, 5), tm)
	var ground: Vector3 = nav.cell_to_world(open_cell + Vector2i(2, 2))
	ground.y = bm.terrain_data.get_height(ground.x, ground.z)
	_expect(sel.cursor_badge(cam.unproject_position(ground)), B.WALK, "open ground")
	# Magic thorns (2026-12-24): nothing for braves, the sword with a manned fire ram, and the
	# click sends the ram burning; with Shift it waits for its march.
	var bush = tm.spawn_tree(open_cell + Vector2i(2, 2), 2, TreeResource.TreeType.MAGIC_THORN)
	var ram: FireRam = um.spawn_unit(load("res://scenes/units/fire_ram.tscn"), 0,
		nav.cell_to_world(open_cell + Vector2i(2, 9))) as FireRam
	var driver: Unit = um.spawn_unit(load("res://scenes/units/brave.tscn"), 0, ram.position + Vector3(1, 0, 0))
	driver.order_crew(ram)
	for i in range(90):
		await physics_frame
	var at: Vector2 = cam.unproject_position(bush.position + Vector3(0, 0.8, 0))
	_expect(sel.cursor_badge(at), B.WALK, "magic thorns, braves")
	sel.select_units([ram] as Array[Unit])
	_expect(sel.cursor_badge(at), B.SWORD, "magic thorns, fire ram")
	sel._command_move(at, false)
	_check(ram.burns_thorns(), "the click sends the ram burning")
	ram.order_move(ram.position + Vector3(3, 0, 0))
	sel._command_move(at, true)
	_check(not ram.burns_thorns() and ram.order_queue.size() == 1, "with Shift it goes into the queue")
	sel.select_units([] as Array[Unit])
	_expect(sel.cursor_badge(cam.unproject_position(ground)), B.NONE, "nothing selected")
	print("CURSOR BADGE: %s (%d Fehler)" % ["OK" if _failures == 0 else "FEHLER", _failures])
	quit(0 if _failures == 0 else 1)


func _free_cell(tc, near: Vector2i, fp: Vector2i, tm = null) -> Vector2i:
	for r in range(0, 30):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c: Vector2i = near + Vector2i(dx, dz)
				if tc.can_place_at(c, fp) and (tm == null or not _trees_near(tm, c, fp)):
					return c
	return near


func _trees_near(tm, c: Vector2i, fp: Vector2i) -> bool:
	for z in range(c.y - 4, c.y + fp.y + 5):
		for x in range(c.x - 4, c.x + fp.x + 5):
			if tm.has_tree_at(Vector2i(x, z)):
				return true
	return false


func _expect(got: int, want: int, what: String) -> void:
	var ok: bool = got == want
	print(("  ok   " if ok else "  FAIL ") + "%s: %s (erwartet %s)" % [what, NAMES[got], NAMES[want]])
	if not ok:
		_failures += 1


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_failures += 1
