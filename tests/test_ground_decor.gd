extends TestBase

## Headless tests for the ground decoration (GroundDecor, 2026-12-11): the placement
## is a pure function of terrain and seed (no RNG stream), grass tufts only stand on
## walkable grass well above the sand, stones never lie under water or under a
## building footprint.


func _flat_terrain(h: float) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _tuft_count(td: TerrainData, p_seed: int) -> int:
	var total: int = 0
	@warning_ignore("integer_division")
	var chunks: int = (td.size + GroundDecor.CHUNK - 1) / GroundDecor.CHUNK
	for cz in range(chunks):
		for cx in range(chunks):
			@warning_ignore("integer_division")
			total += GroundDecor.grass_buffer(td, Vector2i(cx, cz), p_seed).size() / 16
	return total


func test_hash_is_deterministic_and_in_range() -> void:
	var lo: float = 1.0
	var hi: float = 0.0
	var sum: float = 0.0
	for i in range(2000):
		var v: float = GroundDecor.hash01(i, -i * 3 + 7, 42)
		lo = minf(lo, v)
		hi = maxf(hi, v)
		sum += v
	check(lo >= 0.0 and hi < 1.0, "hash01 stays in [0, 1)")
	check(absf(sum / 2000.0 - 0.5) < 0.05, "hash01 is evenly spread (mean %f)" % (sum / 2000.0))
	check_near(GroundDecor.hash01(12, 34, 5), GroundDecor.hash01(12, 34, 5),
		"the same input gives the same value")
	check(GroundDecor.hash01(12, 34, 5) != GroundDecor.hash01(12, 34, 6),
		"another salt gives another value")


func test_placement_leaves_the_global_rng_alone() -> void:
	var td: TerrainData = _flat_terrain(7.0)
	seed(1234)
	var expected: int = randi()
	seed(1234)
	GroundDecor.grass_buffer(td, Vector2i(1, 1), 7)
	GroundDecor.stone_list(td, 7)
	check(randi() == expected, "grass and stones draw nothing from the global RNG")


func test_grass_grows_in_patches_on_grass() -> void:
	var td: TerrainData = _flat_terrain(7.0)
	var tufts: int = _tuft_count(td, 7)
	var grass_cells: int = 0
	var patch_cells: int = 0
	for z in range(td.size):
		for x in range(td.size):
			if td.is_grass(Vector2i(x, z)):
				grass_cells += 1
				if GroundDecor.grass_count(td, Vector2i(x, z), 7) > 0:
					patch_cells += 1
	check(tufts > 0, "a meadow carries grass tufts")
	var share: float = float(patch_cells) / float(maxi(grass_cells, 1))
	check(share > 0.1 and share < 0.7,
		"tufts stand in patches, not everywhere (share of cells %f)" % share)
	check(_tuft_count(td, 7) == tufts, "the same seed places the same tufts")


func test_no_grass_on_sand_rock_or_sea() -> void:
	check(_tuft_count(_flat_terrain(3.0), 7) == 0, "no tufts on the beach")
	check(_tuft_count(_flat_terrain(TerrainData.GRASS_MIN + 0.3), 7) == 0,
		"no tufts where the grass band still reads as sand")
	check(_tuft_count(_flat_terrain(12.0), 7) == 0, "no tufts on rock")
	check(_tuft_count(_flat_terrain(1.0), 7) == 0, "no tufts under the sea")


func test_tufts_stand_on_the_ground() -> void:
	var td: TerrainData = _flat_terrain(7.0)
	var worst: float = 0.0
	var outside: int = 0
	@warning_ignore("integer_division")
	var chunks: int = (td.size + GroundDecor.CHUNK - 1) / GroundDecor.CHUNK
	for cz in range(chunks):
		for cx in range(chunks):
			var buf: PackedFloat32Array = GroundDecor.grass_buffer(td, Vector2i(cx, cz), 7)
			@warning_ignore("integer_division")
			for i in range(buf.size() / 16):
				var x: float = buf[i * 16 + 3]
				var y: float = buf[i * 16 + 7]
				var z: float = buf[i * 16 + 11]
				worst = maxf(worst, absf(y - td.get_height(x, z)))
				if not td.is_grass(Vector2i(int(floor(x)), int(floor(z)))):
					outside += 1
	check(worst < 0.05, "every tuft sits on the ground (worst offset %f)" % worst)
	check(outside == 0, "every tuft lies in a grass cell")


