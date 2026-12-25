extends TestBase

## Dornenwelt (campaign I.5, 2026-12-24): every place is walkable and level where something is
## built, no way out of the landing without clearing thorns, none into the ring without a fire
## ram, and no spot of the ring that a ram's breach would not open.


func _world(planted: bool = true) -> Dictionary:
	var td: TerrainData = MapGenerator.create_terrain(WorldDornenwelt.MAP_ID, 1337)
	var nav: NavGrid = NavGrid.new(td)
	var trees: TreeManager = TreeManager.new()
	trees.setup(td, nav)
	var w: Dictionary = {"td": td, "nav": nav, "trees": trees, "sites": WorldDornenwelt.sites(td)}
	if planted:
		w["bushes"] = WorldDornenwelt.plant(td, nav, trees)
	return w


func _free_world(w: Dictionary) -> void:
	w.trees.free()


## Every cell reached on foot from `from`. `through`: kinds of bushes that count as cleared.
func _flood(w: Dictionary, from: Vector2i, through: Array = []) -> Dictionary:
	var td: TerrainData = w.td
	var nav: NavGrid = w.nav
	var opened: Dictionary = {}
	for tree: TreeResource in w.trees.trees:
		if tree.type in through:
			var c: Vector2i = w.trees.tree_cell(tree)
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					opened[c + Vector2i(dx, dz)] = true
	for tree: TreeResource in w.trees.trees:
		if not tree.type in through and tree.is_thorn():
			var c: Vector2i = w.trees.tree_cell(tree)
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					opened.erase(c + Vector2i(dx, dz))
	var seen: Dictionary = {from: true}
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var n: Vector2i = cell + Vector2i(dx, dz)
				if seen.has(n) or not td.in_disc(n):
					continue
				if not (nav.is_cell_walkable(n) or (opened.has(n) and td.is_walkable(n))):
					continue
				seen[n] = true   # diagonals past a corner too: more generous than any unit
				queue.append(n)
	return seen


func test_registered_as_a_mission_world_only() -> void:
	check(MapGenerator.mission_map_ids().has(WorldDornenwelt.MAP_ID), "listed as a mission world")
	check(not MapGenerator.map_ids().has(WorldDornenwelt.MAP_ID), "not offered in the skirmish menu")
	check(MapGenerator.map_size(WorldDornenwelt.MAP_ID) == MapGenerator.LARGE_SIZE, "doubled edge")
	check(MapGenerator.display_name(WorldDornenwelt.MAP_ID) == "Dornenwelt", "display name")
	check(MissionCatalog.ids().has(MissionCatalog.WOLF_5) and MissionCatalog.map_id(MissionCatalog.WOLF_5) == WorldDornenwelt.MAP_ID,
		"mission 5 is offered and plays here")


func test_places_and_building_ground() -> void:
	var w: Dictionary = _world()
	for key in w.sites:
		check(w.td.in_disc(w.sites[key]), "%s lies on the disc" % key)
		check(w.nav.is_cell_walkable(w.sites[key]), "%s is walkable" % key)
	# Room for the buildings of the camp: [site, cells to each side of its middle].
	var plots: Dictionary = {"hut_1": 3, "hut_2": 3, "hut_3": 3, "hut_4": 3, "hut_5": 3, "barracks": 4,
		"temple": 5, "tower_south": 2, "tower_west": 2, "forester": 3, "circle": 2, "muster": 8}
	for key in plots:
		var r: int = plots[key]
		var lo: float = INF
		var hi: float = -INF
		var free: bool = true
		for z in range(-r, r + 1):
			for x in range(-r, r + 1):
				var c: Vector2i = w.sites[key] + Vector2i(x, z)
				free = free and w.nav.is_cell_free_ground(c)
				lo = minf(lo, w.td.cell_height(c))
				hi = maxf(hi, w.td.cell_height(c))
		check(free, "free ground at %s" % key)
		check(hi - lo < 0.8, "%s is level (%.2f m)" % [key, hi - lo])
		for other in plots:
			if other > key:
				var gap: Vector2i = (w.sites[key] - w.sites[other]).abs()
				check(maxi(gap.x, gap.y) > r + int(plots[other]), "%s and %s do not overlap" % [key, other])
	var yard: int = 0
	for c in _flood(w, w.sites["yard"]):
		if Vector2(c).distance_to(Vector2(w.sites["yard"])) < WorldDornenwelt.YARD_R:
			yard += 1
	check(yard > 780, "building ground at the foot of the hill (%d cells)" % yard)
	check(w.td.cell_height(w.sites["hill"]) > w.td.cell_height(w.sites["yard"]) + 7.0, "the hill is a lookout")
	check(_flood(w, w.sites["yard"]).has(w.sites["hill"]), "and climbed from the building ground")
	for i in range(1, 4):
		check(w.td.cell_height(w.sites["pit_%d" % i]) < w.td.cell_height(w.sites["field"]) - 1.8, "pit %d is dug" % i)
	_free_world(w)


