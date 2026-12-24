extends TestBase

## Furtwacht (campaign I.4, 2026-12-23): every place of the mission is walkable, the river
## and the mountain leave exactly three ways over (two fords, the trail), the trail keeps
## out of sight of the armies, and the water runs in front of its rock all the way down.


func _world() -> Dictionary:
	var td: TerrainData = MapGenerator.create_terrain(WorldFurtwacht.MAP_ID, 1337)
	return {"td": td, "nav": NavGrid.new(td), "sites": WorldFurtwacht.sites(td)}


## Every cell reached on foot from `from` without entering a cell for which `wall` is true.
func _flood(w: Dictionary, from: Vector2i, wall: Callable) -> Dictionary:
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
				if seen.has(n) or not w.td.in_disc(n) or not nav.is_cell_walkable(n) or wall.call(n):
					continue
				if dx != 0 and dz != 0 and not (nav.is_cell_walkable(cell + Vector2i(dx, 0))
						and nav.is_cell_walkable(cell + Vector2i(0, dz))):
					continue
				seen[n] = true
				queue.append(n)
	return seen


## Closes the ways named in `ways` ("ford_1", "ford_2", "trail_mid").
func _shut(w: Dictionary, ways: Array) -> Callable:
	var spots: Array[Vector2] = []
	for key in ways:
		spots.append(Vector2(w.sites[key]))
	return func(n: Vector2i) -> bool:
		for s in spots:
			if absf(float(n.x) - s.x) < 12.0 and absf(float(n.y) - s.y) < 2.5:
				return true
		return false


func test_registered_as_a_mission_world_only() -> void:
	check(MapGenerator.mission_map_ids().has(WorldFurtwacht.MAP_ID), "listed as a mission world")
	check(not MapGenerator.map_ids().has(WorldFurtwacht.MAP_ID), "not offered in the skirmish menu")
	check(MapGenerator.map_size(WorldFurtwacht.MAP_ID) == MapGenerator.LARGE_SIZE, "doubled edge")
	check(MapGenerator.display_name(WorldFurtwacht.MAP_ID) == "Furtwacht", "display name")


func test_three_ways_over() -> void:
	var w: Dictionary = _world()
	for key in w.sites:
		check(w.td.in_disc(w.sites[key]), "%s lies on the disc" % key)
		if key != "pool":
			check(w.nav.is_cell_walkable(w.sites[key]), "%s is walkable" % key)
	check(w.td.cell_height(w.sites["pool"]) < TerrainData.SEA_LEVEL, "the pool holds water")
	var all: Array = ["ford_1", "ford_2", "trail_mid"]
	check(not _flood(w, w.sites["camp"], _shut(w, all)).has(w.sites["hall"]), "no fourth way over")
	for open in all:
		var others: Array = all.duplicate()
		others.erase(open)
		var seen: Dictionary = _flood(w, w.sites["camp"], _shut(w, others))
		check(seen.has(w.sites["hall"]) and seen.has(w.sites["left_base"]), "%s leads across" % open)
	check(_flood(w, w.sites["camp"], _shut(w, all)).has(w.sites["glade"]), "the glade is on this bank")


func test_the_trail_keeps_out_of_sight() -> void:
	var w: Dictionary = _world()
	var points: PackedVector2Array = WorldFurtwacht.trail_points(w.td)
	points.append(Vector2(w.sites["hall"]))
	for i in range(1, points.size()):
		for k in range(11):
			var p: Vector2 = points[i - 1].lerp(points[i], float(k) / 10.0)
			for post in ["post_1", "post_2"]:
				check(p.distance_to(Vector2(w.sites[post])) > 28.0, "28 m between the way and %s" % post)


func test_the_water_runs_in_front_of_the_rock() -> void:
	var w: Dictionary = _world()
	var profile: Array[Vector3] = WorldFurtwacht.WATER_PROFILE
	for i in range(1, profile.size()):
		check(profile[i].y <= profile[i - 1].y, "water runs downhill (point %d)" % i)
		for k in range(5):
			var p: Vector3 = profile[i - 1].lerp(profile[i], float(k) / 4.0)
			if p.x < profile[0].x + 0.5:
				continue   # it comes out from under the rock
			for side in [-0.5, 0.0, 0.5]:
				var at: Vector3 = WorldFurtwacht.water_point(w.td, p, side * p.z)
				check(w.td.get_height(at.x, at.z) < at.y + 0.02,
					"rock below the water at %.1f/%.1f (%.2f over %.2f)" % [p.x, side, w.td.get_height(at.x, at.z), at.y])
