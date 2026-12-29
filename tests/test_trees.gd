extends TestBase

## Headless tests for the tree types (standard / leaf / bamboo / palm): ground-band
## dependent growth and reproduction, bamboo's stage-2 cap and yield, the palm's
## sand rule and stage-3 cap, sprout type inheritance, the home-ground flag cache
## invalidation and the typed map-gen start distribution (spawn_trees shares +
## spawn_groves + spawn_palm_groves).


## Flat map at height h: 5.0 lies in the grass band, 3.0 is walkable sand.
func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


## Grass (x <= split_x) / sand split with the boundary column unwalkable
## (slope > MAX_SLOPE), so sprout candidates are cleanly grass or sand.
func _split_terrain(split_x: int = 64) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for z in range(td.verts):
		for x in range(td.verts):
			td.heights[z * td.verts + x] = 5.0 if x <= split_x else 3.0
	return td


func _make_tm(td: TerrainData) -> Dictionary:
	var nav: NavGrid = NavGrid.new(td)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	return {"td": td, "nav": nav, "tm": tm}


# --- Growth (continuous, deterministic) --------------------------------------------

func test_growth_rate_by_type_and_ground() -> void:
	var base: float = 1.0 / TreeResource.GROWTH_TIME
	var grass: Dictionary = _make_tm(_flat_terrain(5.0))
	var standard_g: TreeResource = grass.tm.spawn_tree(Vector2i(20, 20), 1)
	var leaf_g: TreeResource = grass.tm.spawn_tree(
		Vector2i(40, 40), 1, TreeResource.TreeType.LEAF)
	check_near(standard_g.growth_rate(), base, "standard on grass grows at the base rate")
	check_near(leaf_g.growth_rate(), base * 1.5, "leaf on grass grows 1.5x")
	var sand: Dictionary = _make_tm(_flat_terrain(3.0))
	var standard_s: TreeResource = sand.tm.spawn_tree(Vector2i(20, 20), 1)
	var leaf_s: TreeResource = sand.tm.spawn_tree(
		Vector2i(40, 40), 1, TreeResource.TreeType.LEAF)
	var bamboo_s: TreeResource = sand.tm.spawn_tree(
		Vector2i(60, 60), 1, TreeResource.TreeType.BAMBOO)
	check_near(standard_s.growth_rate(), base, "standard off grass keeps the base rate")
	check_near(leaf_s.growth_rate(), base * 0.75, "leaf off grass grows 0.75x")
	check_near(bamboo_s.growth_rate(), 0.0, "bamboo off grass grows 0 (pause)")
	grass.tm.free()
	sand.tm.free()


## Variants are looks of ONE type: both show up in a wood, the cell decides, nothing else differs.
func test_variants_belong_to_one_type() -> void:
	for type in [TreeResource.TreeType.STANDARD, TreeResource.TreeType.LEAF]:
		var w: Dictionary = _make_tm(_flat_terrain(5.0))
		var tm: TreeManager = w.tm
		var variants: Array = Balance.TREE_TYPE_PARAMS[type].variants
		var seen: Dictionary = {}
		for x in range(12):
			for z in range(12):
				var tree: TreeResource = tm.spawn_tree(Vector2i(30 + 2 * x, 30 + 2 * z), 4, type)
				seen[tree.model_path()] = int(seen.get(tree.model_path(), 0)) + 1
				var twin: TreeResource = TreeResource.new()
				twin.type = type
				twin.position = tree.position
				check(twin.model_path() == tree.model_path(), "the cell decides the look")
				twin.free()
				check(tree.type == type and tree.wood_yield() == 4, "type and wood stay the same")
		check(seen.size() == variants.size(), "every variant of type %d shows up" % type)
		for path in variants:
			check(ResourceLoader.exists("res://assets/" + String(path)), "%s exists" % path)
			check(int(seen.get(path, 0)) >= 144 / 4, "%s is no rarity (%d of 144)" % [path, int(seen.get(path, 0))])
		tm.free()


func test_growth_is_continuous_and_deterministic() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(5.0))
	var tree: TreeResource = w.tm.spawn_tree(Vector2i(20, 20), 1)
	# Half a stage time: wood stage unchanged, model scale strictly between
	# the two neighbouring stage scales (continuous visual growth).
	tree.grow_tick(TreeResource.GROWTH_TIME * 0.5)
	check(tree.stage == 1, "half a stage time keeps the wood stage")
	check(tree.growth > 1.45 and tree.growth < 1.55, "growth progressed continuously")
	var s1: float = float(Balance.TREE_TYPE_PARAMS[0].stage_scales[1])
	var s2: float = float(Balance.TREE_TYPE_PARAMS[0].stage_scales[2])
	check(tree.scale.x > s1 and tree.scale.x < s2,
		"model scale sits between the stage scales")
	tree.grow_tick(TreeResource.GROWTH_TIME * 0.51)
	check(tree.stage == 2, "one full stage time advances exactly one wood stage")
	w.tm.free()


func test_growth_scale_updates_quantized() -> void:
	# A single 30-Hz tick moves growth far below GROWTH_SCALE_QUANT — the
	# transform must NOT be touched every tick (update budget), but it must
	# move once enough growth accumulated.
	var w: Dictionary = _make_tm(_flat_terrain(5.0))
	var tree: TreeResource = w.tm.spawn_tree(Vector2i(20, 20), 1)
	var before: float = tree.scale.x
	tree.grow_tick(1.0 / 30.0)
	check(tree.growth > 1.0, "growth advanced on the tick")
	check_near(tree.scale.x, before, "scale untouched below the quantisation step")
	tree.grow_tick(10.0)
	check(tree.scale.x > before, "scale advanced after enough growth")
	w.tm.free()


