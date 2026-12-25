extends TestBase

## Kahle Höhe (campaign I.6, 2026-12-24): one ramp into the fortress, one way down the scarp,
## one cleft to the totem; the harpy's march is as long as the plan counts on; room to build
## and to plant in the hollow; trees in two places only. And the mission that puts the
## fortress and the landing on it.

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")


func _world() -> Dictionary:
	var td: TerrainData = MapGenerator.create_terrain(WorldKahleHoehe.MAP_ID, 1337)
	return {"td": td, "nav": NavGrid.new(td), "sites": WorldKahleHoehe.sites(td)}


## Every cell reached on foot from `from`, with the cells of `closed` shut.
func _flood(w: Dictionary, from: Vector2i, closed: Rect2i = Rect2i()) -> Dictionary:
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
				if seen.has(n) or closed.has_point(n) or not nav.is_cell_walkable(n):
					continue
				seen[n] = true   # diagonals past a corner too: more generous than any unit
				queue.append(n)
	return seen


func _way(w: Dictionary, from: String, to: String) -> float:
	var path: PackedVector3Array = w.nav.find_path(
		w.nav.cell_to_world(w.sites[from]), w.nav.cell_to_world(w.sites[to]))
	var length: float = 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length


func test_registered_as_a_mission_world() -> void:
	check(MapGenerator.mission_map_ids().has(WorldKahleHoehe.MAP_ID), "listed as a mission world")
	check(not MapGenerator.map_ids().has(WorldKahleHoehe.MAP_ID), "not offered in the skirmish menu")
	check(MapGenerator.map_size(WorldKahleHoehe.MAP_ID) == MapGenerator.HUGE_SIZE, "as large as the large skirmish maps")
	check(MapGenerator.display_name(WorldKahleHoehe.MAP_ID) == "Kahle Höhe", "display name")
	check(MissionCatalog.ids().has(MissionCatalog.WOLF_6) and MissionCatalog.map_id(MissionCatalog.WOLF_6) == WorldKahleHoehe.MAP_ID,
		"the campaign menu offers mission 6 on it")
	check(MissionCatalog.weather(MissionCatalog.WOLF_6) == &"rain", "in the rain")


func test_the_ways() -> void:
	var w: Dictionary = _world()
	var all: Dictionary = _flood(w, w.sites["landing"])
	for key in w.sites:
		check(w.td.in_disc(w.sites[key]) and all.has(w.sites[key]), "%s is reached from the landing" % key)
	var c: Vector2i = Vector2i(216, 216)
	# Shut the ramp, the second bend of the serpentines, the cleft: nothing gets past.
	var fort: Vector2i = c + Vector2i(WorldKahleHoehe.FORT)
	check(not _flood(w, w.sites["landing"], Rect2i(fort + Vector2i(-61, -10), Vector2i(3, 21))).has(w.sites["fort"]),
		"the ramp is the only way into the fortress")
	var high: Dictionary = _flood(w, w.sites["landing"], Rect2i(c + Vector2i(62, 27), Vector2i(74, 3)))
	check(not high.has(w.sites["hollow"]) and not high.has(w.sites["totem"]) and not high.has(w.sites["clump"]),
		"the serpentines are the only way down")
	check(not _flood(w, w.sites["hollow"], Rect2i(w.sites["cleft"] + Vector2i(-2, -13), Vector2i(4, 26))).has(w.sites["totem"]),
		"the cleft is the only way to the totem")
	# What the timetable of the mission counts on (docs/kampagne/10): the harpy's march, the wagon.
	var march: float = _way(w, "gate", "hollow")
	check(march > 440.0 and march < 490.0, "the harpy marches %.0f m" % march)
	var bends: float = _way(w, "trail_top", "trail_foot")
	check(bends > 170.0 and bends < 220.0, "the serpentines are %.0f m long" % bends)
	var road: float = 0.0
	for i in range(1, WorldKahleHoehe.ROAD.size()):
		road += WorldKahleHoehe.ROAD[i - 1].distance_to(WorldKahleHoehe.ROAD[i])
		var from: Vector2 = Vector2(w.sites["road_%d" % i])
		var to: Vector2 = Vector2(w.sites["road_%d" % (i + 1)])
		for k in range(21):
			check(w.nav.is_cell_vehicle_walkable(Vector2i(from.lerp(to, k / 20.0))), "the road carries a wagon (%d, %d)" % [i, k])
	check(road > 245.0 and road < 265.0, "the road is %.0f m long" % road)
	check(absf(Vector2(w.sites["landing"] - w.sites["wagon"]).length() - 20.0) < 1.0, "the wagon stands 20 m ahead")
	for pair in [["gate", "camp"], ["camp", "trail_top"], ["trail_top", "trail_foot"], ["trail_foot", "gap_east"],
			["trail_foot", "gap_west"], ["gap_west", "hollow"], ["gap_east", "hollow"]]:
		check(w.nav.find_vehicle_path(w.nav.cell_to_world(w.sites[pair[0]]), w.nav.cell_to_world(w.sites[pair[1]])).size() > 0,
			"catapults get from %s to %s" % pair)