func test_stones_are_deterministic_and_dry() -> void:
	var td: TerrainData = TerrainData.new()
	td.generate_island(7)
	var stones: Array[Array] = GroundDecor.stone_list(td, 7)
	check(stones.size() > 10, "an island carries stones (%d)" % stones.size())
	check(GroundDecor.stone_list(td, 7) == stones, "the same seed gives the same stones")
	var placed: int = 0
	var wet: int = 0
	for s: Array in stones:
		var t: Variant = GroundDecor.stone_transform(td, s, PackedByteArray())
		if t == null:
			continue
		placed += 1
		if (t as Transform3D).origin.y <= TerrainData.SEA_LEVEL:
			wet += 1
	check(placed > 0, "stones are set down")
	check(wet == 0, "no stone lies under water")


func test_stone_hidden_under_a_footprint_and_under_water() -> void:
	var td: TerrainData = _flat_terrain(7.0)
	var stone: Array = [0, 60.5, 60.5, 1.0, 0.0, 0.0, 0.0]
	check(GroundDecor.stone_transform(td, stone, PackedByteArray()) != null,
		"a stone on open ground is shown")
	var blocked: PackedByteArray = PackedByteArray()
	blocked.resize(td.size * td.size)
	blocked[60 * td.size + 60] = 255
	check(GroundDecor.stone_transform(td, stone, blocked) == null,
		"a stone under a building footprint is left out")
	check(GroundDecor.stone_transform(_flat_terrain(1.0), stone, PackedByteArray()) == null,
		"a stone the sea covers is left out")
	check(GroundDecor.stone_transform(td, [0, 0.5, 0.5, 1.0, 0.0, 0.0, 0.0],
		PackedByteArray()) == null, "a stone outside the disc is left out")


func test_decor_node_builds_headless() -> void:
	var td: TerrainData = TerrainData.new()
	td.generate_island(7)
	var decor: GroundDecor = GroundDecor.new()
	decor.setup(td, null, null, 7)
	decor.build_all_now()
	var stats: Dictionary = decor.stats()
	check(int(stats.tufts) > 0, "the node holds grass tufts after the build")
	# Sink the whole island: every chunk in the deformed rect loses its grass.
	for i in range(td.heights.size()):
		td.heights[i] = 1.0
	decor._on_terrain_deformed(Rect2i(0, 0, td.size, td.size))
	decor.build_all_now()
	check(int(decor.stats().tufts) == 0, "a drowned island carries no grass any more")
	check(int(decor.stats().stones) == 0, "and no stones")
	decor.free()


## Ferns (2026-12-21): only on maps that ask for them, in the grass band, the same on
## every start; a prop keeps them (and the stones) away from itself.
func test_ferns_only_where_the_world_wants_them() -> void:
	var td: TerrainData = TerrainData.new()
	td.generate_island(7)
	check(GroundDecor.fern_list(td, 7, 0.0).is_empty(), "no density, no ferns")
	var ferns: Array[Array] = GroundDecor.fern_list(td, 7, 0.03)
	check(ferns.size() > 50, "a fern density gives ferns (%d)" % ferns.size())
	check(GroundDecor.fern_list(td, 7, 0.03) == ferns, "the same seed gives the same ferns")
	var dry: bool = true
	for f in ferns:
		if td.get_height(float(f[1]), float(f[2])) <= TerrainData.SEA_LEVEL:
			dry = false
	check(dry, "no fern stands in the sea")
	check(WorldLook.for_map(WorldDornwildnis.MAP_ID).fern_density > 0.0, "the Dornwildnis has ferns")
	check(WorldLook.for_map(MapGenerator.DEFAULT_MAP).fern_density == 0.0,
		"the skirmish maps stay as they were")


func test_clear_around_keeps_a_prop_free() -> void:
	var td: TerrainData = TerrainData.new()
	td.generate_island(7)
	var decor: GroundDecor = GroundDecor.new()
	decor.fern_density = 0.03
	decor.setup(td, null, null, 7)
	decor.build_all_now()
	var before: Dictionary = decor.stats()
	if int(before.ferns) == 0:
		check(true, "fern model not imported: nothing to clear")   # headless without import
		decor.free()
		return
	var f: Array = decor._ferns[0]
	decor.clear_around(Vector3(float(f[1]), 0.0, float(f[2])), 2.0)
	decor.build_all_now()
	check(int(decor.stats().ferns) < int(before.ferns), "the ferns around the prop are gone")
	decor.free()
