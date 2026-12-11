extends TestBase

## Zauber 16 "Baumwachstum" (Nutzervorgabe 2026-12-06): Wachstumskreis 8 m Durchmesser,
## 60 s, Baeume darin wachsen und vermehren sich doppelt so schnell; Kreise am selben
## Ort multiplizieren sich, jeder laeuft fuer sich ab. Dazu die mit der Baumzahl
## wachsende Stichprobe der Vermehrung (vorher fest 12).


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_tm() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	return {"td": td, "nav": nav, "tm": tm}


func test_spell_numbers() -> void:
	var spell: TreeGrowthSpell = TreeGrowthSpell.new()
	check(spell.id == &"tree_growth" and spell.display_name_de == "Baumwachstum", "named")
	check_near(spell.charge_cost, 170.0, "170 (2026-12-11; was 187, 15 % below the tornado)")
	check(spell.max_charges == 3, "three charges")
	check(spell.cast_range >= 9.0, "no spell under 9 m range")
	check_near(Balance.TREE_GROWTH_SPELL_RADIUS * 2.0, 8.0, "8 m across")
	check_near(Balance.TREE_GROWTH_SPELL_DURATION, 60.0, "60 s")
	var ids: Array[StringName] = []
	for s in Spell.create_player_set():
		ids.append(s.id)
	check(ids.has(&"tree_growth"), "in the full spell set")


func test_factor_stacks_multiplicatively_inside_the_circle() -> void:
	var w: Dictionary = _make_tm()
	var tm: TreeManager = w.tm
	var p: Vector3 = Vector3(40.0, 5.0, 40.0)
	check_near(tm.growth_factor_at(p), 1.0, "no zone: x1")
	tm.add_growth_zone(p)
	check_near(tm.growth_factor_at(p), 2.0, "one zone: x2")
	check_near(tm.growth_factor_at(p + Vector3(3.9, 0.0, 0.0)), 2.0, "inside the 4 m radius")
	check_near(tm.growth_factor_at(p + Vector3(4.2, 0.0, 0.0)), 1.0, "outside: x1")
	tm.add_growth_zone(p)
	check_near(tm.growth_factor_at(p), 4.0, "two zones: x4")
	tm.add_growth_zone(p + Vector3(2.0, 0.0, 0.0))
	check_near(tm.growth_factor_at(p), 8.0, "three overlapping: x8")
	tm.free()


func test_trees_in_the_circle_grow_twice_as_fast() -> void:
	var w: Dictionary = _make_tm()
	var tm: TreeManager = w.tm
	var inside: TreeResource = tm.spawn_tree(Vector2i(40, 40), 1)
	var outside: TreeResource = tm.spawn_tree(Vector2i(80, 80), 1)
	tm.add_growth_zone(inside.position)
	var g_in: float = inside.growth
	var g_out: float = outside.growth
	for i in range(100):   # 10 s
		tm.tick(0.1)
	check_near((inside.growth - g_in) / (outside.growth - g_out), 2.0,
		"twice the growth inside the circle", 0.001)
	tm.free()


func test_each_zone_runs_out_on_its_own() -> void:
	var w: Dictionary = _make_tm()
	var tm: TreeManager = w.tm
	var p: Vector3 = Vector3(40.0, 5.0, 40.0)
	tm.add_growth_zone(p)
	for i in range(300):   # 30 s
		tm.tick(0.1)
	tm.add_growth_zone(p)
	check_near(tm.growth_factor_at(p), 4.0, "both running")
	for i in range(310):   # 31 s more: the first is past its 60 s
		tm.tick(0.1)
	check(tm.growth_zones.size() == 1, "the first zone ran out, the time was not extended")
	check_near(tm.growth_factor_at(p), 2.0, "x2 left")
	for i in range(300):
		tm.tick(0.1)
	check(tm.growth_zones.is_empty(), "all gone after their 60 s")
	tm.free()