# --- Bamboo ----------------------------------------------------------------------

func test_bamboo_caps_at_stage_two_and_two_wood() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(5.0))
	var bamboo: TreeResource = w.tm.spawn_tree(
		Vector2i(30, 30), 4, TreeResource.TreeType.BAMBOO)
	check(bamboo.stage == 2, "spawn stage is clamped to the bamboo max stage 2")
	check(bamboo.wood_yield() == 2, "stage 2 bamboo holds 2 wood")
	bamboo.grow_tick(TreeResource.GROWTH_TIME * 100.0)
	check(bamboo.stage == 2, "bamboo never grows past stage 2")
	var wood: int = bamboo.harvest_one() + bamboo.harvest_one()
	check(wood == 2 and bamboo.felled_flag, "bamboo yields exactly 2 wood in total")
	w.tm.free()


func test_bamboo_dead_on_sand() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(3.0))
	var bamboo: TreeResource = w.tm.spawn_tree(
		Vector2i(30, 30), 1, TreeResource.TreeType.BAMBOO)
	check(not bamboo.on_home, "bamboo registered as off-grass")
	bamboo.grow_tick(TreeResource.GROWTH_TIME * 10.0)
	check(bamboo.stage == 1, "bamboo off grass does not grow (rate 0)")
	for i in range(60):
		w.tm._reproduce()
	check(w.tm.trees.size() == 1, "bamboo off grass never reproduces (factor 0)")
	w.tm.free()


func test_bamboo_sprouts_only_on_grass() -> void:
	var w: Dictionary = _make_tm(_split_terrain(64))
	w.tm.spawn_tree(Vector2i(62, 60), 2, TreeResource.TreeType.BAMBOO)
	for i in range(30):
		w.tm._sprout_near(Vector2i(62, 60), TreeResource.TreeType.BAMBOO)
	check(w.tm.trees.size() > 1, "sprouting at the grass/sand border produced trees")
	# Aggregated on purpose: the sprout COUNT is random, so one check per tree
	# would make the suite's assertion total drift run to run.
	var off_grass: Vector2i = Vector2i(-1, -1)
	for tree: TreeResource in w.tm._tree_cells.keys():
		var c: Vector2i = w.tm._tree_cells[tree]
		if not w.td.is_grass(c):
			off_grass = c
	check(off_grass.x < 0, "every sprouted tree sits on grass (offender %s)" % off_grass)
	w.tm.free()


# --- Palm (user spec 2026-12-11) ------------------------------------------------------

func test_palm_grows_only_on_sand_half_faster() -> void:
	var base: float = 1.0 / TreeResource.GROWTH_TIME
	var sand: Dictionary = _make_tm(_flat_terrain(3.0))
	var palm_s: TreeResource = sand.tm.spawn_tree(
		Vector2i(30, 30), 1, TreeResource.TreeType.PALM)
	check(palm_s.on_home, "palm on sand stands on its home ground")
	check_near(palm_s.growth_rate(), base * 1.5, "palm on sand grows 1.5x the fir's rate")
	var grass: Dictionary = _make_tm(_flat_terrain(5.0))
	var palm_g: TreeResource = grass.tm.spawn_tree(
		Vector2i(30, 30), 1, TreeResource.TreeType.PALM)
	check(not palm_g.on_home, "palm on grass is off its home ground")
	check_near(palm_g.growth_rate(), 0.0, "palm off sand grows 0 (pause)")
	for i in range(60):
		grass.tm._reproduce()
	check(grass.tm.trees.size() == 1, "palm off sand never reproduces (factor 0)")
	sand.tm.free()
	grass.tm.free()


func test_palm_caps_at_three_wood() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(3.0))
	var palm: TreeResource = w.tm.spawn_tree(
		Vector2i(30, 30), 4, TreeResource.TreeType.PALM)
	check(palm.stage == 3, "spawn stage is clamped to the palm max stage 3")
	check(palm.wood_yield() == 3, "a full-grown palm holds 3 wood")
	palm.grow_tick(TreeResource.GROWTH_TIME * 100.0)
	check(palm.stage == 3, "the palm never grows past stage 3")
	var wood: int = palm.harvest_one() + palm.harvest_one() + palm.harvest_one()
	check(wood == 3 and palm.felled_flag, "the palm yields exactly 3 wood in total")
	w.tm.free()


func test_palm_sprouts_only_on_sand() -> void:
	# Grass for x <= 64, sand beyond; the parent stands on the sand side.
	var w: Dictionary = _make_tm(_split_terrain(64))
	w.tm.spawn_tree(Vector2i(67, 60), 2, TreeResource.TreeType.PALM)
	for i in range(30):
		w.tm._sprout_near(Vector2i(67, 60), TreeResource.TreeType.PALM)
	check(w.tm.trees.size() > 1, "sprouting at the grass/sand border produced palms")
	var off_sand: Vector2i = Vector2i(-1, -1)
	for tree: TreeResource in w.tm._tree_cells.keys():
		var c: Vector2i = w.tm._tree_cells[tree]
		if not w.td.is_sand(c):
			off_sand = c
	check(off_sand.x < 0, "every sprouted palm sits on sand (offender %s)" % off_sand)
	w.tm.free()


