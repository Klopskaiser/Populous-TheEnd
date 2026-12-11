extends TestBase

## Headless tests for the scorched ground (user spec 2026-12-10): everything lava
## runs over is burnt (TerrainData.scorch). Nothing grows there and nothing can be
## built there; without new lava the ground recovers over
## Balance.SCORCH_RECOVER_TIME; buildings that already stand are left alone.

const TICK: float = 0.1

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	return {"td": td, "nav": nav, "tribe": tribe, "unit_manager": um,
		"building_manager": bm, "tree_manager": tm, "wood_pile_manager": wpm, "commands": tc}


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


# --- The level itself ---------------------------------------------------------------

func test_fresh_map_is_not_scorched() -> void:
	var td: TerrainData = _flat_terrain()
	check(not td.has_scorch(), "a fresh map has no burnt ground")
	check(not td.is_scorched(Vector2i(60, 60)), "no cell is scorched")
	check_near(td.scorch_level(Vector2i(60, 60)), 0.0, "the level is 0")
	td.tick_scorch(5.0)
	check(td.scorch.is_empty(), "the level array is only allocated once something burns")


func test_scorch_disc_burns_the_cells_in_reach() -> void:
	var td: TerrainData = _flat_terrain()
	td.scorch_disc(60.5, 60.5, 3.0)
	check(td.is_scorched(Vector2i(60, 60)), "the centre cell is burnt")
	check(td.is_scorched(Vector2i(62, 60)), "a cell 2 m out is burnt")
	check(not td.is_scorched(Vector2i(64, 60)), "a cell 4 m out is not")
	check_near(td.scorch_level(Vector2i(60, 60)), 1.0, "freshly burnt is level 1")
	check(td.has_scorch(), "the map now has burnt ground")


func test_water_and_void_do_not_burn() -> void:
	var td: TerrainData = _flat_terrain()
	for vz in range(20, 31):
		for vx in range(20, 31):
			td.set_vertex_height(vx, vz, 0.5)   # a pond
	td.scorch_disc(25.0, 25.0, 3.0)
	check(not td.is_scorched(Vector2i(24, 24)), "a cell under the sea does not burn")
	td.scorch_index(0)   # the grid corner lies outside the disc
	check(not td.is_scorched(Vector2i(0, 0)), "the void does not burn")
	check(not td.has_scorch(), "nothing was burnt")


func test_scorch_fades_back_to_normal() -> void:
	var td: TerrainData = _flat_terrain()
	var cell: Vector2i = Vector2i(60, 60)
	td.scorch_disc(60.5, 60.5, 1.0)
	var steps: int = int(Balance.SCORCH_RECOVER_TIME * 0.5 / TICK)
	for i in range(steps):
		td.tick_scorch(TICK)
	check_near(td.scorch_level(cell), 0.5, "half the recovery time leaves half the level", 0.03)
	check(td.is_scorched(cell), "at level 0.5 the ground still counts as burnt")
	# Down to just under the blocking level.
	var guard: int = 0
	while td.is_scorched(cell) and guard < 100000:
		td.tick_scorch(TICK)
		guard += 1
	check(td.scorch_level(cell) > 0.0 and td.scorch_level(cell) < Balance.SCORCH_BLOCK_LEVEL,
		"below the blocking level the ground is free again while still marked")
	for i in range(int(Balance.SCORCH_RECOVER_TIME / TICK)):
		td.tick_scorch(TICK)
	check_near(td.scorch_level(cell), 0.0, "after the full time the ground is normal")
	check(not td.has_scorch(), "and the map has no burnt ground left")


func test_new_lava_resets_the_recovery() -> void:
	var td: TerrainData = _flat_terrain()
	var cell: Vector2i = Vector2i(60, 60)
	td.scorch_disc(60.5, 60.5, 1.0)
	for i in range(int(Balance.SCORCH_RECOVER_TIME * 0.6 / TICK)):
		td.tick_scorch(TICK)
	check(td.scorch_level(cell) < 0.5, "the ground has recovered more than half")
	td.scorch_disc(60.5, 60.5, 1.0)
	check_near(td.scorch_level(cell), 1.0, "fresh lava burns it fully again")


func test_scorch_survives_a_save() -> void:
	var td: TerrainData = _flat_terrain()
	td.scorch_disc(60.5, 60.5, 2.0)
	for i in range(300):
		td.tick_scorch(TICK)
	var state: Dictionary = td.scorch_state()
	var other: TerrainData = _flat_terrain()
	other.restore_scorch(state)
	check(other.scorch == td.scorch, "the levels come back as saved")
	check(other.scorch_cells().size() == td.scorch_cells().size(),
		"the restored map knows which cells are burnt")
	for i in range(600):
		td.tick_scorch(TICK)
		other.tick_scorch(TICK)
	check(other.scorch == td.scorch, "both recover in step afterwards")
	other.restore_scorch({})
	check(not other.has_scorch(), "a save without burnt ground clears it")


# --- Lava burns the ground ----------------------------------------------------------

func test_lava_surge_scorches_what_it_covers() -> void:
	var w: Dictionary = _make_world()
	var td: TerrainData = w.td
	var surge: LavaSurge = LavaSurge.new()
	surge.setup(Vector3(60.5, 5.0, 60.5), w.unit_manager, td, 4.0)
	surge.lifetime = 12.0
	for i in range(100):
		surge.tick(TICK)
	check(td.is_scorched(Vector2i(60, 60)), "the vent is burnt")
	check(td.is_scorched(Vector2i(63, 60)), "the sheet burnt the ground 3 m out")
	check(not td.is_scorched(Vector2i(66, 60)), "ground beyond the sheet's reach is untouched")
	surge.free()
	_free_world(w)


