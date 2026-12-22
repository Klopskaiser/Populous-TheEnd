extends TestBase

## Ferns, thorn thickets and mushrooms of the skirmish maps (MapFlora, 2026-12-22).

const SEED: int = 7


func _plant(map_id: String, tribes: int) -> Dictionary:
	var td: TerrainData = MapGenerator.create_terrain(map_id, SEED)
	var nav: NavGrid = NavGrid.new(td)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var anchors: Array[Vector2i] = MapGenerator.spawn_anchors(td, map_id, tribes)
	return {"td": td, "nav": nav, "tm": tm, "anchors": anchors,
		"got": MapFlora.plant(map_id, tm, anchors, SEED)}


## Every map gets what its plan says, on ground that suits it, clear of the bases - and
## no thicket cuts a base off.
func test_every_map_follows_its_plan() -> void:
	for map_id in MapGenerator.map_ids():
		check(MapFlora.PLANS.has(map_id), "%s has a plan" % map_id)
		var w: Dictionary = _plant(map_id, 4)
		var what: Dictionary = MapFlora.plan(map_id)
		check(w.got.x == int(what["ferns"]), "%s: all ferns find a place (%d)" % [map_id, w.got.x])
		check(w.got.y >= int(what["thickets"]) * MapFlora.THICKET_MIN,
			"%s: all thickets find a place (%d bushes)" % [map_id, w.got.y])
		var bad_ground: int = 0
		var in_base: int = 0
		for tree: TreeResource in w.tm.trees:
			var c: Vector2i = w.tm.tree_cell(tree)
			if not tree.on_home:
				bad_ground += 1
			if MapFlora._near_any(c, w.anchors, MapFlora.FERN_BASE_CLEAR - MapFlora.FERN_GROUP_RADIUS):
				in_base += 1
		check(bad_ground == 0, "%s: nothing on the wrong ground (%d)" % [map_id, bad_ground])
		check(in_base == 0, "%s: the bases are clear (%d)" % [map_id, in_base])
		if map_id != "inselreich":
			for a: Vector2i in w.anchors:
				check(w.nav.same_island(w.nav.cell_to_world(w.anchors[0]), w.nav.cell_to_world(a)),
					"%s: base %s is still reached" % [map_id, a])
		w.tm.free()


## User request 2026-12-22: ferns grow on rock too, from the start and as sprouts.
func test_ferns_grow_on_rock() -> void:
	var w: Dictionary = _plant("rampen", 4)
	var on_rock: int = 0
	var platforms: Dictionary = {}
	for tree: TreeResource in w.tm.trees:
		var c: Vector2i = w.tm.tree_cell(tree)
		if w.td.cell_height(c) >= TerrainData.GRASS_MAX:
			on_rock += 1
			check(tree.growth_rate() > 0.0, "it grows there")
		for i in range(4):
			if Vector2(c - w.anchors[i]).length() < 50.0:
				platforms[i] = true
	check(on_rock > 100, "ferns in the rock of Vier Rampen (%d)" % on_rock)
	check(platforms.size() == 4, "every platform has some (%d)" % platforms.size())
	var before: int = w.tm.fern_count()
	for i in range(240):
		w.tm.tick(5.0)
	check(w.tm.fern_count() > before, "and they spread (%d -> %d)" % [before, w.tm.fern_count()])
	w.tm.free()


func test_same_seed_same_flora() -> void:
	var a: Dictionary = _plant("island_large", 3)
	var b: Dictionary = _plant("island_large", 3)
	var same: bool = a.tm.trees.size() == b.tm.trees.size()
	for i in range(mini(a.tm.trees.size(), b.tm.trees.size())):
		if a.tm.trees[i].position != b.tm.trees[i].position or a.tm.trees[i].growth != b.tm.trees[i].growth:
			same = false
	check(same, "the match seed decides")
	a.tm.free()
	b.tm.free()


func test_mushrooms_are_few_and_keep_to_their_zones() -> void:
	for map_id in MapGenerator.map_ids():
		var td: TerrainData = MapGenerator.create_terrain(map_id, SEED)
		var look: WorldLook = WorldLook.for_map(map_id)
		var list: Array[Array] = GroundDecor.mushroom_list(td, SEED, look.mushroom_density, look.mushroom_zones)
		var disc: float = PI * pow(float(td.size) * 0.5, 2.0)
		check(float(list.size()) < disc * 0.001, "%s: fewer is more (%d groups)" % [map_id, list.size()])
		if look.mushroom_density <= 0.0:
			check(list.is_empty(), "%s has none" % map_id)
	check(WorldLook.for_map(WorldDornwildnis.MAP_ID).mushroom_zones == "", "the campaign world stays as it was")