func test_palm_home_flag_follows_deformation() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(3.0))
	var cell: Vector2i = Vector2i(30, 30)
	var palm: TreeResource = w.tm.spawn_tree(cell, 1, TreeResource.TreeType.PALM)
	check(palm.on_home, "palm starts on sand")
	# Raise the cell into the grass band: the beach is gone under the palm.
	for dz in range(2):
		for dx in range(2):
			w.td.heights[(cell.y + dz) * w.td.verts + cell.x + dx] = 5.0
	w.tm._on_terrain_deformed(Rect2i(cell, Vector2i(1, 1)))
	check(not palm.on_home, "deformation refreshed the palm's home flag")
	check_near(palm.growth_rate(), 0.0, "the palm pauses once its sand is gone")
	w.tm.free()


func test_sand_band() -> void:
	var td: TerrainData = _flat_terrain(3.0)
	check(td.is_sand(Vector2i(60, 60)) and not td.is_grass(Vector2i(60, 60)),
		"height 3.0 is sand, not grass")
	check(not td.is_sand(Vector2i(0, 0)), "a cell outside the disc is no sand")
	check(not _flat_terrain(5.0).is_sand(Vector2i(60, 60)), "the grass band is no sand")
	check(not _flat_terrain(TerrainData.SEA_LEVEL).is_sand(Vector2i(60, 60)),
		"the sea floor is no sand")


# --- Inheritance & compatibility ---------------------------------------------------

func test_sprout_inherits_type() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(5.0))
	var parent: TreeResource = w.tm.spawn_tree(
		Vector2i(60, 60), 3, TreeResource.TreeType.LEAF)
	for i in range(30):
		w.tm._sprout_near(Vector2i(60, 60), parent.type)
	check(w.tm.trees.size() > 1, "leaf parent produced sprouts")
	# Aggregated: the sprout count is random (see above).
	var wrong_type: int = 0
	for tree: TreeResource in w.tm.trees:
		if tree.type != TreeResource.TreeType.LEAF:
			wrong_type += 1
	check(wrong_type == 0, "every sprout inherited the LEAF type")
	w.tm.free()


func test_spawn_tree_defaults_to_standard() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(5.0))
	var tree: TreeResource = w.tm.spawn_tree(Vector2i(20, 20), 2)
	check(tree.type == TreeResource.TreeType.STANDARD,
		"two-argument spawn_tree stays STANDARD (forester compatibility)")
	check(tree.stage == 2, "stage argument unchanged")
	w.tm.free()


# --- Grass cache -------------------------------------------------------------------

func test_grass_cache_invalidated_on_deformation() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(5.0))
	var cell: Vector2i = Vector2i(30, 30)
	var leaf: TreeResource = w.tm.spawn_tree(cell, 2, TreeResource.TreeType.LEAF)
	check(leaf.on_home, "leaf starts on grass")
	# Raise the cell's four corner verts above the grass band (rock height).
	for dz in range(2):
		for dx in range(2):
			w.td.heights[(cell.y + dz) * w.td.verts + cell.x + dx] = 12.0
	w.tm._on_terrain_deformed(Rect2i(cell, Vector2i(1, 1)))
	check(not leaf.on_home, "deformation refreshed the cached grass flag")
	w.tm.free()


# --- Map generation ------------------------------------------------------------------

func test_map_gen_rolls_all_types_on_grass() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(5.0))
	w.tm.spawn_trees(120, 12345)
	w.tm.spawn_groves(3)
	var seen: Dictionary = {}
	for tree: TreeResource in w.tm.trees:
		seen[tree.type] = true
	check(seen.has(TreeResource.TreeType.STANDARD), "map gen placed standard trees")
	check(seen.has(TreeResource.TreeType.LEAF), "map gen placed leaf trees")
	check(seen.has(TreeResource.TreeType.BAMBOO), "map gen placed bamboo")
	# Start trees get a spread growth fraction so their (deterministic) wood
	# stage boundaries do not line up in sync.
	var fractional: int = 0
	for tree: TreeResource in w.tm.trees:
		if absf(tree.growth - roundf(tree.growth)) > 0.01:
			fractional += 1
	check(fractional > 0, "wild start trees carry spread growth fractions")
	w.tm.free()


func test_map_gen_palms_and_standard_on_sand() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(3.0))
	w.tm.spawn_trees(60, 12345)
	w.tm.spawn_groves(3)
	w.tm.spawn_palm_groves(3)
	check(w.tm.trees.size() >= 60, "wild distribution spawned on sand")
	# Aggregated: the tree count varies with the grove rolls (see above).
	var grass_types: int = 0
	var palms: int = 0
	var standard: int = 0
	for tree: TreeResource in w.tm.trees:
		match tree.type:
			TreeResource.TreeType.PALM:
				palms += 1
			TreeResource.TreeType.STANDARD:
				standard += 1
			_:
				grass_types += 1
	check(grass_types == 0, "sand map gen places no leaf trees or bamboo")
	check(palms > standard and standard > 0,
		"sand map gen places mostly palms plus some standard trees (%d / %d)" % [palms, standard])
	w.tm.free()


func test_map_gen_no_palms_on_grass() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(5.0))
	w.tm.spawn_trees(120, 12345)
	w.tm.spawn_groves(3)
	w.tm.spawn_palm_groves(3)
	var palms: int = 0
	for tree: TreeResource in w.tm.trees:
		if tree.type == TreeResource.TreeType.PALM:
			palms += 1
	check(palms == 0, "a map without sand gets no palms")
	w.tm.free()

