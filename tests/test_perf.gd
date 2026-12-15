extends TestBase

## Phase 8 — performance regression guards. Order-of-magnitude watchdogs, not
## tight benchmarks. The mass move/combat budgets (2000 units) were removed on
## 2026-12-13: they depended on the machine and repeated tests/benchmark_mass.gd.
## Detailed numbers: tests/benchmark_mass.gd and tests/benchmark_earlygame.gd
## (not part of the suite).
##
## Note (Rückabwicklung): the unreachable-wood and early-economy guards were
## removed together with the rolled-back phase-8 behaviour changes.

const TICK: float = 1.0 / 30.0

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const TEMPLE_SCENE: PackedScene = preload("res://scenes/buildings/temple.tscn")


func _make_world(td: TerrainData) -> Dictionary:
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = []
	for i in range(4):
		tribes.append(Tribe.new(i))
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	return {"td": td, "nav": nav, "tribes": tribes, "um": um, "bm": bm,
		"tm": tm, "wpm": wpm}


func _free_world(w: Dictionary) -> void:
	w.bm.free()
	w.tm.free()
	w.wpm.free()
	w.um.free()


# --- Seenland early-economy guard (phase 8.3) ----------------------------------

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const SITE_SCENE: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")
## Generous avg per-tick budget for the seenland churn (measured ~1-4 ms
## after the phase-8.3 fixes; the old thrash sat at 60-100 ms).
const SEENLAND_BUDGET_US: int = 25000

## Rebuild of the reported lag: seenland (256, central lake), 4 AI tribes in
## full build-up. Two guards in one scenario: (1) the economy churn stays
## within an order-of-magnitude tick budget (the retry-storm regression class
## explodes this by 20x+); (2) fresh move commands still respond immediately
## (the phase-8 rollback class: "units ignore orders" — commands must never
## starve behind economy path churn).
func test_seenland_churn_budget_and_command_response() -> void:
	var td: TerrainData = MapGenerator.create_terrain("seenland", 1337)
	var w: Dictionary = _make_world(td)
	var um: UnitManager = w.um
	var nav: NavGrid = w.nav
	um.building_manager = w.bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, w.bm, um, w.tm)
	w.tm.spawn_trees(240, 1337)
	var anchors: Array[Vector2i] = MapGenerator.spawn_anchors(td, "seenland", 4)
	var ais: Array[AIController] = []
	for tribe in w.tribes:
		var anchor: Vector2i = anchors[tribe.id]
		# Minimal starter base: prebuilt hut + braves (no shaman needed).
		for radius in range(0, 40):
			var placed: bool = false
			for cell in AIController.ring_cells(anchor, radius):
				if tc.can_place_at(cell, Hut.FOOTPRINT):
					w.bm.place(HUT_SCENE, tribe, cell, 0, true)
					placed = true
					break
			if placed:
				break
		var spawned: int = 0
		for radius in range(0, 40):
			if spawned >= 12:
				break
			for cell in AIController.ring_cells(anchor + Vector2i(0, 6), radius):
				if spawned >= 12:
					break
				if nav.is_cell_walkable(cell) and (cell.x + cell.y) % 2 == 0:
					um.spawn_unit(BRAVE_SCENE, tribe.id, nav.cell_to_world(cell))
					spawned += 1
		var ai: AIController = AIController.new()
		ai.setup(tribe, tc, um, w.bm, w.tm, nav, anchor)
		ais.append(ai)

	# 45 s churn: AI builds, workers hit lakeside/unreachable layouts.
	var total_us: int = 0
	var ticks: int = 45 * 30
	var ai_accum: float = 0.0
	for t in range(ticks):
		var t0: int = Time.get_ticks_usec()
		for unit in um.units.duplicate():
			if is_instance_valid(unit):
				unit.tick(TICK)
		um.tick(TICK)
		w.bm.tick(TICK)
		w.tm.tick(TICK)
		ai_accum += TICK
		if ai_accum >= 1.0:
			ai_accum -= 1.0
			for ai in ais:
				ai.tick_ai()
		total_us += Time.get_ticks_usec() - t0
	var avg_us: int = total_us / ticks
	check(avg_us < SEENLAND_BUDGET_US,
		"seenland churn stays in budget (avg %d usec < %d)" % [avg_us, SEENLAND_BUDGET_US])

	# Fresh braves obey a move order DURING the churn (no starved commands).
	var movers: Array[Unit] = []
	var spawn_cell: Vector2i = anchors[0] + Vector2i(0, 14)
	for i in range(20):
		var cell: Vector2i = spawn_cell + Vector2i(i % 5, i / 5)
		if nav.is_cell_walkable(cell):
			var u: Unit = um.spawn_unit(BRAVE_SCENE, 0, nav.cell_to_world(cell))
			if u != null:
				movers.append(u)
	check(movers.size() >= 10, "enough command braves spawned (%d)" % movers.size())
	var target: Vector3 = nav.cell_to_world(anchors[0] + Vector2i(-12, 14))
	var starts: Array[Vector3] = []
	for u in movers:
		starts.append(u.position)
	tc.order_move(movers, target)
	for t in range(60):   # 2 s
		for unit in um.units.duplicate():
			if is_instance_valid(unit):
				unit.tick(TICK)
		um.tick(TICK)
	var responded: int = 0
	for i in range(movers.size()):
		var u: Unit = movers[i]
		if not is_instance_valid(u):
			continue
		if u.position.distance_to(starts[i]) > 0.5 \
				or Vector2(u.position.x - target.x, u.position.z - target.z).length() < 4.0:
			responded += 1
	check(responded == movers.size(),
		"every ordered brave responds during churn (%d/%d)" % [responded, movers.size()])
	for ai in ais:
		ai.free()
	tc.free()
	_free_world(w)


## The building grid (BuildingManager.building_indices_touching, perf 2026-12-07) never
## misses a building whose footprint is in reach, returns indices in list order, and
## follows new buildings — unit and golem scans rely on all three.
func test_building_index_matches_full_scan() -> void:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var w: Dictionary = _make_world(td)
	var bm: BuildingManager = w.bm
	for k in range(12):
		bm.place(HUT_SCENE, w.tribes[k % 2], Vector2i(30 + 9 * (k % 4), 30 + 9 * (k / 4)), 0, true)
	bm.place(TEMPLE_SCENE, w.tribes[1], Vector2i(80, 40), 0, true)
	var cs: float = TerrainData.CELL_SIZE
	var ok: bool = true
	var ordered: bool = true
	for round in range(2):
		for qx in range(20, 110, 7):
			for qz in range(20, 70, 7):
				var pos: Vector3 = Vector3(float(qx) * cs, 0.0, float(qz) * cs)
				for reach in [0.5, 4.0, 11.0, 23.0]:
					var got: PackedInt32Array = bm.building_indices_touching(pos, reach)
					for i in range(1, got.size()):
						ordered = ordered and got[i - 1] < got[i]
					for i in range(bm.buildings.size()):
						var b: Building = bm.buildings[i]
						if b.footprint_distance_to(Vector2(pos.x, pos.z)) <= reach and not got.has(i):
							ok = false
		# The index follows a building added after the first queries.
		if round == 0:
			bm.place(TEMPLE_SCENE, w.tribes[0], Vector2i(60, 60), 0, true)
	check(bm.buildings.size() == 14, "all test buildings placed (got %d)" % bm.buildings.size())
	check(ok, "every building whose footprint is in reach comes back from the grid")
	check(ordered, "grid indices come in list order (same order as a full scan)")
	_free_world(w)