func test_room_in_the_hollow() -> void:
	var w: Dictionary = _world()
	var hollow: Vector2i = w.sites["hollow"]
	var lo: float = INF
	var hi: float = -INF
	var free: int = 0
	var r: int = int(WorldKahleHoehe.HOLLOW_R) - 3
	for z in range(-r, r + 1):
		for x in range(-r, r + 1):
			if Vector2(x, z).length() > r:
				continue
			var cell: Vector2i = hollow + Vector2i(x, z)
			free += 1 if w.nav.is_cell_free_ground(cell) else 0
			lo = minf(lo, w.td.cell_height(cell))
			hi = maxf(hi, w.td.cell_height(cell))
	check(free > 2700 and hi - lo < 0.8, "a wide level hollow (%d cells, %.2f m)" % [free, hi - lo])
	for key in ["forester_1", "forester_2"]:
		var grass: int = 0
		for cell in Forester._ring(w.sites[key], Forester.PLANT_RADIUS) + Forester._ring(w.sites[key], 4) + Forester._ring(w.sites[key], 3):
			grass += 1 if w.td.is_grass(cell) and w.nav.is_cell_free_ground(cell) else 0
		check(grass == 96, "ground to plant all around %s (%d of 96)" % [key, grass])


## The mission: the fortress stands, the people land on the road, trees in two places.
func test_the_mission() -> void:
	var td: TerrainData = MapGenerator.create_terrain(WorldKahleHoehe.MAP_ID, 1337)
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1)]
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	tm.spawn_trees(120, 1337)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	var gs: Node = GameStateScript.new()
	gs.tribes = tribes
	gs.start_win_tracking()
	var m: MissionWolf6 = MissionWolf6.new()
	m.brought = {"followers": 30, "warriors": 26}
	var d: MissionDirector = MissionDirector.new()
	d.setup(m, td, nav, tribes, um, bm, tc, gs, tm)
	check(d.build() == m.sites["landing"], "the camera starts at the landing")
	d.start()

	var kinds: Dictionary = {}
	for u in tribes[0].units:
		var kind: String = u.get_script().get_global_name()
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		check(Vector2(nav.world_to_cell(u.position) - m.sites["landing"]).length() < 12.0, "%s lands on the road" % kind)
	check(kinds == {"Shaman": 1, "Warrior": 26, "Brave": 10}, "26 warriors come with ten braves (%s)" % [kinds])
	var centre: Vector2 = Vector2(td.size, td.size) * 0.5
	var towers: int = 0
	var inside: int = 0
	for b in tribes[1].buildings:
		towers += 1 if b is ReinforcedWatchtower else 0
		inside += 1 if (Vector2(b.cell) - centre).distance_to(WorldKahleHoehe.FORT) < WorldKahleHoehe.FORT_R else 0
	var totems: Array = tribes[1].buildings.filter(func(b: Building) -> bool: return b is Totem)
	check(totems.size() == 1 and (totems[0].cell + Vector2i.ONE) == m.sites["totem"], "the totem stands in its place")
	check(tribes[1].buildings.size() == 15 and inside == 14 and towers == 4,
		"14 buildings in the fortress, 4 of them towers (%d, %d, %d)" % [tribes[1].buildings.size(), inside, towers])
	nav.refresh_islands()
	check(nav.find_path(nav.cell_to_world(m.sites["gate"]), nav.cell_to_world(m.sites["wood"])).size() > 0,
		"the buildings leave a way through the fortress")
	check(tc.can_place_at(m.sites["forester_1"], Balance.FORESTER_FOOTPRINT) \
		and tc.can_place_at(m.sites["forester_2"], Balance.FORESTER_FOOTPRINT), "both foresters find their place")

	check(m.trees == {"wood": WorldKahleHoehe.WOOD_TREES, "clump": WorldKahleHoehe.CLUMP_TREES}, "trees: %s" % [m.trees])
	check(tm.trees.size() == WorldKahleHoehe.WOOD_TREES + WorldKahleHoehe.CLUMP_TREES, "and none anywhere else")
	for i in range(200):
		tm._reproduce()
	check(tm.trees.size() == WorldKahleHoehe.WOOD_TREES + WorldKahleHoehe.CLUMP_TREES, "nor do new ones sprout")
	check(tm.can_plant_at(m.sites["forester_1"] + Vector2i(4, 4), Forester.PLANT_SPACING), "a forester still plants")
	d.free()
	gs.free()
	tc.free()
	bm.free()
	um.free()
	wpm.free()
	tm.free()