# ============================================================================
# Aus test_tree_priority.gd (2026-12-13 zusammengelegt).
# Bug-Backlog #4: the tree search preferred the beeline-nearest tree even when
# it stands below a cliff (reachable only via a long ramp detour), instead of a
# same-level tree slightly farther away. TreeManager.best_tree now ranks
# candidates by beeline + height malus and VERIFIES the best few with a real
# NavGrid path (early accept when the path is roughly the beeline; walks
# beyond PATH_RADIUS_FACTOR x the search radius are rejected). Also used by
# the construction-worker search (Brave._nearest_claimable_tree).
# ============================================================================

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")

## Plateau world: high level (9 m) for x <= 40, low level (3 m) for x >= 46,
## hard cliff between them (unwalkable) — except a walkable ramp strip at
## z 60..70 (slope 1 m per cell). Both levels form ONE island via the ramp.
func _plateau_terrain() -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for vz in range(td.size + 1):
		for vx in range(td.size + 1):
			var h: float
			if vx <= 40:
				h = 9.0
			elif vx >= 46:
				h = 3.0
			elif vz >= 60 and vz <= 70:
				h = 9.0 - float(vx - 40)          # ramp: 1 m/cell, walkable
			else:
				h = 9.0 if vx <= 42 else 3.0      # cliff: 6 m step, unwalkable
			td.set_vertex_height(vx, vz, h)
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _plateau_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	return {"td": td, "nav": nav, "tm": tm}


func _free_world(w: Dictionary) -> void:
	w.tm.free()


## Search position on the plateau near the cliff edge.
func _edge_pos(w: Dictionary) -> Vector3:
	return w.nav.cell_to_world(Vector2i(38, 20))


func test_terrain_setup_ramp_connects_levels() -> void:
	var w: Dictionary = _make_world()
	check(w.nav.is_cell_walkable(Vector2i(38, 20)), "plateau is walkable")
	check(w.nav.is_cell_walkable(Vector2i(48, 20)), "low level is walkable")
	check(not w.nav.is_cell_walkable(Vector2i(42, 20)), "cliff is unwalkable")
	check(w.nav.same_island(_edge_pos(w), w.nav.cell_to_world(Vector2i(48, 20))),
		"ramp connects both levels into one island")
	_free_world(w)


func test_same_level_tree_wins_over_cliff_tree() -> void:
	var w: Dictionary = _make_world()
	# Beeline-nearest tree below the cliff (10 m away, 6 m lower) vs. a
	# same-level plateau tree 13.5 m away.
	var below: TreeResource = w.tm.spawn_tree(Vector2i(48, 20), 3)
	var level: TreeResource = w.tm.spawn_tree(Vector2i(25, 20), 3)
	check(w.tm.nearest_tree(_edge_pos(w)) == level,
		"the same-level tree wins although the cliff tree is beeline-nearer")
	var claimed: TreeResource = w.tm.claim_nearest_tree(_edge_pos(w), 50.0, self)
	check(claimed == level, "claiming picks the same-level tree too")
	check(below != null, "cliff tree still exists")   # silence unused warning
	_free_world(w)


func test_cliff_tree_still_found_as_fallback() -> void:
	var w: Dictionary = _make_world()
	# Only the tree below the cliff exists — it is reachable (via the ramp)
	# and must still be found despite the malus.
	var below: TreeResource = w.tm.spawn_tree(Vector2i(48, 20), 3)
	check(w.tm.nearest_tree(_edge_pos(w)) == below,
		"with no alternative the reachable cliff tree is still picked")
	_free_world(w)


func test_search_radius_still_respected() -> void:
	var w: Dictionary = _make_world()
	w.tm.spawn_tree(Vector2i(25, 20), 3)   # 13.5 m from the edge position
	check(w.tm.claim_nearest_tree(_edge_pos(w), 8.0, self) == null,
		"a tree beyond the search radius is not claimed")
	check(w.tm.claim_nearest_tree(_edge_pos(w), 20.0, self) != null,
		"the same tree is claimed once the radius covers it")
	_free_world(w)


func test_nearest_of_two_same_level_trees_wins() -> void:
	var w: Dictionary = _make_world()
	var near: TreeResource = w.tm.spawn_tree(Vector2i(30, 20), 3)
	w.tm.spawn_tree(Vector2i(20, 20), 3)
	check(w.tm.nearest_tree(_edge_pos(w)) == near,
		"on equal height plain distance still decides")
	_free_world(w)


# --- Construction workers (Brave._nearest_claimable_tree, the real repro) -----

## Plateau world with managers wired for buildings/units.
func _make_build_world() -> Dictionary:
	var td: TerrainData = _plateau_terrain()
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
	return {"td": td, "nav": nav, "tribe": tribe, "tm": tm, "wpm": wpm,
		"um": um, "bm": bm}


func _free_build_world(w: Dictionary) -> void:
	w.bm.free()
	w.um.free()
	w.wpm.free()
	w.tm.free()


## The reported bug: hut site at the plateau edge, a tree below the cliff
## (beeline-near, huge ramp detour) and a tree on the plateau. The worker
## must pick the plateau tree.
func test_site_worker_prefers_plateau_tree() -> void:
	var w: Dictionary = _make_build_world()
	var site: Building = w.bm.place(HUT_SCENE, w.tribe, Vector2i(34, 18), 0, false)
	var brave: Brave = w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(33, 20)))
	brave.job = site
	var below: TreeResource = w.tm.spawn_tree(Vector2i(44, 20), 3)   # below the cliff
	var level: TreeResource = w.tm.spawn_tree(Vector2i(24, 20), 3)   # on the plateau
	var picked: TreeResource = brave._nearest_claimable_tree(false)
	check(picked == level,
		"the construction worker picks the plateau tree, not the cliff tree")
	check(below != null, "cliff tree still exists")
	_free_build_world(w)