func test_cast_opens_a_zone() -> void:
	var w: Dictionary = _make_tm()
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = w.td
	ctx.nav_grid = w.nav
	ctx.tree_manager = w.tm
	var spell: TreeGrowthSpell = TreeGrowthSpell.new()
	spell.charges = 1
	var tribe: Tribe = Tribe.new(0)
	check(spell.cast(tribe, Vector3(30.0, 5.0, 30.0), ctx), "cast succeeds")
	check(spell.charges == 0, "one charge used")
	check(w.tm.growth_zones.size() == 1, "one zone open")
	var no_trees: SpellContext = SpellContext.new()
	spell.charges = 1
	check(not spell.cast(tribe, Vector3.ZERO, no_trees), "no tree manager: no cast")
	check(spell.charges == 1, "charge kept")
	w.tm.free()


func test_reproduction_samples_scale_with_the_tree_count() -> void:
	check(TreeManager.repro_samples(5) == 5, "a few trees: each once, as before")
	check(TreeManager.repro_samples(50) == 12, "small stock: the old 12")
	check(TreeManager.repro_samples(100) == 12, "~100 trees (144 map at start): unchanged")
	check(TreeManager.repro_samples(250) == 30, "250 trees: 30")
	check(TreeManager.repro_samples(1000) == 120, "1000 trees: 120")


# --- AI aim point (2026-12-06) -----------------------------------------------------

func test_spot_is_the_densest_grove_of_growing_trees() -> void:
	var w: Dictionary = _make_tm()
	var tm: TreeManager = w.tm
	var grove: Array[TreeResource] = []
	for c in [Vector2i(40, 40), Vector2i(41, 41), Vector2i(42, 40), Vector2i(40, 42),
			Vector2i(41, 39)]:
		grove.append(tm.spawn_tree(c, 1))
	tm.spawn_tree(Vector2i(60, 60), 1)   # two loners: below the minimum
	tm.spawn_tree(Vector2i(61, 61), 1)
	for c in [Vector2i(55, 30), Vector2i(56, 30), Vector2i(55, 31), Vector2i(56, 31),
			Vector2i(57, 30), Vector2i(57, 31)]:   # full-grown wood: nothing to speed up
		var t: TreeResource = tm.spawn_tree(c, 4)
		t.set_growth(float(t.max_stage()))
	var center: Vector3 = w.nav.cell_to_world(Vector2i(50, 50))
	var spot: Vector3 = tm.growth_spell_spot(center, 30.0, 4)
	check(spot != Vector3.INF, "a grove of five growing trees is found")
	var hits: int = 0
	for t in grove:
		if Vector2(t.position.x, t.position.z).distance_to(Vector2(spot.x, spot.z)) 				<= Balance.TREE_GROWTH_SPELL_RADIUS:
			hits += 1
	check(hits == grove.size(), "the circle covers the whole grove (%d of 5)" % hits)
	tm.add_growth_zone(spot)
	check(tm.growth_spell_spot(center, 30.0, 4) == Vector3.INF,
		"grove already growing, the rest too thin or full-grown: no second cast")
	check(tm.growth_spell_spot(w.nav.cell_to_world(Vector2i(120, 120)), 10.0, 4) == Vector3.INF,
		"nothing out of the search radius")
	tm.free()

func test_full_grown_trees_count_half() -> void:
	var w: Dictionary = _make_tm()
	var tm: TreeManager = w.tm
	tm.spawn_tree(Vector2i(40, 40), 1)
	tm.spawn_tree(Vector2i(42, 40), 1)
	var center: Vector3 = w.nav.cell_to_world(Vector2i(40, 40))
	check(tm.growth_spell_spot(center, 20.0, Balance.AI_TREE_GROWTH_MIN_SCORE) == Vector3.INF,
		"two growing trees alone: 2 points, too few")
	for c in [Vector2i(40, 42), Vector2i(42, 42)]:
		var t: TreeResource = tm.spawn_tree(c, 4)
		t.set_growth(float(t.max_stage()))
	check_near(Balance.AI_TREE_GROWTH_GROWN_WEIGHT, 0.5, "a full-grown tree is worth half")
	check(tm.growth_spell_spot(center, 20.0, Balance.AI_TREE_GROWTH_MIN_SCORE) != Vector3.INF,
		"plus two full-grown ones: 3 points, worth a cast")
	tm.free()
