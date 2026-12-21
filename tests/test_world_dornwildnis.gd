extends TestBase

## Dornwildnis (campaign I.1, 2026-12-20): the mission world must be passable the way
## the mission needs it - the den, both passes, the lumber camp, the village terrace over
## both ramps and the totem are connected on foot, and the ridge is closed everywhere else.


func _world() -> Dictionary:
	var td: TerrainData = MapGenerator.create_terrain(WorldDornwildnis.MAP_ID, 1337)
	return {"td": td, "nav": NavGrid.new(td), "sites": WorldDornwildnis.sites(td)}


func _path_len(nav: NavGrid, a: Vector2i, b: Vector2i) -> float:
	var path: PackedVector3Array = nav.find_path(nav.cell_to_world(a), nav.cell_to_world(b))
	if path.is_empty():
		return -1.0
	var total: float = 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total


func test_registered_as_a_mission_world_only() -> void:
	check(MapGenerator.mission_map_ids().has(WorldDornwildnis.MAP_ID), "listed as a mission world")
	check(not MapGenerator.map_ids().has(WorldDornwildnis.MAP_ID), "not offered in the skirmish menu")
	check(MapGenerator.map_size(WorldDornwildnis.MAP_ID) == MapGenerator.LARGE_SIZE, "doubled edge")
	check(MapGenerator.display_name(WorldDornwildnis.MAP_ID) == "Dornwildnis", "display name")


func test_named_places_are_walkable_and_inside_the_disc() -> void:
	var w: Dictionary = _world()
	var td: TerrainData = w.td
	var nav: NavGrid = w.nav
	for key in w.sites:
		var cell: Vector2i = w.sites[key]
		check(td.in_disc(cell), "%s lies on the disc" % key)
		if key == "pond":
			check(not nav.is_cell_walkable(cell), "the pond is water")
		else:
			check(nav.is_cell_walkable(cell), "%s is walkable" % key)


func test_the_way_through_the_world() -> void:
	var w: Dictionary = _world()
	var nav: NavGrid = w.nav
	var s: Dictionary = w.sites
	var legs: Array = [
		["den", "road_south"], ["road_south", "road_north"], ["road_north", "camp"],
		["camp", "gate_foot"], ["gate_foot", "gate_top"], ["gate_top", "village"],
		["den", "trail_south"], ["trail_south", "trail_north"], ["trail_north", "back_foot"],
		["back_foot", "back_top"], ["back_top", "village"], ["village", "totem"],
	]
	for leg in legs:
		var length: float = _path_len(nav, s[leg[0]], s[leg[1]])
		check(length > 0.0, "a way from %s to %s" % leg)
	# Through a pass the way is short; a detour around the ridge does not exist.
	# (The pass ends lie PASS_END to each side of the ridge line.)
	var straight: float = 2.0 * WorldDornwildnis.PASS_END + 12.0
	var through: float = _path_len(nav, s["road_south"], s["road_north"])
	check(through > 0.0 and through < straight, "the Holzweg leads straight through (%.0f m)" % through)
	var trail: float = _path_len(nav, s["trail_south"], s["trail_north"])
	check(trail > 0.0 and trail < straight, "the Wildwechsel leads straight through (%.0f m)" % trail)


## Flood fill from the den with both passes walled up: nothing beyond the ridge may be
## reached. Eight neighbours - more generous than a unit's real step, so a pass that this
## misses does not exist. (Single level cells on the crest itself do exist where the crest
## runs along the grid; nobody gets up there.)
func test_the_ridge_is_closed_between_the_passes() -> void:
	var w: Dictionary = _world()
	var td: TerrainData = w.td
	var nav: NavGrid = w.nav
	var c: Vector2 = Vector2(float(td.size), float(td.size)) * 0.5
	var seen: Dictionary = {}
	var queue: Array[Vector2i] = [w.sites["den"]]
	seen[w.sites["den"]] = true
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var n: Vector2i = cell + Vector2i(dx, dz)
				if seen.has(n) or not td.in_disc(n) or not nav.is_cell_walkable(n):
					continue
				var rel: Vector2 = Vector2(n) + Vector2(0.5, 0.5) - c
				var u: float = rel.dot(WorldDornwildnis.ALONG)
				var off: float = absf(rel.dot(WorldDornwildnis.SW) - WorldDornwildnis.ridge_offset(u))
				if off < WorldDornwildnis.RIDGE_HALF:
					continue   # the passes are walled up, the crest is not ground
				seen[n] = true
				queue.append(n)
	check(seen.size() > 2000, "the south-west is one connected forest (%d cells)" % seen.size())
	for key in ["road_south", "trail_south"]:
		check(seen.has(w.sites[key]), "%s is reached from the den" % key)
	for key in ["road_north", "trail_north", "camp", "village", "totem", "back_foot", "gate_foot"]:
		check(not seen.has(w.sites[key]), "%s lies behind the ridge" % key)


func test_the_village_terrace_is_reached_over_the_ramps_only() -> void:
	var w: Dictionary = _world()
	var nav: NavGrid = w.nav
	var village: Vector2 = Vector2(w.sites["village"])
	var reach: float = WorldDornwildnis.VILLAGE_R + 12.0
	# Straight out it would be `reach` metres; over a ramp and around the wall far more.
	for dir in [WorldDornwildnis.ALONG, -WorldDornwildnis.SW]:
		var outside: Vector2i = Vector2i((village + dir * reach).round())
		check(nav.is_cell_walkable(outside), "ground below the terrace wall")
		var length: float = _path_len(nav, w.sites["village"], outside)
		check(length > reach * 1.6, "no way straight down the wall (%.0f m for %.0f)" % [length, reach])