## With ONLY the cliff tree in reach the worker rejects the giant detour
## (the site stalls via the wood re-check instead of cliff-running).
func test_site_worker_rejects_giant_detour() -> void:
	var w: Dictionary = _make_build_world()
	var site: Building = w.bm.place(HUT_SCENE, w.tribe, Vector2i(34, 18), 0, false)
	var brave: Brave = w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(33, 20)))
	brave.job = site
	w.tm.spawn_tree(Vector2i(44, 20), 3)   # only option: below the cliff
	check(brave._nearest_claimable_tree(false) == null,
		"a walk far beyond the search radius is not worth it -> no tree")
	_free_build_world(w)


## The loose chop chain (small radius) also refuses the cliff detour.
func test_chop_chain_refuses_cliff_detour() -> void:
	var w: Dictionary = _make_world()
	w.tm.spawn_tree(Vector2i(44, 20), 3)   # 6 m beeline, ~95 m walk
	check(w.tm.claim_nearest_tree(_edge_pos(w), 8.0, self, _edge_pos(w)) == null,
		"chain radius 8: the ~95 m ramp walk is rejected")
	_free_world(w)


# --- Negative-verdict cache (Seenland early-game lag) ---------------------------

## Rejected candidates (too far on foot) are cached: the SAME expensive A*
## must not run again on the next search, and cached negatives no longer eat
## the PATH_CANDIDATES budget — deeper candidates get verified instead.
func test_negative_verdicts_are_cached_and_budget_moves_on() -> void:
	var w: Dictionary = _make_world()
	# Four cliff trees rank first (beeline + malus < 46) but walk ~95 m; the
	# plateau tree at 46 m ranks fifth and is directly reachable.
	w.tm.spawn_tree(Vector2i(44, 20), 3)
	w.tm.spawn_tree(Vector2i(44, 23), 3)
	w.tm.spawn_tree(Vector2i(46, 20), 3)
	w.tm.spawn_tree(Vector2i(44, 17), 3)
	var plateau: TreeResource = w.tm.spawn_tree(Vector2i(38, 66), 3)
	var origin: Vector3 = _edge_pos(w)

	TreeManager.dbg_best_tree_paths = 0
	var first: TreeResource = w.tm.best_tree(origin, origin, 50.0, false)
	check(TreeManager.dbg_best_tree_paths == 4,
		"first search burns its 4 A* slots on the cliff trees")
	check(first == null, "all 4 verified candidates are too far -> no pick")

	TreeManager.dbg_best_tree_paths = 0
	var second: TreeResource = w.tm.best_tree(origin, origin, 50.0, false)
	check(TreeManager.dbg_best_tree_paths == 1,
		"second search skips the cached negatives (1 A* for the plateau tree)")
	check(second == plateau,
		"the budget moves past cached negatives to the reachable tree")
	_free_world(w)


## A cached NO_PATH verdict dies with the next walkability change — a
## construction footprint that blocked the way must not ban a tree for long.
func test_no_path_verdict_invalidated_by_grid_change() -> void:
	var w: Dictionary = _make_world()
	var tree: TreeResource = w.tm.spawn_tree(Vector2i(38, 66), 3)
	var origin: Vector3 = _edge_pos(w)
	var bucket: Vector2i = w.nav.world_to_cell(origin)
	bucket = Vector2i(bucket.x >> TreeManager.VERDICT_BUCKET_SHIFT,
		bucket.y >> TreeManager.VERDICT_BUCKET_SHIFT)
	var key: Vector4i = Vector4i(bucket.x, bucket.y, 38, 66)
	var now: int = Time.get_ticks_msec()

	# Seed a fresh NO_PATH verdict: the search skips the tree without an A*.
	w.tm._verdict_cache[key] = [TreeManager.VERDICT_NO_PATH, now + 100000,
		w.nav.change_version]
	check(w.tm.best_tree(origin, origin, 50.0, false) == null,
		"a fresh NO_PATH verdict suppresses the tree")

	# Any walkability change bumps change_version -> verdict is stale.
	w.nav.update_region(Rect2i(100, 100, 2, 2))
	check(w.tm.best_tree(origin, origin, 50.0, false) == tree,
		"a grid change invalidates the NO_PATH verdict immediately")

	# An expired verdict (TTL) is also re-checked.
	w.tm._verdict_cache[key] = [TreeManager.VERDICT_NO_PATH, now - 1,
		w.nav.change_version]
	check(w.tm.best_tree(origin, origin, 50.0, false) == tree,
		"an expired verdict is re-checked")
	_free_world(w)

# ============================================================================
# Aus test_tree_growth_spell.gd (2026-12-13 zusammengelegt).
# Zauber 16 "Baumwachstum" (Nutzervorgabe 2026-12-06): Wachstumskreis 12 m Durchmesser,
# 60 s, Baeume darin wachsen und vermehren sich dreimal so schnell; Kreise am selben
# Ort multiplizieren sich, jeder laeuft fuer sich ab. Dazu die mit der Baumzahl
# wachsende Stichprobe der Vermehrung (vorher fest 12).
# ============================================================================

func _make_tm_spell() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	return {"td": td, "nav": nav, "tm": tm}


