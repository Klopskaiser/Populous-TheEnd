extends TestBase

## Spanwelt (campaign I.2, 2026-12-22): every place of the mission is walkable and
## connected on foot, the pit is left over its three ramps only, both hills are climbed
## over their ramp, and the jump stone is reached through the gate alone.


func _world() -> Dictionary:
	var td: TerrainData = MapGenerator.create_terrain(WorldSpanwelt.MAP_ID, 1337)
	return {"td": td, "nav": NavGrid.new(td), "sites": WorldSpanwelt.sites(td)}


func _path_len(nav: NavGrid, a: Vector2i, b: Vector2i) -> float:
	var path: PackedVector3Array = nav.find_path(nav.cell_to_world(a), nav.cell_to_world(b))
	if path.is_empty():
		return -1.0
	var total: float = 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total


## Every cell reached on foot from `from` (eight neighbours, more generous than a unit's
## step) without entering a cell for which `wall` is true.
func _flood(w: Dictionary, from: Vector2i, wall: Callable) -> Dictionary:
	var td: TerrainData = w.td
	var nav: NavGrid = w.nav
	var seen: Dictionary = {from: true}
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var n: Vector2i = cell + Vector2i(dx, dz)
				if seen.has(n) or not td.in_disc(n) or not nav.is_cell_walkable(n) or wall.call(n):
					continue
				# Like the path search: no diagonal past a blocked corner.
				if dx != 0 and dz != 0 and not (nav.is_cell_walkable(cell + Vector2i(dx, 0))
						and nav.is_cell_walkable(cell + Vector2i(0, dz))):
					continue
				seen[n] = true
				queue.append(n)
	return seen


func test_registered_as_a_mission_world_only() -> void:
	check(MapGenerator.mission_map_ids().has(WorldSpanwelt.MAP_ID), "listed as a mission world")
	check(not MapGenerator.map_ids().has(WorldSpanwelt.MAP_ID), "not offered in the skirmish menu")
	check(MapGenerator.map_size(WorldSpanwelt.MAP_ID) == MapGenerator.LARGE_SIZE, "doubled edge")
	check(MapGenerator.display_name(WorldSpanwelt.MAP_ID) == "Spanwelt", "display name")
	check(WorldLook.for_map(WorldSpanwelt.MAP_ID).ground_tint_strength > 0.0, "dusty ground")
	check(WorldLook.for_map(WorldDornwildnis.MAP_ID).ground_tint_strength == 0.0,
		"the other worlds keep their colours")


func test_named_places_and_ways() -> void:
	var w: Dictionary = _world()
	for key in w.sites:
		check(w.td.in_disc(w.sites[key]), "%s lies on the disc" % key)
		check(w.nav.is_cell_walkable(w.sites[key]), "%s is walkable" % key)
	for key in w.sites:
		if key == "fire":
			continue
		check(_path_len(w.nav, w.sites["fire"], w.sites[key]) > 0.0, "a way from the fire to %s" % key)
	check(w.td.cell_height(w.sites["fire"]) > TerrainData.SEA_LEVEL + 0.3, "the pit floor is dry")
	var first: float = _path_len(w.nav, w.sites["fire"], w.sites["cage_1"])
	check(first > 12.0 and first < 24.0, "the first cage stands next to the fire (%.0f m)" % first)


func test_no_sea() -> void:
	var td: TerrainData = _world().td
	var lowest: float = INF
	for h in td.heights:
		lowest = minf(lowest, h)
	check(lowest > TerrainData.SEA_LEVEL, "no water anywhere (lowest %.2f)" % lowest)


func test_the_pit_is_left_over_the_ramps_only() -> void:
	var w: Dictionary = _world()
	var pit: Vector2 = Vector2(w.sites["fire"])
	var seen: Dictionary = _flood(w, w.sites["fire"], func(n: Vector2i) -> bool:
		var rel: Vector2 = Vector2(n) + Vector2(0.5, 0.5) - pit
		if rel.length() < WorldSpanwelt.RAMP_IN:
			return false
		for i in range(3):
			if absf(rel.angle_to(WorldSpanwelt.ramp_dir(i))) * rel.length() < 7.0:
				return true
		return false)
	for n in seen:
		if Vector2(n).distance_to(pit) > WorldSpanwelt.PIT_LEDGE_R + 1.5:
			check(false, "the pit wall leaks at %s" % n)
			return
	check(seen.size() > 1000, "the pit floor is one piece (%d cells)" % seen.size())


func test_the_stone_is_reached_through_the_gate_only() -> void:
	var w: Dictionary = _world()
	var stone: Vector2 = Vector2(w.sites["stone"])
	var seen: Dictionary = _flood(w, w.sites["fire"], func(n: Vector2i) -> bool:
		var rel: Vector2 = Vector2(n) + Vector2(0.5, 0.5) - stone
		return absf(rel.length() - WorldSpanwelt.RING_R) < 4.0 \
			and absf(rel.angle_to(WorldSpanwelt.gate_dir())) * WorldSpanwelt.RING_R \
				< WorldSpanwelt.GATE_HALF + 9.0)
	check(seen.has(w.sites["cage_4"]), "the fourth cage stands before the gate")
	check(seen.has(w.sites["catapult_2"]), "the second catapult stands before the gate")
	check(not seen.has(w.sites["stone"]), "no way to the stone but the gate")
	check(not seen.has(w.sites["stone_foot"]), "no way over the crags")


func test_the_hill_is_climbed_over_its_ramp() -> void:
	var w: Dictionary = _world()
	var hill: Vector2 = Vector2(w.td.size, w.td.size) * 0.5 + WorldSpanwelt.HILL
	var behind: Vector2i = Vector2i((hill - WorldSpanwelt.hill_dir() * 21.0).round())
	check(w.nav.is_cell_walkable(behind), "ground behind the hill")
	check(_path_len(w.nav, w.sites["cage_3"], behind) > 40.0, "no way straight down the edge")
