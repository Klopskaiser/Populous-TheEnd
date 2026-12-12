extends TestBase

## The battle behind the main menu (user spec 2026-12-12): its match configuration,
## the cap on reinforcements and the levelling of spell-changed ground back to the
## map's original heights. The running scene itself is checked by
## tests/diag_menu_battle.gd (frames needed).


func test_menu_battle_config() -> void:
	var config: MatchConfig = MatchConfig.menu_battle()
	check(config.mode == MatchConfig.Mode.MENU_BATTLE, "its own mode")
	check(config.tribe_count() == 2, "two sides")
	check(config.has_shaman(0) and config.has_shaman(1), "both sides have a shaman")
	check(not config.can_save(), "never saved")
	check(config.mode_label() != "Partie", "it has a name (%s)" % config.mode_label())
	# Appended last: the saved numbers of the older modes stay as they were.
	check(int(MatchConfig.Mode.VEHICLE_BATTLE) == 5 and int(MatchConfig.Mode.MENU_BATTLE) == 6,
		"the saved mode numbers are unchanged")


func test_reinforcements_stop_at_the_cap() -> void:
	check(MenuBattle.room_for(0, 7) == 7, "an empty side takes the whole squad")
	check(MenuBattle.room_for(MenuBattle.MAX_UNITS - 3, 7) == 3, "near the cap only the rest")
	check(MenuBattle.room_for(MenuBattle.MAX_UNITS, 7) == 0, "at the cap nothing")
	check(MenuBattle.room_for(MenuBattle.MAX_UNITS + 5, 7) == 0, "above it (conversions) nothing either")


func test_spawn_search_stays_on_the_own_side() -> void:
	check(MenuBattle.SPAWN_MIN_RADIUS < MenuBattle.SPAWN_MAX_RADIUS, "the search has rings to run over")
	check(MenuBattle.SPAWN_HALF_ANGLE < 90.0, "a side never spawns on the enemy's half")
	check(MenuBattle.SPAWN_CHECK_REACH >= 2.0, "a whole squad stays hidden, not just its anchor")
	check(MenuBattle.AXIS_JITTER < 45.0, "a turned axis stays roughly square to the view")


func test_repair_plan_returns_the_original_heights() -> void:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var original: PackedFloat32Array = td.heights.duplicate()
	var plan: Dictionary = MenuBattle.repair_plan(td, original, Rect2i(10, 10, 20, 20))
	check((plan.indices as PackedInt32Array).is_empty(), "untouched ground needs no repair")
	# A crater and a hill inside the area, one change outside it.
	td.set_vertex_height(15, 16, 1.0)
	td.set_vertex_height(20, 22, 9.0)
	td.set_vertex_height(60, 60, 7.0)
	plan = MenuBattle.repair_plan(td, original, Rect2i(10, 10, 20, 20))
	var indices: PackedInt32Array = plan.indices
	var targets: PackedFloat32Array = plan.targets
	check(indices.size() == 2, "exactly the two changed vertices of the area (%d)" % indices.size())
	for k in range(indices.size()):
		check_near(targets[k], 5.0, "back to the original height")
	var rect: Rect2i = plan.rect
	check(rect.has_point(Vector2i(15, 16)) and rect.has_point(Vector2i(19, 21)),
		"the morph rect covers the cells around them (%s)" % rect)
	check(not rect.has_point(Vector2i(60, 60)), "and not the change outside")
	# Applied like a TerrainMorph at its end: nothing left to level.
	for k in range(indices.size()):
		td.heights[indices[k]] = targets[k]
	plan = MenuBattle.repair_plan(td, original, Rect2i(10, 10, 20, 20))
	check((plan.indices as PackedInt32Array).is_empty(), "after the repair the area is as it was")


func test_menu_spells_are_real_and_leave_nothing_behind() -> void:
	var ids: Array[StringName] = []
	for spell in Spell.create_player_set():
		ids.append(spell.id)
	for id in MenuBattle.SPELLS:
		check(id in ids, "%s is a spell of the set" % id)
	for id in [&"golem", &"demon_golem", &"genesis_golem", &"tree_growth"]:
		check(not (id in MenuBattle.SPELLS), "%s stays out (it would stay on the map)" % id)