func test_catapult_puddle_scorches_its_cell() -> void:
	var w: Dictionary = _make_world()
	var td: TerrainData = w.td
	var surge: LavaSurge = LavaSurge.new()
	# On a cell corner: no cell centre lies within the 0.8-m puddle.
	surge.setup(Vector3(40.0, 5.0, 40.0), w.unit_manager, td, SiegeShot.LAVA_RADIUS)
	for i in range(10):
		surge.tick(TICK)
	check(td.is_scorched(Vector2i(40, 40)), "even the small puddle leaves burnt ground")
	surge.free()
	_free_world(w)


func test_lava_flow_scorches_even_without_its_own_crust() -> void:
	var w: Dictionary = _make_world()
	var td: TerrainData = w.td
	# A slope so the flow runs (downhill towards +x).
	for vz in range(td.verts):
		for vx in range(td.verts):
			td.set_vertex_height(vx, vz, 20.0 - float(vx) * 0.15)
	var flow: LavaFlow = LavaFlow.new()
	# The earthquake's fault lava: scorch = false (no black crust of its own).
	flow.setup(Vector3(60.5, td.get_height(60.5, 60.5), 60.5), Vector3(1, 0, 0),
		w.unit_manager, td, 6.0, 6.0, 3.0, false)
	for i in range(50):
		flow.tick(TICK)
	var burnt: int = 0
	for x in range(60, 68):
		if td.is_scorched(Vector2i(x, 60)):
			burnt += 1
	check(burnt >= 3, "the flow left burnt ground along its way (%d cells)" % burnt)
	check(not td.is_scorched(Vector2i(60, 70)), "ground the flow never reached is untouched")
	flow.free()
	_free_world(w)


func test_ground_recovers_on_the_simulation_tick() -> void:
	var w: Dictionary = _make_world()
	var td: TerrainData = w.td
	td.scorch_disc(60.5, 60.5, 1.0)
	for i in range(int(Balance.SCORCH_RECOVER_TIME * 1.05 / TICK)):
		w.unit_manager.tick(TICK)
	check(not td.has_scorch(), "UnitManager.tick lets the burnt ground recover")
	_free_world(w)


# --- Nothing is built, nothing grows --------------------------------------------------

func test_no_building_on_scorched_ground() -> void:
	var w: Dictionary = _make_world()
	var td: TerrainData = w.td
	var tc: TribeCommands = w.commands
	var cell: Vector2i = Vector2i(60, 60)
	check(tc.can_place_at(cell, Hut.FOOTPRINT), "the plot is fine to begin with")
	# One burnt cell in a corner of the footprint is enough.
	td.scorch_index((cell.y + Hut.FOOTPRINT.y - 1) * td.size + cell.x)
	check(not tc.can_place_at(cell, Hut.FOOTPRINT), "a burnt cell blocks the plot")
	check(tc.place_building(w.tribe, HUT_SCENE, cell) == null, "and nothing is placed there")
	check(tc.can_place_at(cell + Vector2i(0, -Hut.FOOTPRINT.y - 2), Hut.FOOTPRINT),
		"a plot next to the burnt ground is still fine")
	var guard: int = 0
	while td.has_scorch() and guard < 100000:
		td.tick_scorch(TICK)
		guard += 1
	check(tc.can_place_at(cell, Hut.FOOTPRINT), "once recovered the plot is buildable again")
	_free_world(w)


func test_standing_building_is_untouched_by_scorch() -> void:
	var w: Dictionary = _make_world()
	var td: TerrainData = w.td
	var hut: Hut = w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(60, 60), 0, true) as Hut
	var hp: int = hut.health
	var c: Vector3 = hut.center_world()
	td.scorch_disc(c.x, c.z, 6.0)
	for i in range(100):
		w.building_manager.tick(TICK)
	check(td.is_scorched(Vector2i(61, 61)), "the ground under the hut is burnt")
	check(hut.health == hp and hut.is_usable(), "the hut on it stands unchanged")
	_free_world(w)


func test_nothing_grows_on_scorched_ground() -> void:
	var w: Dictionary = _make_world()
	var td: TerrainData = w.td
	var tm: TreeManager = w.tree_manager
	var burnt_cell: Vector2i = Vector2i(60, 60)
	var free_cell: Vector2i = Vector2i(80, 80)
	td.scorch_disc(60.5, 60.5, 8.0)
	check(not tm.can_plant_at(burnt_cell, 0), "no sapling can be planted on burnt ground")
	check(tm.can_plant_at(free_cell, 0), "normal ground still takes one")
	# A tree that survived on burnt ground does not grow; one outside does.
	var on_burnt: TreeResource = tm.spawn_tree(burnt_cell, 1)
	var on_free: TreeResource = tm.spawn_tree(free_cell, 1)
	var g0: float = on_burnt.growth
	var f0: float = on_free.growth
	for i in range(100):
		tm.tick(TICK)
	check_near(on_burnt.growth, g0, "the tree on burnt ground did not grow")
	check(on_free.growth > f0, "the tree on normal ground grew")
	# Sprouts never land on burnt ground: every cell around the parent is burnt.
	var before: int = tm.trees.size()
	for i in range(200):
		tm._sprout_near(burnt_cell, TreeResource.TreeType.STANDARD)
	check(tm.trees.size() == before, "no sprout took root on burnt ground")
	_free_world(w)
