extends TestBase

## Phase 7i: skirmish map registry + the three new maps. Verifies variable
## terrain size, per-map anchors (walkable + mutually reachable), and the
## defining terrain features (central lake, mountain ridge with passes,
## hard-edged plateaus with a ramp).

const SEED: int = 1337


func test_variable_terrain_size() -> void:
	var small: TerrainData = TerrainData.new()
	check(small.size == TerrainData.SIZE and small.verts == TerrainData.SIZE + 1,
		"default TerrainData is the 128 map")
	var big: TerrainData = TerrainData.new(256)
	check(big.size == 256 and big.verts == 257, "256 map has 257 verts")
	check(big.heights.size() == 257 * 257, "heightmap resized for the big map")
	# Height access at the far edge of the big map must be in bounds.
	big.set_vertex_height(256, 256, 12.0)
	check_near(big.get_height(256.0, 256.0), 12.0, "far-corner height on the big map")


func test_registry_sizes_and_mask() -> void:
	check(MapGenerator.map_size("island") == MapGenerator.STANDARD_SIZE,
		"island is standard size")
	check(MapGenerator.map_size("plateau") == MapGenerator.STANDARD_SIZE,
		"plateau is standard size")
	check(MapGenerator.map_size("seenland") == MapGenerator.LARGE_SIZE,
		"seenland is twice as big")
	check(MapGenerator.map_size("bergpass") == MapGenerator.LARGE_SIZE,
		"bergpass is twice as big")
	# Phase 10j: JEDE Karte ist eine Scheibe, die Maske ist keine Kosmetik mehr.
	for map_id in MapGenerator.map_ids():
		check(MapGenerator.round_mask(map_id),
			"%s is a disc" % map_id)


## Every anchor sits on walkable ground and every base can reach every other.
func _check_anchors(map_id: String) -> void:
	var td: TerrainData = MapGenerator.create_terrain(map_id, SEED)
	var nav: NavGrid = NavGrid.new(td)
	var anchors: Array[Vector2i] = MapGenerator.spawn_anchors(td, map_id, 4)
	check(anchors.size() == 4, "%s: four anchors for four players" % map_id)
	for i in range(anchors.size()):
		check(nav.is_cell_walkable(anchors[i]),
			"%s: anchor %d is walkable" % [map_id, i])
	for i in range(1, anchors.size()):
		var path: PackedVector3Array = nav.find_path(
			nav.cell_to_world(anchors[0]), nav.cell_to_world(anchors[i]))
		check(not path.is_empty(),
			"%s: anchor 0 can reach anchor %d" % [map_id, i])


func test_island_anchors() -> void:
	_check_anchors("island")


func test_seenland() -> void:
	_check_anchors("seenland")
	var td: TerrainData = MapGenerator.create_terrain("seenland", SEED)
	var nav: NavGrid = NavGrid.new(td)
	var center: Vector2i = Vector2i(td.size / 2, td.size / 2)
	check(not nav.is_cell_walkable(center), "seenland has a lake in the middle")


func test_bergpass() -> void:
	_check_anchors("bergpass")
	var td: TerrainData = MapGenerator.create_terrain("bergpass", SEED)
	var nav: NavGrid = NavGrid.new(td)
	var mid: int = td.size / 2
	# A pass at x = size/2 is open.
	check(nav.is_cell_walkable(Vector2i(td.size / 2, mid)),
		"bergpass: the central pass is walkable")
	# Away from any pass (x = size/8), the ridge blocks a north-south crossing:
	# somewhere along that column there is an impassable cliff cell.
	var blocked: bool = false
	for z in range(mid - 30, mid + 31):
		if not nav.is_cell_walkable(Vector2i(td.size / 8, z)):
			blocked = true
			break
	check(blocked, "bergpass: the ridge between passes blocks a crossing")


## The volcano cone must index the heightmap by the INSTANCE width (td.verts),
## not the class default — on a 256 map the wrong stride raised no mountain.
func test_volcano_cone_on_large_map() -> void:
	var td: TerrainData = TerrainData.new(256)
	for i in range(td.heights.size()):
		td.heights[i] = 6.0
	var center: Vector2 = Vector2(150.0, 150.0)
	var plan: Dictionary = VolcanoSpell.cone_targets(td, center)
	var indices: PackedInt32Array = plan.indices
	check(not indices.is_empty(), "cone raised vertices on the 256 map")
	var max_off: float = 0.0
	var raised: bool = false
	for k in range(indices.size()):
		var idx: int = indices[k]
		var vx: int = idx % td.verts
		var vz: int = idx / td.verts
		max_off = maxf(max_off, Vector2(float(vx), float(vz)).distance_to(center))
		if plan.targets[k] > 6.0:
			raised = true
	check(max_off <= VolcanoSpell.RADIUS + 1.0,
		"all raised vertices sit within the cone radius around the target")
	check(raised, "the cone lifts terrain above the base height")