func test_spell_numbers() -> void:
	var spell: TreeGrowthSpell = TreeGrowthSpell.new()
	check(spell.id == &"tree_growth" and spell.display_name_de == "Baumwachstum", "named")
	check_near(spell.charge_cost, 180.0, "180 (2026-12-29; was 210)")
	check(spell.max_charges == 3, "three charges")
	check_near(spell.cast_range, 12.0, "12 m range (2026-12-29; was 10)")
	check_near(Balance.TREE_GROWTH_SPELL_RADIUS * 2.0, 12.0, "12 m across (2026-12-29; was 10)")
	check_near(Balance.TREE_GROWTH_SPELL_DURATION, 60.0, "60 s")
	var ids: Array[StringName] = []
	for s in Spell.create_player_set():
		ids.append(s.id)
	check(ids.has(&"tree_growth"), "in the full spell set")


func test_factor_stacks_multiplicatively_inside_the_circle() -> void:
	var w: Dictionary = _make_tm_spell()
	var tm: TreeManager = w.tm
	var p: Vector3 = Vector3(40.0, 5.0, 40.0)
	check_near(tm.growth_factor_at(p), 1.0, "no zone: x1")
	tm.add_growth_zone(p)
	check_near(tm.growth_factor_at(p), 3.0, "one zone: x3 (2026-12-29; was x4)")
	check_near(tm.growth_factor_at(p + Vector3(5.9, 0.0, 0.0)), 3.0, "inside the 6 m radius")
	check_near(tm.growth_factor_at(p + Vector3(6.2, 0.0, 0.0)), 1.0, "outside: x1")
	tm.add_growth_zone(p)
	check_near(tm.growth_factor_at(p), 9.0, "two zones: x9")
	tm.add_growth_zone(p + Vector3(2.0, 0.0, 0.0))
	check_near(tm.growth_factor_at(p), 27.0, "three overlapping: x27")
	tm.free()


func test_trees_in_the_circle_grow_three_times_as_fast() -> void:
	var w: Dictionary = _make_tm_spell()
	var tm: TreeManager = w.tm
	var inside: TreeResource = tm.spawn_tree(Vector2i(40, 40), 1)
	var outside: TreeResource = tm.spawn_tree(Vector2i(80, 80), 1)
	tm.add_growth_zone(inside.position)
	var g_in: float = inside.growth
	var g_out: float = outside.growth
	for i in range(100):   # 10 s
		tm.tick(0.1)
	check_near((inside.growth - g_in) / (outside.growth - g_out), 3.0,
		"three times the growth inside the circle", 0.001)
	tm.free()


func test_each_zone_runs_out_on_its_own() -> void:
	var w: Dictionary = _make_tm_spell()
	var tm: TreeManager = w.tm
	var p: Vector3 = Vector3(40.0, 5.0, 40.0)
	tm.add_growth_zone(p)
	for i in range(300):   # 30 s
		tm.tick(0.1)
	tm.add_growth_zone(p)
	check_near(tm.growth_factor_at(p), 9.0, "both running")
	for i in range(310):   # 31 s more: the first is past its 60 s
		tm.tick(0.1)
	check(tm.growth_zones.size() == 1, "the first zone ran out, the time was not extended")
	check_near(tm.growth_factor_at(p), 3.0, "x3 left")
	for i in range(300):
		tm.tick(0.1)
	check(tm.growth_zones.is_empty(), "all gone after their 60 s")
	tm.free()


func test_cast_opens_a_zone() -> void:
	var w: Dictionary = _make_tm_spell()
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
	var w: Dictionary = _make_tm_spell()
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
	var w: Dictionary = _make_tm_spell()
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

# ============================================================================
# Aus test_build_over_trees.gd (2026-12-13 zusammengelegt).
# Headless tests for building over trees (user spec 2026-12-10): a construction
# site may be placed where trees stand. Its workers fell them first; only then is
# the plot graded. The wood of those trees goes to the site like any other.
# ============================================================================

const TICK: float = 0.05
const MAX_TICKS: int = 20000


func _make_world_overbuild() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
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


func _free_world_overbuild(w: Dictionary) -> void:
	w.commands.free()
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


func test_placement_over_trees() -> void:
	var w: Dictionary = _make_world_overbuild()
	var tc: TribeCommands = w.commands
	var cell: Vector2i = Vector2i(60, 60)
	w.tree_manager.spawn_tree(Vector2i(61, 62), 3)
	check(not tc.can_place_at(cell, Hut.FOOTPRINT),
		"the plain plot check still wants clear ground (start bases, AI plot search)")
	check(tc.can_place_at(cell, Hut.FOOTPRINT, 0, true),
		"with trees allowed the wooded plot is valid")
	var hut: Hut = tc.place_building(w.tribe, HUT_SCENE, cell) as Hut
	check(hut != null, "a construction site can be placed over a tree")
	check(hut.has_site_trees() and hut.site_tree_count() == 1, "the site knows its tree")
	check(not hut.needs_flatten(), "grading waits while the tree stands")
	check(w.tree_manager.has_tree_at(Vector2i(61, 62)), "placing the site does not remove the tree")
	_free_world_overbuild(w)