## The rule of the mission: no clearing, no way; no ram, no way into the ring.
func test_the_thorns_close_the_ways() -> void:
	var w: Dictionary = _world()
	var landing: Dictionary = _flood(w, w.sites["landing"])
	check(landing.size() < 180, "the landing is a small closed clearing (%d cells)" % landing.size())
	for key in ["hill", "yard", "ruins", "ring_south", "field"]:
		check(not landing.has(w.sites[key]), "no way from the landing to %s" % key)
	check(not _flood(w, w.sites["yard"]).has(w.sites["ruins"]), "none from the hill to the village")
	check(not _flood(w, w.sites["yard"]).has(w.sites["ring_south"]), "none from the hill to the ring")
	var cut: Dictionary = _flood(w, w.sites["landing"], [TreeResource.TreeType.THORN])
	for key in ["hill", "yard", "ruins", "ring_south"]:
		check(cut.has(w.sites[key]), "clearing thorns leads to %s" % key)
	check(not cut.has(w.sites["field"]), "but never into the ring")
	var burnt: Dictionary = _flood(w, w.sites["ring_south"], [TreeResource.TreeType.MAGIC_THORN])
	check(burnt.has(w.sites["field"]), "the ram's fire does")
	for key in WorldDornenwelt.CAMP_SITES:
		check(_flood(w, w.sites["field"]).has(w.sites[key]), "%s is reached inside the ring" % key)
	_free_world(w)


## A breach of FIRERAM_THORN_CLEAR_RADIUS around a bush in the middle of the ring goes all the
## way through, wherever the player chooses it.
func test_every_breach_goes_through() -> void:
	var w: Dictionary = _world()
	var centre: Vector2 = Vector2(w.td.size, w.td.size) * 0.5 + WorldDornenwelt.RING
	for i in range(16):
		var dir: Vector2 = Vector2.from_angle(TAU * float(i) / 16.0)
		var r: float = WorldDornenwelt.ring_radius(dir.angle())
		var middle: Vector2 = centre + dir * r
		var clicked: TreeResource = null
		var best: float = INF
		for tree: TreeResource in w.trees.thorns_near(w.nav.cell_to_world(Vector2i(middle)), 4.0, Vector3.ZERO):
			var dist: float = Vector2(tree.position.x, tree.position.z).distance_to(middle)
			if tree.type == TreeResource.TreeType.MAGIC_THORN and dist < best:
				best = dist
				clicked = tree
		check(clicked != null, "a bush to click at %d/16" % i)
		if clicked == null:
			continue
		for tree: TreeResource in w.trees.thorns_near(clicked.position, Balance.FIRERAM_THORN_CLEAR_RADIUS, Vector3.ZERO):
			w.trees._remove_tree(tree)
		var path: PackedVector3Array = w.nav.find_path(
			w.nav.cell_to_world(Vector2i(centre + dir * (r + 6.5))), w.nav.cell_to_world(Vector2i(centre + dir * (r - 6.5))))
		var length: float = 0.0
		for k in range(1, path.size()):
			length += path[k - 1].distance_to(path[k])
		check(path.size() > 0 and length < 30.0, "the breach at %d/16 is open (%.0f m)" % [i, length])
	_free_world(w)


func test_the_number_of_bushes() -> void:
	var w: Dictionary = _world()
	print("    Buesche: %s" % [w.bushes])
	check(w.bushes["thorn"] > 900 and w.bushes["thorn"] < 2400, "%d thorn bushes" % w.bushes["thorn"])
	check(w.bushes["magic"] > 300 and w.bushes["magic"] < 560, "%d magic bushes" % w.bushes["magic"])
	_free_world(w)