## Panicking units flee via a direct (A*-less) hop; the hop must stop before a
## cliff so they never clip up hard edges (phase 7i fix).
func test_panic_hop_stops_before_cliff() -> void:
	var td: TerrainData = TerrainData.new()
	for vz in range(td.verts):
		for vx in range(td.verts):
			td.heights[vz * td.verts + vx] = 5.0 if vx <= 67 else 30.0  # cliff at x=68
	var nav: NavGrid = NavGrid.new(td)
	var u: Unit = Unit.new()
	u.terrain_data = td
	u.nav_grid = nav
	u.position = Vector3(64.0, 5.0, 64.0)
	u._sync_soa_pos()
	var reach: Vector3 = u._walkable_reach(Vector2(1.0, 0.0), 8.0)   # march toward the cliff
	check(reach.x > 64.0, "the unit still flees outward on walkable ground")
	check(reach.x < 68.0, "the flee hop stops before the cliff edge")
	check(nav.is_cell_walkable(nav.world_to_cell(reach)),
		"the flee target sits on walkable ground")
	u.free()


func test_plateau() -> void:
	_check_anchors("plateau")
	var td: TerrainData = MapGenerator.create_terrain("plateau", SEED)
	# The plateau tops are strongly raised above the flat surroundings.
	# Probe what the game actually uses, not a copy of the anchor formula.
	var corner: Vector2i = MapGenerator.spawn_anchors(td, "plateau", 4)[0]
	check(td.cell_height(corner) > MapGenerator.LAND + MapGenerator.PLATEAU_HEIGHT - 2.0,
		"plateau top is raised")
	check(td.cell_height(Vector2i(td.size / 2, td.size / 2)) < MapGenerator.LAND + 2.0,
		"the map centre stays flat/low")


func test_registry_new_maps() -> void:
	check(MapGenerator.map_size(MapGenerator.ISLAND_LARGE) == MapGenerator.LARGE_SIZE,
		"the large island is twice as big")
	check(MapGenerator.map_size("flusstal") == MapGenerator.LARGE_SIZE, "flusstal is twice as big")
	check(MapGenerator.map_size("kontinent") == MapGenerator.HUGE_SIZE,
		"kontinent is three times as big")
	check(MapGenerator.HUGE_SIZE % Terrain.CHUNK == 0, "the 3x edge is chunk-aligned")
	for map_id in [MapGenerator.ISLAND_LARGE, "flusstal", "kontinent"]:
		check(map_id in MapGenerator.map_ids(), "%s is in the skirmish list" % map_id)


func test_island_large_anchors() -> void:
	_check_anchors(MapGenerator.ISLAND_LARGE)


func test_flusstal() -> void:
	_check_anchors("flusstal")
	var td: TerrainData = MapGenerator.create_terrain("flusstal", SEED)
	var nav: NavGrid = NavGrid.new(td)
	var s: int = td.size
	var x_river: int = s * 3 / 8   # between two fords
	var z_river: int = int(round(MapGenerator._river_z(s, float(x_river))))
	check(not nav.is_cell_walkable(Vector2i(x_river, z_river)), "flusstal: the river is water")
	var z_ford: int = int(round(MapGenerator._river_z(s, float(s / 2))))
	check(nav.is_cell_walkable(Vector2i(s / 2, z_ford)), "flusstal: the middle ford is dry")
	# With three tribes both AIs start on the north bank, nearer to each other than to
	# the player (the anti-gang-up layout).
	var a: Array[Vector2i] = MapGenerator.spawn_anchors(td, "flusstal", 3)
	check(Vector2(a[1]).distance_to(Vector2(a[2])) < Vector2(a[0]).distance_to(Vector2(a[1])),
		"flusstal: the two AIs are each other's nearest neighbours")


func test_kontinent() -> void:
	_check_anchors("kontinent")
	var td: TerrainData = MapGenerator.create_terrain("kontinent", SEED)
	var nav: NavGrid = NavGrid.new(td)
	var s: int = td.size
	var c: Vector2 = Vector2(float(s), float(s)) * 0.5
	check(not nav.is_cell_walkable(Vector2i(s / 2, s / 2)), "kontinent: lake in the middle")
	for a in MapGenerator.CONT_RIDGE_ANGLES:
		var dir: Vector2 = Vector2(cos(a), sin(a))
		var mid: Vector2 = c + dir * float(s) * 0.265      # between the two passes
		check(not nav.is_cell_walkable(Vector2i(mid.round())),
			"kontinent: ridge at %.0f deg blocks between the passes" % rad_to_deg(a))
		for pf in MapGenerator.CONT_PASSES_F:
			var p: Vector2 = c + dir * float(s) * pf
			check(nav.is_cell_walkable(Vector2i(p.round())),
				"kontinent: pass at %.2f on the %.0f deg ridge is open" % [pf, rad_to_deg(a)])
	# Neighbouring AIs are nearer to each other than the player is to any AI.
	var an: Array[Vector2i] = MapGenerator.spawn_anchors(td, "kontinent", 4)
	var ai_ai: float = Vector2(an[1]).distance_to(Vector2(an[2]))
	for i in range(1, 4):
		check(Vector2(an[0]).distance_to(Vector2(an[i])) > ai_ai,
			"kontinent: AI %d is farther from the player than its AI neighbour" % i)