func test_trees_are_felled_before_the_plot_is_graded() -> void:
	var w: Dictionary = _make_world_overbuild()
	var td: TerrainData = w.td
	var tm: TreeManager = w.tree_manager
	var bm: BuildingManager = w.building_manager
	# Bumpy but placeable plot, so there is grading to do.
	td.raise_area(Vector2(62.0, 62.0), 3.0, 1.2)
	w.nav.update_region(Rect2i(56, 56, 12, 12))
	var on_plot: Array[Vector2i] = [Vector2i(60, 60), Vector2i(62, 62), Vector2i(63, 61)]
	for c in on_plot:
		tm.spawn_tree(c, 3)
	var heights_before: PackedFloat32Array = td.heights.duplicate()
	var hut: Hut = w.commands.place_building(w.tribe, HUT_SCENE, Vector2i(60, 60)) as Hut
	check(hut != null and hut.site_tree_count() == 3, "the site starts with three trees on it")
	# More wood nearby for the rest of the cost.
	for c: Vector2i in [Vector2i(53, 60), Vector2i(53, 63), Vector2i(56, 68),
			Vector2i(68, 56), Vector2i(69, 60), Vector2i(68, 67)]:
		tm.spawn_tree(c, 3)
	var braves: Array[Brave] = []
	for i in range(3):
		var brave: Brave = w.unit_manager.spawn_unit(
			BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(56 + i, 58))) as Brave
		brave.order_build(hut)
		braves.append(brave)

	# Phase 1: until the plot is clear nobody grades.
	var graded_early: bool = false
	var ticks: int = 0
	while hut.has_site_trees() and ticks < MAX_TICKS:
		bm.tick(TICK)
		for brave in braves:
			brave.tick(TICK)
			# Only while a tree still stands: the last tree can fall in the middle of
			# this loop, and a brave ticked after that may grade at once (legal).
			if brave.task == Brave.Task.FLATTEN and hut.has_site_trees():
				graded_early = true
		ticks += 1
	check(not hut.has_site_trees(), "the trees on the plot were felled (took %d ticks)" % ticks)
	check(not graded_early, "no worker graded while a tree still stood")
	var untouched: bool = true
	for vz in range(60, 65):
		for vx in range(60, 65):
			if absf(td.vertex_height(vx, vz) - heights_before[vz * td.verts + vx]) > 0.0001:
				untouched = false
	check(untouched, "the plot's ground was not graded before the trees were gone")
	for c in on_plot:
		check(not tm.has_tree_at(c), "tree at %s is gone" % c)
	check(hut.needs_flatten(), "now the plot wants grading")
	check(not hut._destroyed, "the site did not decay while its trees were felled")

	# Phase 2: the ordinary flow takes over and finishes the hut.
	while hut.under_construction and ticks < MAX_TICKS:
		bm.tick(TICK)
		for brave in braves:
			brave.tick(TICK)
		ticks += 1
	check(not hut.under_construction, "the hut is finished (took %d ticks)" % ticks)
	check(hut.foundation_done, "the foundation was levelled")
	check(hut.wood_delivered == Hut.WOOD_COST, "all wood was delivered")
	_free_world_overbuild(w)


func test_site_trees_are_felled_even_when_no_wood_is_needed() -> void:
	var w: Dictionary = _make_world_overbuild()
	var tm: TreeManager = w.tree_manager
	var bm: BuildingManager = w.building_manager
	tm.spawn_tree(Vector2i(61, 61), 3)
	var hut: Hut = w.commands.place_building(w.tribe, HUT_SCENE, Vector2i(60, 60)) as Hut
	# The whole cost already lies at the door: the site wants no more wood.
	w.wood_pile_manager.deposit(hut.delivery_point(), Hut.WOOD_COST)
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(57, 58))) as Brave
	brave.order_build(hut)
	var ticks: int = 0
	while hut.under_construction and ticks < MAX_TICKS:
		bm.tick(TICK)
		brave.tick(TICK)
		ticks += 1
	check(not tm.has_tree_at(Vector2i(61, 61)), "the tree on the plot was felled anyway")
	check(not hut.under_construction, "and the hut was built (took %d ticks)" % ticks)
	_free_world_overbuild(w)


func test_site_tree_prefers_the_tree_with_fewer_hands() -> void:
	var w: Dictionary = _make_world_overbuild()
	var tm: TreeManager = w.tree_manager
	var near: TreeResource = tm.spawn_tree(Vector2i(60, 60), 3)
	var far: TreeResource = tm.spawn_tree(Vector2i(63, 63), 3)
	var hut: Hut = w.commands.place_building(w.tribe, HUT_SCENE, Vector2i(60, 60)) as Hut
	var from: Vector3 = w.nav.cell_to_world(Vector2i(58, 58))
	check(hut.site_tree(from) == near, "the nearest tree on the plot comes first")
	near.add_claimer(self)
	check(hut.site_tree(from) == far, "a tree somebody already works on comes second")
	near.remove_claimer(self)
	# A burning tree is left to burn down; it still blocks the grading.
	near.ignite()
	check(hut.site_tree(from) == far, "a burning tree is not chopped")
	check(hut.has_site_trees(), "but it still stands on the plot")
	_free_world_overbuild(w)


# --- Thorn bush (2026-12-21) --------------------------------------------------------

