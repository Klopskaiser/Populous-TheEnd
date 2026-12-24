extends TestBase

## Nebeltal (campaign I.3, 2026-12-23): every place of the mission is walkable, the hills
## leave exactly two ways into the valley, the patrol's trail passes the totem and keeps
## clear of the village ground, which is level enough for the huts.


func _world() -> Dictionary:
	var td: TerrainData = MapGenerator.create_terrain(WorldNebeltal.MAP_ID, 1337)
	return {"td": td, "nav": NavGrid.new(td), "sites": WorldNebeltal.sites(td)}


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
	check(MapGenerator.mission_map_ids().has(WorldNebeltal.MAP_ID), "listed as a mission world")
	check(not MapGenerator.map_ids().has(WorldNebeltal.MAP_ID), "not offered in the skirmish menu")
	check(MapGenerator.map_size(WorldNebeltal.MAP_ID) == MapGenerator.LARGE_SIZE, "doubled edge")
	check(MapGenerator.display_name(WorldNebeltal.MAP_ID) == "Nebeltal", "display name")


func test_named_places_and_the_trail() -> void:
	var w: Dictionary = _world()
	for key in w.sites:
		check(w.td.in_disc(w.sites[key]), "%s lies on the disc" % key)
		if key != "pond":
			check(w.nav.is_cell_walkable(w.sites[key]), "%s is walkable" % key)
			check(_path_len(w.nav, w.sites["entry"], w.sites[key]) >= 0.0, "a way from the entry to %s" % key)
	check(w.td.cell_height(w.sites["pond"]) < TerrainData.SEA_LEVEL, "the pond holds water")
	var total: float = 0.0
	var village: Vector2 = Vector2(w.sites["village"])
	for i in range(1, WorldNebeltal.TRAIL.size()):
		var a: Vector2i = w.sites[WorldNebeltal.TRAIL[i - 1]]
		var b: Vector2i = w.sites[WorldNebeltal.TRAIL[i]]
		var leg: float = _path_len(w.nav, a, b)
		check(leg < Vector2(a).distance_to(Vector2(b)) * 1.25, "no detour to %s (%.0f m)" % [WorldNebeltal.TRAIL[i], leg])
		total += leg
		for k in range(11):
			check(village.distance_to(Vector2(a).lerp(Vector2(b), float(k) / 10.0)) > WorldNebeltal.VILLAGE_R + 6.0,
				"the trail keeps clear of the village ground")
	check(total > 200.0 and total < 270.0, "the trail is long enough to be caught on (%.0f m)" % total)
	check(Vector2(w.sites["bend"]).distance_to(Vector2(w.sites["totem"])) < 18.0, "it passes the totem")


func test_two_ways_through_the_hills() -> void:
	var w: Dictionary = _world()
	var c: Vector2 = Vector2(w.td.size, w.td.size) * 0.5
	var shut: Callable = func(n: Vector2i) -> bool:
		var rel: Vector2 = Vector2(n) + Vector2(0.5, 0.5) - c
		if absf(rel.length() - WorldNebeltal.RING_R) > 4.0:
			return false
		return absf(rel.angle_to(WorldNebeltal.pass_dir())) * WorldNebeltal.RING_R < WorldNebeltal.PASS_HALF + 12.0 \
			or absf(rel.angle_to(WorldNebeltal.mouth_dir())) * WorldNebeltal.RING_R < WorldNebeltal.MOUTH_HALF + 12.0
	var seen: Dictionary = _flood(w, w.sites["village"], shut)
	check(seen.has(w.sites["totem"]) and seen.has(w.sites["rest_2"]), "the valley is one piece")
	for key in ["entry", "signal"]:
		check(not seen.has(w.sites[key]), "no way over the hills to %s" % key)


func test_room_for_the_village() -> void:
	var w: Dictionary = _world()
	var village: Vector2i = w.sites["village"]
	var plots: int = 0
	for z in range(-3, 4):
		for x in range(-3, 4):
			var ok: bool = true
			for dz in range(4):
				for dx in range(4):
					if not w.nav.is_cell_free_ground(village + Vector2i(x * 7 + dx, z * 7 + dz)):
						ok = false
			if ok:
				plots += 1
	check(plots >= 40, "level plots for many huts (%d of 49)" % plots)