## The thorn bush closes the 3 x 3 cells around it for walking and building and opens
## them again when it is gone; overlapping bushes of a hedge count per cell.
func test_thorn_bush_blocks_its_cells_until_it_is_gone() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(5.0))
	var nav: NavGrid = w.nav
	var a: TreeResource = w.tm.spawn_tree(Vector2i(40, 40), 2, TreeResource.TreeType.THORN)
	var b: TreeResource = w.tm.spawn_tree(Vector2i(42, 40), 2, TreeResource.TreeType.THORN)
	for c in [Vector2i(39, 39), Vector2i(40, 40), Vector2i(41, 41), Vector2i(43, 40)]:
		check(not nav.is_cell_walkable(c), "cell %s of the hedge is closed" % c)
		check(nav.is_cell_blocked_by_building(c), "... and nobody builds on %s" % c)
	check(nav.is_cell_walkable(Vector2i(44, 40)), "next to the hedge is open ground")
	w.tm.fell_tree(a)
	check(nav.is_cell_walkable(Vector2i(39, 40)), "the felled bush opens its own cells")
	check(not nav.is_cell_walkable(Vector2i(41, 40)),
		"a cell the other bush still covers stays closed")
	w.tm.fell_tree(b)
	check(nav.is_cell_walkable(Vector2i(41, 40)) and nav.is_cell_walkable(Vector2i(43, 40)),
		"with the hedge gone the way is free")
	check(not w.tm.is_blocked_by_tree(Vector2i(41, 40)), "no blocked cell is left over")
	w.tm.free()


## It never grows or spreads, yields two wood and shrinks with the first cut; the
## other trees still do not block.
func test_thorn_bush_is_static_and_yields_two_wood() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(5.0))
	var bush: TreeResource = w.tm.spawn_tree(Vector2i(40, 40), 2, TreeResource.TreeType.THORN)
	var fir: TreeResource = w.tm.spawn_tree(Vector2i(60, 60), 3)
	check(w.nav.is_cell_walkable(Vector2i(61, 60)) and fir.reach_extra() == 0.0,
		"a fir blocks nothing")
	check_near(bush.growth_rate(), 0.0, "the bush does not grow")
	check(bush.wood_yield() == 2, "two wood in a bush")
	check(bush.reach_extra() == TerrainData.CELL_SIZE, "cut from outside its cells")
	for i in range(200):
		w.tm.tick(0.5)
	var thorns: int = 0
	for t in w.tm.trees:
		if t.type == TreeResource.TreeType.THORN:
			thorns += 1
	check(thorns == 1, "it sprouts no other bushes (got %d)" % thorns)
	check(w.tm.harvest_tree(bush) == 1 and bush.stage == 1, "the first cut leaves a smaller bush")
	w.tm.free()


# --- Magic thorns (user spec 2026-12-24, mission I.5) ---------------------------------

## Magic thorns block like the thorn bush, hold no wood and count for none, and nothing but a
## fire ram's flame harms them: fire goes out again, tornado, bolt, axe and golem fail.
func test_magic_thorns_withstand_everything_but_the_ram() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(5.0))
	var tm: TreeManager = w.tm
	var bush: TreeResource = tm.spawn_tree(Vector2i(40, 40), 2, TreeResource.TreeType.MAGIC_THORN)
	check(not w.nav.is_cell_walkable(Vector2i(41, 41)), "it closes the cells around it")
	check(bush.wood_yield() == 0 and not bush.can_claim() and not bush.is_fellable(), "no wood, no fell order")
	check(tm.area_trees(Rect2(35, 35, 12, 12)).is_empty(), "the fell rectangle leaves it out")
	check(tm.count_trees_near(bush.position, 10.0) == 0 and tm.count_trees_near(bush.position, 10.0, true) == 0,
		"it does not count as a tree nearby")
	check(tm.wood_yield_near(bush.position, 10.0) == 0, "nor as wood")
	check(tm.nearest_tree(bush.position) == null and tm.grove_candidates(bush.position).is_empty(),
		"the AI finds no grove in it")
	check(tm.ignite_in_radius(bush.position, 3.0) == 0, "fire does not set it alight")
	check(bush.shows_flame() and not bush.is_burning(), "the flame only licks at it")
	for i in range(60):
		tm.tick(0.1)
	check(not bush.shows_flame() and tm.burning_trees().is_empty(), "and goes out")
	check(tm.uproot_in_radius(bush.position, 3.0).is_empty(), "the tornado does not take it")
	check(tm.damage_tree(bush), "a bolt hits it")
	check(tm.harvest_tree(bush) == 0 and tm.fell_tree(bush) == 0 and tm.browse_tree(bush, 2) == 0,
		"no axe, golem or animal gets anything")
	check(is_instance_valid(bush) and tm.trees.size() == 1 and bush.stage == 2, "it stands whole")
	check(not w.nav.is_cell_walkable(Vector2i(41, 41)), "and still blocks")
	tm.free()


## Three bursts burn it down; within one burst it is hit once.
func test_magic_thorns_burn_down_after_three_bursts() -> void:
	var w: Dictionary = _make_tm(_flat_terrain(5.0))
	var tm: TreeManager = w.tm
	var bush: TreeResource = tm.spawn_tree(Vector2i(40, 40), 2, TreeResource.TreeType.MAGIC_THORN)
	var plain: TreeResource = tm.spawn_tree(Vector2i(43, 40), 2, TreeResource.TreeType.THORN)
	for burst in range(3):
		check(not bush.is_burning(), "not alight before burst %d" % (burst + 1))
		var struck: Dictionary = {}
		check(tm.sear_in_radius(bush.position, 5.0, struck) == 1, "burst %d hits the magic bush only" % (burst + 1))
		check(tm.sear_in_radius(bush.position, 5.0, struck) == 0, "once per burst")
	check(bush.is_burning() and not plain.is_burning(), "the third burst sets it alight")
	for i in range(25):
		tm.tick(0.1)
	check(tm.trees.size() == 1, "it burnt down")
	check(w.nav.is_cell_walkable(Vector2i(39, 40)), "the way is open")
	tm.free()
