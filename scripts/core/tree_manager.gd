class_name TreeManager extends Node

## Registry for wild trees (child of Main). Drives growth and reproduction,
## answers nearest-tree queries and handles claiming/felling for workers.
## Trees carry a TYPE (standard/leaf/bamboo/palm, Balance.TREE_TYPE_PARAMS) whose
## ground-dependent factors this manager feeds via the cached on_home flag
## (the tree stands on its type's home ground — grass, sand for the palm; set on
## spawn/register, refreshed on Events.terrain_deformed).
##
## Reproduction: every REPRO_INTERVAL a share of the trees (Balance.
## TREE_REPRO_SAMPLE_SHARE, at least min(12, count)) is sampled as parents; the
## spawn chance per parent scales super-linearly with the number of nearby
## trees (dense woods seed faster than isolated trees). Overgrowth is kept in
## check by a local density limit, a global tree cap and the minimum spacing.
## Ferns (undergrowth, 2026-12-22) spread by the same rounds, but among themselves:
## they count neither as neighbours nor as wood for the trees, have their own cap
## (fern_cap), and other trees nearby halve their chance. Since 2026-12-28 they also come up
## without a parent on the map's fern ground (fern_ground, _grow_wild_ferns).
##
## Growth zones (spell "Baumwachstum", 2026-12-06): circles in which trees grow
## AND reproduce Balance.TREE_GROWTH_SPELL_FACTOR times faster for
## TREE_GROWTH_SPELL_DURATION seconds; overlapping zones multiply (x3, x9, x27),
## each keeps its own timer.

const TREE_SCENE: PackedScene = preload("res://scenes/tree_resource.tscn")

## Minimum cell distance between two trees (default; bamboo packs denser via
## its per-type min_spacing in Balance.TREE_TYPE_PARAMS).
const MIN_SPACING: int = 2
## Most wild trees where nobody set another number (campaign worlds, tests; raised for the
## tree types: bamboo reproduces 3x and would starve at the old 400 cap; no per-type limits
## by design). The skirmish maps bring their own, see set_max_trees.
const MAX_TREES: int = 1000
const REPRO_INTERVAL: float = 5.0
const REPRO_BASE_CHANCE: float = 0.004
## Neighbourhood radius (cells, Chebyshev) for density/chance.
const NEIGHBOR_RADIUS: int = 8
## No reproduction when a parent already has this many neighbours.
const DENSITY_LIMIT: int = 6
## New trees sprout 2..5 cells away from their parent.
const SPROUT_MIN: int = 2
const SPROUT_MAX: int = 5

var terrain_data: TerrainData = null
var nav_grid: NavGrid = null

var trees: Array[TreeResource] = []
var _occupied: Dictionary[Vector2i, TreeResource] = {}
var _tree_cells: Dictionary[TreeResource, Vector2i] = {}
## How many of `trees` are undergrowth (ferns).
var _fern_count: int = 0
## Rises with every tree that comes or goes (the minimap redraws its trees by it).
var version: int = 0
## Most trees on this map, and their share per region (set_max_trees; empty = one region).
var max_trees: int = MAX_TREES
var _regions: int = 0                      # regions per map edge
var _region_cap: PackedInt32Array = PackedInt32Array()
var _region_count: PackedInt32Array = PackedInt32Array()
## Trees that still grow and trees that burn. A full-grown tree costs nothing per tick
## (2026-12-22: maps with up to 8000 trees). Trees report themselves (note_growth,
## note_burning). Of a long list only GROW_PER_TICK trees are looked at per tick, each
## with the time since its last turn.
const GROW_PER_TICK: int = 600
var _growing: Array = []   # untyped: a felled tree stays in it, freed, until its turn
var _burning: Array[TreeResource] = []
var _grow_cursor: int = 0
var _clock: float = 0.0
## Cells closed for walking by blocking trees (the thorn bush, TreeResource.
## blocked_cells), with the number of bushes closing each: bushes of a hedge
## overlap, and a cell opens only when the last of them is gone.
var _blocked: Dictionary[Vector2i, int] = {}
## Spatial index for radius counting: world-position bucket (8 m) -> trees.
## Mirrors `trees` membership exactly (trees never move once registered).
var _pos_buckets: Dictionary[Vector2i, Array] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Parents still to be drawn: a round's worth (repro_samples) every REPRO_INTERVAL,
## spread evenly over its ticks.
var _repro_credit: float = 0.0
## Where ferns come up without a parent: func(cell: Vector2i) -> float, the chance 0..1 that
## the cell belongs to the map's fern ground (MapFlora.fern_ground). Unset = nowhere.
var fern_ground: Callable = Callable()
## A drawn cell of open fern ground gets its fern with this chance. Below 1 to leave room
## for the growth spell's factor; the number of draws makes up for it.
const WILD_FERN_CHANCE: float = 0.1
var _wild_credit: float = 0.0
## Active growth zones: {"pos": Vector2 (world x/z), "time_left": float}.
var growth_zones: Array[Dictionary] = []
## Green terrain ring marking each zone (rebuilt only when a zone opens/closes or
## the ground moves; world-origin ImmediateMesh like the targeting rings), plus
## the floating green motes (GrowthZoneLook, one per zone, rebuilt with the ring).
## User spec 2026-12-12: one ring instead of two, a softer rim, motes.
var _zone_mesh: MeshInstance3D = null
var _zone_looks: Array[GrowthZoneLook] = []
var _zones_dirty: bool = false
## The rim fades from this colour at the edge to transparent ZONE_RIM_WIDTH inward.
const C_ZONE_RING: Color = Color(0.4, 0.9, 0.4, 0.45)
const ZONE_RIM_WIDTH: float = 0.45


func setup(p_terrain_data: TerrainData, p_nav_grid: NavGrid) -> void:
	terrain_data = p_terrain_data
	nav_grid = p_nav_grid


func _ready() -> void:
	# Grass-cache invalidation on terrain deformation (Landbridge, quake, …).
	# Guarded lookup — the Events bus autoload is absent in headless tests.
	var bus: Node = get_node_or_null("/root/Events")
	if bus != null:
		bus.terrain_deformed.connect(_on_terrain_deformed)


## True when `c` is home ground for `type` (Balance.TREE_TYPE_PARAMS.home): the
## grass band, the beach for the palm, anything but the beach for the fern.
func is_home_ground(type: TreeResource.TreeType, c: Vector2i) -> bool:
	if terrain_data == null:
		return true
	match String(Balance.TREE_TYPE_PARAMS[type].home):
		"sand": return terrain_data.is_sand(c)
		"not_sand":
			# The foot of the grass band is drawn as sand (terrain shader): no fern there
			# either, by the same height as the grass tufts.
			return terrain_data.is_walkable(c) \
				and terrain_data.cell_height(c) >= GroundDecor.GRASS_MIN_HEIGHT
	return terrain_data.is_grass(c)


## Sets the most trees this map carries. Above the standard map size it is shared out to
## square regions by their walkable ground, so that a wood grows back where it was felled
## instead of anywhere on the map (user spec 2026-12-22).
func set_max_trees(count: int) -> void:
	max_trees = count
	_regions = 0
	if terrain_data == null or terrain_data.size <= MapGenerator.STANDARD_SIZE:
		return
	@warning_ignore("integer_division")
	_regions = (terrain_data.size + Balance.TREE_REGION_CELLS - 1) / Balance.TREE_REGION_CELLS
	_region_cap.resize(_regions * _regions)
	_region_cap.fill(0)
	_region_count.resize(_regions * _regions)
	_region_count.fill(0)
	var ground: PackedInt32Array = _region_cap.duplicate()
	var total: int = 0
	for z in range(1, terrain_data.size, 3):   # every ninth cell is close enough
		for x in range(1, terrain_data.size, 3):
			if terrain_data.is_walkable(Vector2i(x, z)):
				ground[_region_of(Vector2i(x, z))] += 1
				total += 1
	for i in range(ground.size()):
		_region_cap[i] = ceili(float(count) * float(ground[i]) / float(maxi(total, 1)))
	for tree in trees:
		_count_in_region(tree, 1)


func _region_of(c: Vector2i) -> int:
	@warning_ignore("integer_division")
	return (c.y / Balance.TREE_REGION_CELLS) * _regions + c.x / Balance.TREE_REGION_CELLS


func _count_in_region(tree: TreeResource, by: int) -> void:
	if _regions == 0 or tree.is_undergrowth():
		return
	var c: Vector2i = _tree_cells.get(tree, Vector2i(-1, -1))
	if c.x >= 0:
		_region_count[_region_of(c)] += by


## Standing trees without the undergrowth: what max_trees counts. (The animals count
## the ferns too: AnimalManager.animal_cap.)
func tree_count() -> int:
	return trees.size() - _fern_count


func fern_count() -> int:
	return _fern_count


## Most ferns this map carries, from its trees (user spec 2026-12-22: root x 15).
func fern_cap() -> int:
	return roundi(sqrt(float(max_trees)) * Balance.FERN_CAP_FACTOR)


## Room for one more tree of `type` under its cap?
func has_room_for(type: TreeResource.TreeType) -> bool:
	if type == TreeResource.TreeType.FERN:
		return _fern_count < fern_cap()
	return tree_count() < max_trees


## Room for a sprout of `type` on cell `c`: under the map's cap and its region's share.
func has_room_at(type: TreeResource.TreeType, c: Vector2i) -> bool:
	if not has_room_for(type):
		return false
	if _regions == 0 or type == TreeResource.TreeType.FERN:
		return true
	var r: int = _region_of(c)
	return _region_count[r] < _region_cap[r]


## Recomputes the cached on_home flag for every tree whose cell lies in the
## deformed rect (tests call this directly — no Events bus headless).
func _on_terrain_deformed(rect: Rect2i) -> void:
	if not growth_zones.is_empty():
		_zones_dirty = true   # the rings hug the ground
	if terrain_data == null:
		return
	for dz in range(rect.size.y):
		for dx in range(rect.size.x):
			var c: Vector2i = rect.position + Vector2i(dx, dz)
			var tree: TreeResource = _occupied.get(c, null)
			if tree != null and is_instance_valid(tree):
				tree.on_home = is_home_ground(tree.type, c)


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	_clock += delta
	# Burning trees are destroyed when they finish burning.
	# Snapshot so removing a spent tree mid-loop does not skip entries.
	if not _burning.is_empty():
		for tree in _burning.duplicate():
			if not is_instance_valid(tree):
				continue
			if tree.burn_tick(delta):
				_remove_tree(tree)
			elif not tree.shows_flame():
				_burning.erase(tree)   # a magic thorn bush: the fire went out
	_tick_growth()
	_tick_growth_zones(delta)
	if _zones_dirty:
		_rebuild_zone_mesh()
	_grow_wild_ferns(delta)
	if trees.is_empty():
		return
	_repro_credit += delta / REPRO_INTERVAL * float(repro_samples(trees.size()))
	var draws: int = int(_repro_credit)
	if draws > 0:
		_repro_credit -= float(draws)
		_draw_parents(draws)


## `tree` reports that its growth changed: it goes on the list if it can grow on.
func note_growth(tree: TreeResource) -> void:
	if tree.growing or tree.is_burning() or not tree.wants_growth():
		return
	tree.growing = true
	tree.grown_at = _clock
	_growing.append(tree)


func note_burning(tree: TreeResource) -> void:
	if not (tree in _burning):
		_burning.append(tree)


## The trees alight right now (their flames are drawn by the StatusFxRenderer).
func burning_trees() -> Array[TreeResource]:
	return _burning


## Lets the next GROW_PER_TICK growing trees catch up with the clock; those that are done
## (full-grown, off their ground, burning, gone) leave the list.
func _tick_growth() -> void:
	# Nothing grows on burnt ground (2026-12-10); asked per tree only while the map
	# has any at all.
	var burnt_ground: bool = terrain_data != null and terrain_data.has_scorch()
	var zones: bool = not growth_zones.is_empty()
	var rain: float = Weather.tree_factor()   # 1.5 in the rain
	for i in range(mini(_growing.size(), GROW_PER_TICK)):
		if _growing.is_empty():
			return
		if _grow_cursor >= _growing.size():
			_grow_cursor = 0
		var tree = _growing[_grow_cursor]   # untyped: may be freed
		if is_instance_valid(tree) and tree.growing:
			var passed: float = _clock - tree.grown_at
			tree.grown_at = _clock
			if burnt_ground and terrain_data.is_scorched(_tree_cells.get(tree, Vector2i(-1, -1))):
				passed = 0.0
			elif zones:
				passed *= growth_factor_at(tree.position)
			passed *= rain
			if not tree.is_burning():
				if passed > 0.0:
					tree.grow_tick(passed)
				if tree.wants_growth():
					_grow_cursor += 1
					continue
			tree.growing = false
		_growing[_grow_cursor] = _growing[-1]
		_growing.pop_back()


# --- Initial distribution ------------------------------------------------------

## Deterministic start distribution; start trees get random grown stages
## (new trees later always sprout small). Grass cells roll a tree type
## (bamboo/leaf/standard shares from Balance), sand cells roll palm or standard
## (TREE_PALM_SHARE); rock is always standard.
func spawn_trees(count: int, p_seed: int) -> void:
	if nav_grid == null:
		return
	_rng.seed = p_seed
	var placed: int = 0
	var attempts: int = 0
	while placed < count and attempts < count * 60:
		attempts += 1
		var c: Vector2i = Vector2i(
			_rng.randi_range(0, terrain_data.size - 1),
			_rng.randi_range(0, terrain_data.size - 1))
		if not nav_grid.is_cell_walkable(c):
			continue
		if _too_close(c):
			continue
		var type: TreeResource.TreeType = TreeResource.TreeType.STANDARD
		if terrain_data.is_grass(c):
			var roll: float = _rng.randf()
			if roll < Balance.TREE_BAMBOO_SHARE:
				type = TreeResource.TreeType.BAMBOO
			elif roll < Balance.TREE_BAMBOO_SHARE + Balance.TREE_LEAF_SHARE:
				type = TreeResource.TreeType.LEAF
		elif terrain_data.is_sand(c):
			if _rng.randf() < Balance.TREE_PALM_SHARE:
				type = TreeResource.TreeType.PALM
		var params: Dictionary = Balance.TREE_TYPE_PARAMS[type]
		var tree: TreeResource = spawn_tree(
			c, _rng.randi_range(1, int(params.max_stage)), type)
		# Spread the growth fraction so same-stage start trees do not cross
		# their wood-stage boundaries in sync (growth is deterministic now).
		tree.set_growth(tree.growth + _rng.randf())
		placed += 1
	if placed < count:
		push_warning("Only %d of %d trees spawned" % [placed, count])


## Pure leaf/bamboo groves on grass (map start, after spawn_trees — shares the
## already-seeded _rng, so the fixed call order keeps map gen deterministic).
func spawn_groves(count: int) -> void:
	if nav_grid == null:
		return
	for i in range(count):
		var seed_cell: Vector2i = Vector2i(-1, -1)
		for attempt in range(40):
			var c: Vector2i = Vector2i(
				_rng.randi_range(0, terrain_data.size - 1),
				_rng.randi_range(0, terrain_data.size - 1))
			if nav_grid.is_cell_walkable(c) and terrain_data.is_grass(c) \
					and not _too_close(c):
				seed_cell = c
				break
		if seed_cell.x < 0:
			continue
		var type: TreeResource.TreeType = TreeResource.TreeType.LEAF \
			if _rng.randf() < 0.5 else TreeResource.TreeType.BAMBOO
		_fill_grove(seed_cell, type, _rng.randi_range(
			Balance.TREE_GROVE_TREES_MIN, Balance.TREE_GROVE_TREES_MAX),
			Balance.TREE_GROVE_RADIUS)


## Small groups of palms on the beach (map start, after spawn_groves — same
## shared _rng, same fixed call order). A map without sand gets none.
func spawn_palm_groves(count: int) -> void:
	if nav_grid == null:
		return
	for i in range(count):
		var seed_cell: Vector2i = Vector2i(-1, -1)
		for attempt in range(60):
			var c: Vector2i = Vector2i(
				_rng.randi_range(0, terrain_data.size - 1),
				_rng.randi_range(0, terrain_data.size - 1))
			if nav_grid.is_cell_walkable(c) and terrain_data.is_sand(c) \
					and not _too_close(c):
				seed_cell = c
				break
		if seed_cell.x < 0:
			continue
		_fill_grove(seed_cell, TreeResource.TreeType.PALM, _rng.randi_range(
			Balance.TREE_PALM_GROVE_TREES_MIN, Balance.TREE_PALM_GROVE_TREES_MAX),
			Balance.TREE_PALM_GROVE_RADIUS)


## Up to `grove_size` trees of `type` scattered within `radius` cells of
## `seed_cell`; home_only types skip cells off their home ground.
func _fill_grove(seed_cell: Vector2i, type: TreeResource.TreeType, grove_size: int,
		radius: int) -> void:
	var params: Dictionary = Balance.TREE_TYPE_PARAMS[type]
	for j in range(grove_size):
		if not has_room_for(type):
			return
		var c: Vector2i = seed_cell + Vector2i(
			_rng.randi_range(-radius, radius), _rng.randi_range(-radius, radius))
		if not nav_grid.is_cell_walkable(c):
			continue
		if bool(params.home_only) and not is_home_ground(type, c):
			continue
		if _too_close(c, int(params.min_spacing)):
			continue
		var tree: TreeResource = spawn_tree(
			c, _rng.randi_range(1, int(params.max_stage)), type)
		tree.set_growth(tree.growth + _rng.randf())


func spawn_tree(c: Vector2i, stage: int = 0,
		type: TreeResource.TreeType = TreeResource.TreeType.STANDARD) -> TreeResource:
	var tree: TreeResource = TREE_SCENE.instantiate() as TreeResource
	tree.type = type   # BEFORE set_stage — the stage clamp is type-dependent
	tree.set_stage(stage)
	tree.position = nav_grid.cell_to_world(c)
	add_child(tree)
	register(tree, c)
	return tree


## Registers a tree (also used directly by tests with standalone nodes).
func register(tree: TreeResource, c: Vector2i = Vector2i(-1, -1)) -> void:
	if tree.keeper == self:
		return
	tree.keeper = self
	trees.append(tree)
	version += 1
	if tree.is_undergrowth():
		_fern_count += 1
	if c.x >= 0:
		_occupied[c] = tree
		_tree_cells[tree] = c
		# Standalone test nodes without a cell keep the default on_home = true.
		if terrain_data != null:
			tree.on_home = is_home_ground(tree.type, c)
		_set_blocking(tree, c, true)
		_count_in_region(tree, 1)
	note_growth(tree)
	if tree.is_burning():
		note_burning(tree)
	var bucket: Vector2i = _pos_bucket(tree.position)
	if not _pos_buckets.has(bucket):
		_pos_buckets[bucket] = []
	_pos_buckets[bucket].append(tree)


## Closes (or opens again) the cells a blocking tree stands on: through
## NavGrid.fill_solid_region like a building footprint, so paths, placement and
## spawns all keep out. Counted per cell (see _blocked).
func _set_blocking(tree: TreeResource, c: Vector2i, on: bool) -> void:
	var r: int = tree.blocked_cells()
	if r <= 0 or nav_grid == null:
		return
	for z in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			var cell: Vector2i = Vector2i(x, z)
			var n: int = _blocked.get(cell, 0) + (1 if on else -1)
			if n > 0:
				_blocked[cell] = n
				if on and n == 1:
					nav_grid.fill_solid_region(Rect2i(cell, Vector2i.ONE), true)
			else:
				_blocked.erase(cell)
				nav_grid.fill_solid_region(Rect2i(cell, Vector2i.ONE), false)


## True while a blocking tree (thorn bush) closes cell `c`.
func is_blocked_by_tree(c: Vector2i) -> bool:
	return _blocked.has(c)


func has_tree_at(c: Vector2i) -> bool:
	return _occupied.has(c)


## The tree standing on cell `c`, or null.
func tree_at(c: Vector2i) -> TreeResource:
	var tree: TreeResource = _occupied.get(c, null)
	return tree if tree != null and is_instance_valid(tree) else null


## The cell `tree` stands on, (-1, -1) for one that is not registered (animals' save).
func tree_cell(tree: TreeResource) -> Vector2i:
	return _tree_cells.get(tree, Vector2i(-1, -1))


const POS_BUCKET_SIZE: float = 8.0

## Every registered tree whose bucket touches the square of `radius` around `pos`
## (callers still measure the exact distance), in bucket order.
func _trees_in_buckets(pos: Vector3, radius: float) -> Array[TreeResource]:
	var out: Array[TreeResource] = []
	var lo: Vector2i = _pos_bucket(Vector3(pos.x - radius, 0.0, pos.z - radius))
	var hi: Vector2i = _pos_bucket(Vector3(pos.x + radius, 0.0, pos.z + radius))
	for bz in range(lo.y, hi.y + 1):
		for bx in range(lo.x, hi.x + 1):
			for tree in _pos_buckets.get(Vector2i(bx, bz), []):
				out.append(tree)
	return out


## Registered trees whose bucket touches the cell rect (callers check the exact place).
func trees_in_rect(rect: Rect2i) -> Array[TreeResource]:
	var out: Array[TreeResource] = []
	var lo: Vector2i = _pos_bucket(Vector3(rect.position.x, 0.0, rect.position.y) * TerrainData.CELL_SIZE)
	var hi: Vector2i = _pos_bucket(Vector3(rect.end.x, 0.0, rect.end.y) * TerrainData.CELL_SIZE)
	if (hi.x - lo.x + 1) * (hi.y - lo.y + 1) > _pos_buckets.size():
		return trees.duplicate()
	for bz in range(lo.y, hi.y + 1):
		for bx in range(lo.x, hi.x + 1):
			for tree in _pos_buckets.get(Vector2i(bx, bz), []):
				out.append(tree)
	return out


static func _pos_bucket(pos: Vector3) -> Vector2i:
	return Vector2i(int(floorf(pos.x / POS_BUCKET_SIZE)),
		int(floorf(pos.z / POS_BUCKET_SIZE)))


## Number of standing trees (no undergrowth) within `radius` of `pos` (3D distance — the
## same term the old linear scans used). Bucket-indexed: only trees near `pos` are
## touched instead of the whole registry (AI plot scans call this per
## candidate cell — the linear scan was 400 distance checks each).
## `with_ferns` counts the undergrowth too (the animals live and feed in it).
func count_trees_near(pos: Vector3, radius: float, with_ferns: bool = false) -> int:
	var lo: Vector2i = _pos_bucket(Vector3(pos.x - radius, 0.0, pos.z - radius))
	var hi: Vector2i = _pos_bucket(Vector3(pos.x + radius, 0.0, pos.z + radius))
	var count: int = 0
	for bz in range(lo.y, hi.y + 1):
		for bx in range(lo.x, hi.x + 1):
			var bucket: Array = _pos_buckets.get(Vector2i(bx, bz), [])
			for tree in bucket:
				if is_instance_valid(tree) \
						and (tree.is_wood_tree() or (with_ferns and tree.is_undergrowth())) \
						and tree.position.distance_to(pos) <= radius:
					count += 1
	return count


## Best aim point for the spell "Baumwachstum" within `search_radius` of `center`
## (AI, 2026-12-06): the position of a growing tree (not fully grown, not burning)
## whose circle (TREE_GROWTH_SPELL_RADIUS) scores most — a growing tree 1 point (it
## grows and sprouts faster), a full-grown one AI_TREE_GROWTH_GROWN_WEIGHT (it only
## sprouts faster); spots already inside a growth zone are skipped. Vector3.INF when the
## best score is below `min_score`. Bucket walk in insertion order — deterministic.
func growth_spell_spot(center: Vector3, search_radius: float, min_score: float) -> Vector3:
	# Full-grown trees just outside the search circle still count inside a circle.
	var reach: float = search_radius + Balance.TREE_GROWTH_SPELL_RADIUS
	var lo: Vector2i = _pos_bucket(Vector3(center.x - reach, 0.0, center.z - reach))
	var hi: Vector2i = _pos_bucket(Vector3(center.x + reach, 0.0, center.z + reach))
	var growing: Array[TreeResource] = []
	var grown: Array[TreeResource] = []
	var flat_center: Vector2 = Vector2(center.x, center.z)
	for bz in range(lo.y, hi.y + 1):
		for bx in range(lo.x, hi.x + 1):
			for tree in _pos_buckets.get(Vector2i(bx, bz), []):
				if not is_instance_valid(tree) or tree.is_burning() or not tree.is_wood_tree():
					continue
				var d: float = Vector2(tree.position.x, tree.position.z).distance_to(flat_center)
				if tree.growth < float(tree.max_stage()):
					if d <= search_radius:
						growing.append(tree)
				elif d <= reach:
					grown.append(tree)
	var r2: float = Balance.TREE_GROWTH_SPELL_RADIUS * Balance.TREE_GROWTH_SPELL_RADIUS
	var best: Vector3 = Vector3.INF
	var best_score: float = min_score - 0.001
	for cand in growing:
		if not growth_zones.is_empty() and growth_factor_at(cand.position) > 1.0:
			continue
		var p: Vector2 = Vector2(cand.position.x, cand.position.z)
		var score: float = 0.0
		for other in growing:
			if p.distance_squared_to(Vector2(other.position.x, other.position.z)) <= r2:
				score += 1.0
		for other in grown:
			if p.distance_squared_to(Vector2(other.position.x, other.position.z)) <= r2:
				score += Balance.AI_TREE_GROWTH_GROWN_WEIGHT
		if score > best_score:
			best_score = score
			best = cand.position
	return best


## Harvestable WOOD (not trees) within `radius` of `pos` — the sum of the
## per-stage yields, saplings and felled trees excluded. Unlike count_trees_near
## this also skips trees on another navigation island, so the answer is wood a
## walker at `pos` could actually fetch. Same bucket walk, so the cost is the
## same; the island lookup is O(1) against the cached labels.
##
## Added in 10f: "are there trees nearby" is NOT the same question as "is there
## enough wood to pay for something", and a hut must not send its crew out for a
## grove across the water (see Hut._upgrade_wood_available).
func wood_yield_near(pos: Vector3, radius: float, same_island: bool = true) -> int:
	var lo: Vector2i = _pos_bucket(Vector3(pos.x - radius, 0.0, pos.z - radius))
	var hi: Vector2i = _pos_bucket(Vector3(pos.x + radius, 0.0, pos.z + radius))
	var island: int = -1
	if same_island and nav_grid != null:
		island = nav_grid.island_at(nav_grid.nearest_walkable_cell(
			nav_grid.world_to_cell(pos)))
	var total: int = 0
	for bz in range(lo.y, hi.y + 1):
		for bx in range(lo.x, hi.x + 1):
			var bucket: Array = _pos_buckets.get(Vector2i(bx, bz), [])
			for tree in bucket:
				if not is_instance_valid(tree) or tree.felled_flag:
					continue
				var yield_left: int = tree.wood_yield()
				if yield_left <= 0:
					continue
				if tree.position.distance_to(pos) > radius:
					continue
				if island >= 0 and nav_grid.island_at(nav_grid.nearest_walkable_cell(
						nav_grid.world_to_cell(tree.position))) != island:
					continue
				total += yield_left
	return total


# --- Harvest areas (phase 10e) ---------------------------------------------------

## Slack for the quad tests: sub-millimetre cross products are "on the edge".
const QUAD_EPS: float = 0.001

## Point (world XZ) inside a harvest area: the Rect2 hull first (cheap reject),
## then — with a usable convex quad — four half-plane tests. Boundary points
## count as inside (a tree exactly on the drag edge belongs to the order).
## Winding-agnostic, so the caller need not normalise the corner order.
## `margin` > 0 widens the shape by that many metres on every side (the white ring
## of a tree touching the drawn area counts — see area_trees(ring_touch)).
static func point_in_area(p: Vector2, area: Rect2, poly: PackedVector2Array,
		margin: float = 0.0) -> bool:
	if margin > 0.0:
		return _point_near_area(p, area, poly, margin)
	if not area.has_point(p):
		return false
	if poly.size() != 4:
		return true
	var pos_side: bool = false
	var neg_side: bool = false
	for i in range(4):
		var a: Vector2 = poly[i]
		var side: float = (poly[(i + 1) % 4] - a).cross(p - a)
		if side > QUAD_EPS:
			pos_side = true
		elif side < -QUAD_EPS:
			neg_side = true
	return not (pos_side and neg_side)   # mixed sides = outside


## point_in_area with every edge pushed `margin` outward (mitred, the hull rect
## grown alike). Signed edge distances, so the winding is read off the quad first.
static func _point_near_area(p: Vector2, area: Rect2, poly: PackedVector2Array,
		margin: float) -> bool:
	if not area.grow(margin).has_point(p):
		return false
	if poly.size() != 4:
		return true
	var twice_area: float = 0.0
	for i in range(4):
		twice_area += poly[i].cross(poly[(i + 1) % 4])
	var orient: float = 1.0 if twice_area >= 0.0 else -1.0
	for i in range(4):
		var a: Vector2 = poly[i]
		var edge: Vector2 = poly[(i + 1) % 4] - a
		var length: float = edge.length()
		if length < 0.000001:
			continue
		if edge.cross(p - a) * orient / length < -margin:
			return false
	return true


## Radius of the white confirmation ring around a tree (TreeMarkRenderer draws it):
## the tree's growth stage scale x TREE_RING_PER_SCALE, at least TREE_RING_MIN.
## Read from Balance, not node.scale, so it is defined headless too.
## 1.0 since 2026-12-11 (was 1.6): the stage scales doubled with the tree size, and
## a ring of 2 m still clears the widest full-grown crown.
const TREE_RING_PER_SCALE: float = 1.0
const TREE_RING_MIN: float = 0.5
## Upper bound of ring_radius over all tree types (bucket search margin).
const TREE_RING_MAX: float = TREE_RING_PER_SCALE * Balance.TREE_FULL_SCALE


static func ring_radius(tree: TreeResource) -> float:
	var scales: Array = Balance.TREE_TYPE_PARAMS[tree.type].stage_scales
	var s: float = float(scales[clampi(tree.stage, 0, scales.size() - 1)])
	return maxf(s * TREE_RING_PER_SCALE, TREE_RING_MIN)


## True when `poly` is a usable convex quad. The four drag corners are raycast
## onto UNEVEN terrain, so a hill can push one corner past the others and yield
## a concave or self-crossing quad — the half-plane test would then reject good
## trees. Callers drop such a quad and fall back to the Rect2 hull, which is a
## superset: the player gets slightly more than drawn, never less.
static func is_convex_quad(poly: PackedVector2Array) -> bool:
	if poly.size() != 4:
		return false
	var pos_turn: bool = false
	var neg_turn: bool = false
	for i in range(4):
		var turn: float = (poly[(i + 1) % 4] - poly[i]).cross(
			poly[(i + 2) % 4] - poly[(i + 1) % 4])
		if turn > QUAD_EPS:
			pos_turn = true
		elif turn < -QUAD_EPS:
			neg_turn = true
	return not (pos_turn and neg_turn)


## Standing trees whose position lies inside the harvest area (Rect2 hull plus
## optional convex quad). Bucket-indexed via _pos_buckets: a 20 m rectangle
## touches ~9 buckets instead of the whole registry.
## `ring_touch` (the player's fell rectangle, 2026-11-26): a tree also counts when
## only its white ring reaches into the area, not its trunk — what the player sees
## inside the rectangle is what gets felled (and blinks). Ferns without wood are left
## out: no order fells them (user spec 2026-12-22).
func area_trees(area: Rect2,
		poly: PackedVector2Array = PackedVector2Array(),
		ring_touch: bool = false) -> Array[TreeResource]:
	var out: Array[TreeResource] = []
	var search: Rect2 = area.grow(TREE_RING_MAX) if ring_touch else area
	var lo: Vector2i = _pos_bucket(Vector3(search.position.x, 0.0, search.position.y))
	var hi: Vector2i = _pos_bucket(Vector3(search.end.x, 0.0, search.end.y))
	for bz in range(lo.y, hi.y + 1):
		for bx in range(lo.x, hi.x + 1):
			for tree in _pos_buckets.get(Vector2i(bx, bz), []):
				if not is_instance_valid(tree) or not tree.is_fellable():
					continue
				var margin: float = ring_radius(tree) if ring_touch else 0.0
				if point_in_area(Vector2(tree.position.x, tree.position.z), area, poly, margin):
					out.append(tree)
	return out


## Grove radius scored around a bucket centre (bucket + its 8 neighbours, so a
## grove straddling a bucket border is not cut in half).
const GROVE_SCORE_RADIUS: float = POS_BUCKET_SIZE * 1.5
## Returned rect edge: the 3x3 bucket block, comfortably below
## Balance.HARVEST_AREA_MAX_SIDE.
const GROVE_RECT_SIDE: float = POS_BUCKET_SIZE * 3.0

## Best tree groves around `from`, strongest first, as world-space XZ rects —
## exactly the shape TribeCommands.order_chop_area takes (phase 10e, AI wood
## logistics). Opens up the existing 8 m position-bucket index: every non-empty
## bucket is one candidate, scored trees / (1 + beeline), island-filtered via one
## representative tree per bucket. Overlapping candidates are dropped so the
## caller gets distinct groves rather than three views of the same one.
##
## Counting a grove exactly is the dear part, so the buckets are first ranked by an upper
## bound (everything in the 3 x 3 buckets around) and counted from the top until no bound
## below can beat what was found (2026-12-22, maps with thousands of trees).
func grove_candidates(from: Vector3, max_results: int = 4) -> Array[Rect2]:
	var flat_from: Vector2 = Vector2(from.x, from.z)
	var bounds: Array = []   # [bound, bucket] pairs
	for bucket: Vector2i in _pos_buckets:
		var most: int = 0
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var near = _pos_buckets.get(bucket + Vector2i(dx, dz))
				if near != null:
					most += near.size()
		var mid: Vector2 = (Vector2(bucket) + Vector2(0.5, 0.5)) * POS_BUCKET_SIZE
		bounds.append([float(most) / (1.0 + mid.distance_to(flat_from)), bucket])
	bounds.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var scored: Array = []   # [score, centre] pairs
	var out: Array[Rect2] = []
	var next: int = 0
	while next < bounds.size():
		var stop: int = mini(next + GROVE_CHUNK, bounds.size())
		_score_groves(from, bounds.slice(next, stop), scored)
		next = stop
		scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var last: float = _pick_groves(scored, max_results, out)
		if out.size() >= max_results and (next >= bounds.size() or last >= float(bounds[next][0])):
			break
	return out


## Buckets counted exactly per step of grove_candidates.
const GROVE_CHUNK: int = 48


func _score_groves(from: Vector3, bounds: Array, scored: Array) -> void:
	var flat_from: Vector2 = Vector2(from.x, from.z)
	for pair: Array in bounds:
		var bucket: Vector2i = pair[1]
		var entry: Array = _pos_buckets[bucket]
		var rep: TreeResource = null
		for tree in entry:
			if is_instance_valid(tree) and not tree.felled_flag and tree.is_wood_tree():
				rep = tree
				break
		if rep == null:
			continue
		if nav_grid != null and not nav_grid.same_island(from, rep.position):
			continue
		var centre: Vector3 = Vector3(
			(float(bucket.x) + 0.5) * POS_BUCKET_SIZE, rep.position.y,
			(float(bucket.y) + 0.5) * POS_BUCKET_SIZE)
		var count: int = count_trees_near(centre, GROVE_SCORE_RADIUS)
		if count <= 0:
			continue
		var d: float = Vector2(centre.x, centre.z).distance_to(flat_from)
		scored.append([float(count) / (1.0 + d), centre])


## The best groves of `scored` (best first) that do not overlap, into `out`. Returns the
## score of the last one taken.
func _pick_groves(scored: Array, max_results: int, out: Array[Rect2]) -> float:
	out.clear()
	var last: float = 0.0
	for entry in scored:
		if out.size() >= max_results:
			break
		var centre: Vector3 = entry[1]
		var flat: Vector2 = Vector2(centre.x, centre.z)
		var overlaps: bool = false
		for rect in out:
			if rect.has_point(flat):
				overlaps = true
				break
		if overlaps:
			continue
		out.append(Rect2(flat - Vector2(GROVE_RECT_SIDE, GROVE_RECT_SIDE) * 0.5,
			Vector2(GROVE_RECT_SIDE, GROVE_RECT_SIDE)))
		last = float(entry[0])
	return last


# --- Reproduction ----------------------------------------------------------------

## One whole round at once (tests); the game spreads it over the ticks (_draw_parents).
func _reproduce() -> void:
	_draw_parents(repro_samples(trees.size()))


func _draw_parents(samples: int) -> void:
	if trees.is_empty():
		return
	var ferns_full: bool = not has_room_for(TreeResource.TreeType.FERN)
	if tree_count() >= max_trees and ferns_full:
		return
	# Scaled with the tree count (2026-12-06): a fixed 12 samples made the whole
	# map's sprout rate constant, so on large maps every tree reproduced 3-4x
	# slower. The old 12 stay the floor for small stocks.
	var rain: float = Weather.tree_factor()
	for i in range(samples):
		var parent: TreeResource = trees[_rng.randi_range(0, trees.size() - 1)]
		if not has_room_for(parent.type):
			continue
		# Saplings (stage 0) and burning trees do not reproduce.
		if parent.stage <= 0 or parent.is_burning():
			continue
		var parent_cell: Vector2i = _tree_cells.get(parent, Vector2i(-1, -1))
		if parent_cell.x < 0:
			continue
		var chance: float = repro_chance(parent, parent_cell)
		if chance < 0.0:
			continue
		# Growth zones AFTER the cap too, so the spell really multiplies even in
		# woods already at the 0.2 clamp; at most certainty.
		if not growth_zones.is_empty():
			chance *= growth_factor_at(parent.position)
		chance = minf(chance * rain, 1.0)
		if _rng.randf() > chance:
			continue
		_sprout_near(parent_cell, parent.type)


## Chance that `parent` on `parent_cell` sprouts when it is drawn (without growth zones);
## -1 where it stands too densely already.
func repro_chance(parent: TreeResource, parent_cell: Vector2i) -> float:
	var params: Dictionary = Balance.TREE_TYPE_PARAMS[parent.type]
	var neighbors: int = _neighbor_count(parent_cell, parent.is_undergrowth(),
		int(params.density_limit))
	if neighbors > int(params.density_limit):
		return -1.0
	# Super-linear in the neighbour count: woods seed faster than the sum
	# of their individual trees would.
	var chance: float = clampf(
		REPRO_BASE_CHANCE * pow(float(maxi(neighbors, 1)), 1.5), 0.0, 0.2)
	# Type factor AFTER the 0.2 cap: standard/leaf keep the legacy curve
	# shape, bamboo gets headroom up to 0.6 instead of starving at the
	# clamp; off-home factor 0 (bamboo, palm) yields chance 0 — no special case.
	chance *= float(params.repro_home if parent.on_home else params.repro_off)
	# Ferns thrive in the open: trees nearby halve the chance (user spec 2026-12-22).
	if parent.is_undergrowth() and _tree_within(parent_cell, Balance.FERN_TREE_RADIUS):
		chance *= Balance.FERN_TREE_FACTOR
	return chance


## Ferns without a parent (user spec 2026-12-28): random cells of the map are drawn, and one
## of the map's fern ground where a sprout could stand now and then gets a fern. So they come
## back where fire, storms or workers took the last one.
func _grow_wild_ferns(delta: float) -> void:
	if not fern_ground.is_valid() or terrain_data == null or nav_grid == null:
		return
	_wild_credit += delta * Weather.tree_factor() * float(terrain_data.size * terrain_data.size) \
		/ (Balance.FERN_WILD_SECONDS_PER_CELL * WILD_FERN_CHANCE)
	while _wild_credit >= 1.0:
		_wild_credit -= 1.0
		if not has_room_for(TreeResource.TreeType.FERN):
			continue
		var c: Vector2i = Vector2i(_rng.randi_range(0, terrain_data.size - 1),
			_rng.randi_range(0, terrain_data.size - 1))
		if _rng.randf() < wild_fern_chance(c):
			spawn_tree(c, 1, TreeResource.TreeType.FERN)


## Chance that a drawn cell gets a fern of its own: 0 where no fern sprout could stand, or
## off the map's fern ground.
func wild_fern_chance(c: Vector2i) -> float:
	var fern: TreeResource.TreeType = TreeResource.TreeType.FERN
	var params: Dictionary = Balance.TREE_TYPE_PARAMS[fern]
	if not nav_grid.is_cell_free_ground(c) or not is_home_ground(fern, c) \
			or terrain_data.is_scorched(c) or _too_close(c, int(params.min_spacing), true):
		return 0.0
	var chance: float = WILD_FERN_CHANCE * float(fern_ground.call(c))
	if chance <= 0.0:
		return 0.0
	var limit: int = int(params.density_limit)
	if _neighbor_count(c, true, limit) > limit:
		return 0.0
	if _tree_within(c, Balance.FERN_TREE_RADIUS):
		chance *= Balance.FERN_TREE_FACTOR
	if not growth_zones.is_empty():
		chance *= growth_factor_at(nav_grid.cell_to_world(c))
	return minf(chance, 1.0)


## Parents sampled per reproduction round for `count` trees.
static func repro_samples(count: int) -> int:
	return maxi(mini(12, count), int(ceil(float(count) * Balance.TREE_REPRO_SAMPLE_SHARE)))


# --- Growth zones (spell "Baumwachstum") -----------------------------------------

## Opens a growth zone around `pos` (world position) for TREE_GROWTH_SPELL_DURATION s.
func add_growth_zone(pos: Vector3, time_left: float = Balance.TREE_GROWTH_SPELL_DURATION) -> void:
	growth_zones.append({"pos": Vector2(pos.x, pos.z), "time_left": time_left})
	_zones_dirty = true


## Growth/reproduction multiplier at a world position: FACTOR per zone covering it,
## multiplied (two zones x9, three x27); 1.0 outside of all zones.
func growth_factor_at(pos: Vector3) -> float:
	var factor: float = 1.0
	var p: Vector2 = Vector2(pos.x, pos.z)
	var r2: float = Balance.TREE_GROWTH_SPELL_RADIUS * Balance.TREE_GROWTH_SPELL_RADIUS
	for zone in growth_zones:
		if p.distance_squared_to(zone["pos"] as Vector2) <= r2:
			factor *= Balance.TREE_GROWTH_SPELL_FACTOR
	return factor


## Growth zones open on exactly this spot (the AI stacks its charges, AIController._cast_tree_stack).
func growth_zones_on(pos: Vector3) -> int:
	var n: int = 0
	for zone in growth_zones:
		if (zone["pos"] as Vector2).is_equal_approx(Vector2(pos.x, pos.z)):
			n += 1
	return n


func _tick_growth_zones(delta: float) -> void:
	if growth_zones.is_empty():
		return
	for i in range(growth_zones.size() - 1, -1, -1):
		growth_zones[i]["time_left"] = float(growth_zones[i]["time_left"]) - delta
		if float(growth_zones[i]["time_left"]) <= 0.0:
			growth_zones.remove_at(i)
			_zones_dirty = true
	# Motes fade in after the cast and out before the zone closes (same order as
	# growth_zones until the next rebuild; a closed zone triggers one).
	if not _zones_dirty and _zone_looks.size() == growth_zones.size():
		for i in range(growth_zones.size()):
			var left: float = float(growth_zones[i]["time_left"])
			_zone_looks[i].set_opacity(GrowthZoneLook.fade(
				Balance.TREE_GROWTH_SPELL_DURATION - left, left))


## Marks restored zones (save game) for drawing on the next tick.
func refresh_zone_visuals() -> void:
	_zones_dirty = true


func _rebuild_zone_mesh() -> void:
	_zones_dirty = false
	if not is_inside_tree():
		return
	if _zone_mesh == null:
		if growth_zones.is_empty():
			return
		_zone_mesh = MeshInstance3D.new()
		_zone_mesh.name = "GrowthZoneRings"
		_zone_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_zone_mesh.mesh = ImmediateMesh.new()
		_zone_mesh.material_override = TerrainRing.make_material()
		add_child(_zone_mesh)
	var im: ImmediateMesh = _zone_mesh.mesh as ImmediateMesh
	im.clear_surfaces()
	for look in _zone_looks:
		look.queue_free()
	_zone_looks.clear()
	var rim_inner: Color = Color(C_ZONE_RING, 0.0)
	for zone in growth_zones:
		var p: Vector2 = zone["pos"] as Vector2
		var c: Vector3 = Vector3(p.x, 0.0, p.y)
		TerrainRing.add_band_fade(im, c, Balance.TREE_GROWTH_SPELL_RADIUS, terrain_data,
			C_ZONE_RING, rim_inner, ZONE_RIM_WIDTH)
		var look: GrowthZoneLook = GrowthZoneLook.create(p,
			Balance.TREE_GROWTH_SPELL_RADIUS, terrain_data)
		var left: float = float(zone["time_left"])
		look.set_opacity(GrowthZoneLook.fade(Balance.TREE_GROWTH_SPELL_DURATION - left, left))
		add_child(look)
		_zone_looks.append(look)


## Counts ALL types of trees (physical cell competition — a per-type index would buy no
## gameplay): dense bamboo therefore suppresses the reproduction of neighbouring
## other types. "Bamboo crowds out" — thematically intended. Undergrowth is the
## exception: with `undergrowth` only ferns are counted, without it only the trees.
## Stops counting beyond `limit`.
func _neighbor_count(c: Vector2i, undergrowth: bool = false, limit: int = 1000000) -> int:
	var count: int = 0
	for dz in range(-NEIGHBOR_RADIUS, NEIGHBOR_RADIUS + 1):
		for dx in range(-NEIGHBOR_RADIUS, NEIGHBOR_RADIUS + 1):
			if dx == 0 and dz == 0:
				continue
			var other: TreeResource = _occupied.get(c + Vector2i(dx, dz), null)
			if other != null and other.is_undergrowth() == undergrowth:
				count += 1
				if count > limit:
					return count
	return count


## Does a real tree stand within `radius` cells (square) of `c`?
func _tree_within(c: Vector2i, radius: int) -> bool:
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var other: TreeResource = _occupied.get(c + Vector2i(dx, dz), null)
			if other != null and not other.is_undergrowth():
				return true
	return false


## Sprouts inherit their parent's type (with its spacing; home_only types
## reject candidate cells off their home ground within the 8 attempts).
func _sprout_near(parent_cell: Vector2i,
		type: TreeResource.TreeType = TreeResource.TreeType.STANDARD) -> void:
	var params: Dictionary = Balance.TREE_TYPE_PARAMS[type]
	for attempt in range(8):
		var offset: Vector2i = Vector2i(
			_rng.randi_range(-SPROUT_MAX, SPROUT_MAX),
			_rng.randi_range(-SPROUT_MAX, SPROUT_MAX))
		if absi(offset.x) < SPROUT_MIN and absi(offset.y) < SPROUT_MIN:
			continue
		var c: Vector2i = parent_cell + offset
		if nav_grid == null or not nav_grid.is_cell_free_ground(c):
			continue   # also no sprout on an open construction plot
		if bool(params.home_only) and (terrain_data == null or not is_home_ground(type, c)):
			continue
		if terrain_data != null and terrain_data.is_scorched(c):
			continue   # nothing sprouts on burnt ground
		if _too_close(c, int(params.min_spacing), type == TreeResource.TreeType.FERN):
			continue
		if not has_room_at(type, c):
			continue
		# Natural sprouts start as a small grown tree (stage 1) — the sapling
		# stage 0 is reserved for forester plantings.
		spawn_tree(c, 1, type)
		return


## Something stands within `spacing` cells of `c`. Ferns keep only their own cell from the
## trees; for a new fern (`fern`) they count like any other.
func _too_close(c: Vector2i, spacing: int = MIN_SPACING, fern: bool = false) -> bool:
	if _occupied.has(c):
		return true
	for dz in range(-spacing, spacing + 1):
		for dx in range(-spacing, spacing + 1):
			var other: TreeResource = _occupied.get(c + Vector2i(dx, dz), null)
			if other != null and (fern or not other.is_undergrowth()):
				return true
	return false


# --- Queries & claiming -------------------------------------------------------------

## Nearest standing tree (walk distance, see best_tree), no undergrowth; ignores claims.
## Searched in growing circles: once the best tree scores within the circle, none outside
## can beat it (the score is the beeline plus a malus).
func nearest_tree(pos: Vector3) -> TreeResource:
	for reach: float in [32.0, 96.0]:
		var pool: Array[TreeResource] = _trees_in_buckets(pos, reach)
		if pool.is_empty():
			continue
		var tree: TreeResource = best_tree(pos, pos, INF, false, Callable(), pool)
		if tree != null and Vector2(tree.position.x - pos.x, tree.position.z - pos.z).length() \
				+ HEIGHT_DETOUR_PENALTY * absf(tree.position.y - pos.y) <= reach:
			return tree
	return best_tree(pos, pos, INF, false)


## Nearest tree within radius that still has a free harvest slot (a tree
## supports as many parallel harvesters as it has wood, max 3); claims a slot
## for the claimer. `walker` is where the claimer actually stands (defaults
## to the search origin) — the walk-path check runs from there.
func claim_nearest_tree(pos: Vector3, radius: float, claimer: Object,
		walker: Vector3 = Vector3.INF) -> TreeResource:
	var start: Vector3 = walker if walker != Vector3.INF else pos
	var tree: TreeResource = best_tree(pos, start, radius, true)
	if tree != null:
		tree.add_claimer(claimer)
	return tree


## Where a worker at `walker` stands to cut `tree`. A thorn bush closes the ground around
## itself, and a hedge has a far side (mission I.5, 2026-12-24): of the cells at its edge the
## nearest one that the worker can walk to, INF when all of them lie beyond the hedge. Every
## other tree is walked to as it stands.
func approach(tree: TreeResource, walker: Vector3) -> Vector3:
	var r: int = tree.blocked_cells() + 1
	if r <= 1 or nav_grid == null:
		return tree.position
	var home: int = nav_grid.island_at(nav_grid.nearest_walkable_cell(nav_grid.world_to_cell(walker)))
	var mid: Vector2i = nav_grid.world_to_cell(tree.position)
	var best: Vector3 = Vector3.INF
	var best_d: float = INF
	for z in range(-r, r + 1):
		for x in range(-r, r + 1):
			# The edge without its corners: they are out of an axe's reach.
			if maxi(absi(x), absi(z)) != r or absi(x) == absi(z):
				continue
			var c: Vector2i = mid + Vector2i(x, z)
			if not nav_grid.is_cell_walkable(c) or nav_grid.island_at(c) != home:
				continue
			var p: Vector3 = nav_grid.cell_to_world(c)
			var d: float = Vector2(p.x - walker.x, p.z - walker.z).length_squared()
			if d < best_d:
				best_d = d
				best = p
	return best


## The bush to start with when the player sends a worker at `walker` to `bush`: the bush
## itself, or, when it stands deep in a hedge, the one nearest to it that can be reached.
func first_bush(bush: TreeResource, walker: Vector3) -> TreeResource:
	if bush.blocked_cells() == 0 or approach(bush, walker) != Vector3.INF:
		return bush
	var best: TreeResource = bush
	var best_d: float = INF
	for tree in _trees_in_buckets(bush.position, FIRST_BUSH_RADIUS):
		if not is_instance_valid(tree) or tree.blocked_cells() == 0 or not tree.is_fellable():
			continue
		var d: float = tree.position.distance_squared_to(bush.position)
		if d < best_d and approach(tree, walker) != Vector3.INF:
			best_d = d
			best = tree
	return best


const FIRST_BUSH_RADIUS: float = 12.0


## True while somebody cuts a thorn bush in the area (Brave._area_retry_hold).
func is_hedge_worked(area: Rect2, poly: PackedVector2Array) -> bool:
	for tree in area_trees(area, poly, true):
		if tree.blocked_cells() > 0:
			tree._prune_claimers()
			if not tree.claimers.is_empty():
				return true
	return false


func release_claim(tree: TreeResource, claimer: Object) -> void:
	if is_instance_valid(tree):
		tree.remove_claimer(claimer)


## Lower bound for the area walk budget so a tree one metre away is not
## rejected over a three-metre detour (mirrors Brave.CHOP_CHAIN_RADIUS).
const AREA_MIN_SEARCH_RADIUS: float = 8.0

## Claims the cheapest-to-reach claimable tree INSIDE the harvest area for
## `claimer`, walking from `walker`. Reuses best_tree wholesale — island check,
## real path verification and the negative-verdict caches all apply unchanged.
##
## The search ORIGIN is the walker, not the area centre: best_tree derives its
## walk budget from `radius` (radius x PATH_RADIUS_FACTOR), so a radius taken
## from the area's own diagonal would cap the walk at a few metres and reject
## every grove that is not already under the worker's feet. With origin ==
## walker the radius spans exactly the distance that has to be walked, and area
## containment is handled by the pre-filtered candidate pool instead. Ranking
## therefore reads "cheapest to reach from here", which also means the worker
## eats into the grove from its own side and re-ranks from the drop-off point
## after every load.
func claim_area_tree(area: Rect2, poly: PackedVector2Array, claimer: Object,
		walker: Vector3, defer_long: bool = false) -> TreeResource:
	var pool: Array[TreeResource] = area_trees(area, poly, true)
	if pool.is_empty():
		return null
	var flat: Vector2 = Vector2(walker.x, walker.z)
	var reach: float = 0.0
	for tree in pool:
		reach = maxf(reach, Vector2(tree.position.x, tree.position.z).distance_to(flat))
	var radius: float = maxf(reach + 1.0, AREA_MIN_SEARCH_RADIUS)
	var tree: TreeResource = best_tree(walker, walker, radius, true, Callable(), pool, defer_long)
	if tree != null:
		tree.add_claimer(claimer)
	return tree


# --- Path-verified tree pick (bug backlog #4) ---------------------------------

## Beeline is only the RANKING of a tree pick — the actual WALK distance
## decides: a tree below a cliff can be beeline-near yet a huge ramp detour
## away. Candidates around `origin` are ranked by beeline + height malus,
## then the best few are verified with a real NavGrid path from `walker`.
## A candidate whose path is roughly its beeline is accepted immediately —
## the typical pick costs ONE cheap find_path (~10-40 us, measured); the
## expensive detour paths (~0.5 ms) only run in blocked layouts, where they
## either find the truly nearest tree or reject walks beyond
## PATH_RADIUS_FACTOR x the search radius (the job then stalls/stops instead
## of luring workers down the cliff).
const HEIGHT_DETOUR_PENALTY: float = 6.0
## Max candidates verified with a real path per pick.
const PATH_CANDIDATES: int = 4
## A path within this factor (+slack) of the beeline counts as direct.
const PATH_ACCEPT_FACTOR: float = 1.35
const PATH_ACCEPT_SLACK: float = 2.0
## Finite search radius: walks longer than this x radius are rejected.
const PATH_RADIUS_FACTOR: float = 1.5

## Negative path verdicts are cached briefly so stuck workers do not re-run
## the SAME expensive A* over and over (Seenland: the beeline-nearest trees
## sit across the lake — the walk check is a multi-ms around-the-lake A*
## every time). Keyed by walker bucket (8x8 cells) + tree cell. Positive
## verdicts are never cached.
const VERDICT_TOO_FAR: int = 1     # path exists but is beyond max_walk
const VERDICT_NO_PATH: int = 2     # A* found no path at all
## Walk distance barely changes with transient blockades -> plain TTL.
const VERDICT_TOO_FAR_TTL_MS: int = 5000
## "No path" CAN be a transient blockade (construction footprint) -> short
## TTL and instant invalidation on any walkability change (change_version).
const VERDICT_NO_PATH_TTL_MS: int = 1500
const VERDICT_CACHE_MAX: int = 4096
const VERDICT_BUCKET_SHIFT: int = 3

var _verdict_cache: Dictionary[Vector4i, Array] = {}

## Telemetry for the benchmarks (pattern: Unit.dbg_plan_*) — pure counters.
static var dbg_best_tree_calls: int = 0
static var dbg_best_tree_paths: int = 0
static var dbg_best_tree_us: int = 0


# Long AI grove walks use the same path worker as movement. Only cells
# cross threads. The next area retry rechecks claims, islands and walk budget.
const GROVE_MAX_PENDING: int = 12
var _grove_request: int = 0
var _grove_pending: Dictionary[int, Vector4i] = {}
var _grove_lengths: Dictionary[Vector4i, Array] = {}


func _grove_length(start: Vector2i, goal: Vector3, now: int) -> float:
	var end: Vector2i = nav_grid.world_to_cell(goal)
	var key: Vector4i = Vector4i(start.x, start.y, end.x, end.y)
	var cached: Array = _grove_lengths.get(key, [])
	if not cached.is_empty() and now < cached[1] and cached[2] == nav_grid.solidity_version:
		return cached[0]
	if _grove_pending.size() < GROVE_MAX_PENDING and not _grove_pending.values().has(key):
		_grove_request += 1
		_grove_pending[_grove_request] = key
		_grove_lengths[key] = [-1.0, now + 1500, nav_grid.solidity_version, Vector2(goal.x, goal.z)]
		nav_grid.path_worker.submit_request(get_instance_id(), _grove_request, start, end)
		dbg_best_tree_paths += 1
	return -1.0


func apply_grove_path(request: int, cells: PackedVector2Array) -> void:
	if not _grove_pending.has(request):
		return
	var key: Vector4i = _grove_pending[request]
	_grove_pending.erase(request)
	var entry: Array = _grove_lengths[key]
	var length: float = INF if cells.is_empty() else 0.0
	for i in range(1, cells.size()):
		# As in NavGrid.find_path, finish at the exact tree if no snap was needed.
		if i == cells.size() - 1 and cells[i] == Vector2(key.z, key.w):
			var prev: Vector2 = (cells[i - 1] + Vector2(0.5, 0.5)) * TerrainData.CELL_SIZE
			length += prev.distance_to(entry[3])
		else:
			length += cells[i - 1].distance_to(cells[i]) * TerrainData.CELL_SIZE
	entry[0] = length
	entry[1] = Time.get_ticks_msec() + VERDICT_NO_PATH_TTL_MS
	if _grove_lengths.size() >= 256:
		for k in _grove_lengths.keys():
			if _grove_lengths[k][0] >= 0.0 and _grove_lengths[k][1] <= Time.get_ticks_msec():
				_grove_lengths.erase(k)


## Best tree around `origin` (site/search centre) for a walker standing at
## `walker`. `filter` (optional) may veto candidates (e.g. enemies nearby).
## `candidates` (optional) is a pre-filtered pool searched INSTEAD of the whole
## registry — area orders hand in the bucket-indexed trees inside their
## rectangle, which keeps the per-pick cost proportional to the area rather
## than to the tree count.
func best_tree(origin: Vector3, walker: Vector3, radius: float,
		claimable_only: bool, filter: Callable = Callable(),
		candidates: Array[TreeResource] = [], defer_long: bool = false) -> TreeResource:
	var t0: int = Time.get_ticks_usec()
	var result: TreeResource = _best_tree_inner(origin, walker, radius,
		claimable_only, filter, candidates, defer_long)
	dbg_best_tree_calls += 1
	dbg_best_tree_us += Time.get_ticks_usec() - t0
	return result


func _best_tree_inner(origin: Vector3, walker: Vector3, radius: float,
		claimable_only: bool, filter: Callable = Callable(),
		candidates: Array[TreeResource] = [], defer_long: bool = false) -> TreeResource:
	var flat_origin: Vector2 = Vector2(origin.x, origin.z)
	var scored: Array = []   # [score, tree] pairs
	# An empty pool means "the whole registry" — the default for every caller
	# that does not restrict the search to an area.
	var pool: Array[TreeResource] = candidates if not candidates.is_empty() else trees
	if candidates.is_empty() and radius != INF:
		pool = _trees_in_buckets(origin, radius)   # perf 2026-12-07: not the whole map
	# The walker's island once, not per tree (same_island snaps both ends alike).
	var walker_island: int = -1
	if nav_grid != null:
		walker_island = nav_grid.island_at(nav_grid.nearest_walkable_cell(nav_grid.world_to_cell(walker)))
	for tree in pool:
		if not is_instance_valid(tree) or tree.felled_flag:
			continue
		if claimable_only and not tree.can_claim():
			continue
		if not claimable_only and not tree.is_wood_tree():
			continue
		var d: float = Vector2(tree.position.x, tree.position.z).distance_to(flat_origin)
		if d > radius:
			continue
		if nav_grid != null and tree.blocked_cells() > 0:
			if walker_island < 0 or approach(tree, walker) == Vector3.INF:
				continue   # a bush beyond its hedge
		elif nav_grid != null and (walker_island < 0 or nav_grid.island_at(
				nav_grid.nearest_walkable_cell(nav_grid.world_to_cell(tree.position))) != walker_island):
			continue   # unreachable outright (no ramp connects at all)
		var score: float = d + HEIGHT_DETOUR_PENALTY * absf(tree.position.y - origin.y)
		scored.append([score, tree])
	if scored.is_empty():
		return null
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# The filter (e.g. "no enemy near", a radius query each) runs lazily in rank order
	# below, so only the top candidates pay for it (perf 2026-12-07: in a battle the
	# upgrade crews filtered hundreds of trees per search). Same pick as filtering first.
	# Unbounded searches (AI expansion anchor) skip the path verification:
	# cross-map A* on big maps costs milliseconds per candidate, and a rough
	# malus-ranked anchor is all the caller needs there. Workers always search
	# with a finite radius and get the exact walk check below.
	if nav_grid == null or radius == INF:
		for pair in scored:
			if not filter.is_valid() or filter.call(pair[1]):
				return pair[1]
		return null
	var flat_walker: Vector2 = Vector2(walker.x, walker.z)
	var max_walk: float = radius * PATH_RADIUS_FACTOR
	var best: TreeResource = null
	var best_len: float = INF
	var now: int = Time.get_ticks_msec()
	var nav_version: int = nav_grid.change_version
	var walker_bucket: Vector2i = nav_grid.world_to_cell(walker)
	walker_bucket = Vector2i(walker_bucket.x >> VERDICT_BUCKET_SHIFT,
		walker_bucket.y >> VERDICT_BUCKET_SHIFT)
	# Cached negatives are skipped WITHOUT an A* and the list moves on to the
	# next candidate — the budget of PATH_CANDIDATES counts real A* runs only
	# (otherwise a handful of across-the-lake trees would eat every slot and
	# hide perfectly reachable trees further down the ranking).
	var paths_run: int = 0
	var idx: int = 0
	while idx < scored.size() and paths_run < PATH_CANDIDATES:
		var tree: TreeResource = scored[idx][1]
		idx += 1
		if filter.is_valid() and not filter.call(tree):
			continue
		var tree_cell: Vector2i = _tree_cells.get(tree, Vector2i(-1, -1))
		var key: Vector4i = Vector4i(walker_bucket.x, walker_bucket.y,
			tree_cell.x, tree_cell.y)
		var cached: Array = _verdict_cache.get(key, [])
		if not cached.is_empty():
			var fresh: bool = now < int(cached[1]) and (int(cached[0]) == VERDICT_TOO_FAR
				or int(cached[2]) == nav_version)
			if fresh:
				continue   # known-bad, no A* needed
			_verdict_cache.erase(key)
		paths_run += 1
		var goal: Vector3 = approach(tree, walker)
		var length: float
		if defer_long and nav_grid.path_worker != null and walker.distance_squared_to(goal) > 24.0 * 24.0:
			length = _grove_length(nav_grid.world_to_cell(walker), goal, now)
			if length < 0.0:
				return best   # pending, never fall back to a synchronous long A*
		else:
			dbg_best_tree_paths += 1
			var path: PackedVector3Array = nav_grid.find_path(walker, goal)
			length = INF if path.is_empty() else _path_length(path)
		if length == INF:
			_cache_verdict(key, VERDICT_NO_PATH, now + VERDICT_NO_PATH_TTL_MS, nav_version)
			continue
		if length > max_walk:
			# Legal but absurdly far on foot — not worth the walk.
			_cache_verdict(key, VERDICT_TOO_FAR, now + VERDICT_TOO_FAR_TTL_MS, nav_version)
			continue
		var beeline: float = Vector2(tree.position.x, tree.position.z).distance_to(flat_walker)
		if length <= beeline * PATH_ACCEPT_FACTOR + PATH_ACCEPT_SLACK:
			return tree   # direct enough — no need to check the rest
		if length < best_len:
			best_len = length
			best = tree
	return best


func _cache_verdict(key: Vector4i, verdict: int, expiry_ms: int, nav_version: int) -> void:
	# Lazy prune: the cache is purely advisory — dropping it wholesale on
	# overflow is cheaper than bookkeeping and self-heals within one TTL.
	if _verdict_cache.size() >= VERDICT_CACHE_MAX:
		_verdict_cache.clear()
	_verdict_cache[key] = [verdict, expiry_ms, nav_version]


static func _path_length(path: PackedVector3Array) -> float:
	var total: float = 0.0
	for i in range(1, path.size()):
		total += Vector2(path[i].x - path[i - 1].x, path[i].z - path[i - 1].z).length()
	return total


## Takes one unit of wood from the tree (the tree drops a growth stage). When
## the last unit is taken the tree is deregistered and freed. Callers must
## re-validate their reference right after this call.
func harvest_tree(tree: TreeResource) -> int:
	if tree == null or not is_instance_valid(tree) or tree.felled_flag:
		return 0
	var wood: int = tree.harvest_one()
	if wood > 0 and is_inside_tree():
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null:
			audio.play_sfx(&"wood_chop", tree.position, 250)
	if tree.felled_flag:
		_remove_tree(tree)
	return wood


## A site worker clears `tree` off the plot (2026-12-22): one unit of wood like
## harvest_tree, and what holds none (a young fern, a sapling) goes with this one stroke.
## Callers re-validate their reference.
func clear_tree(tree: TreeResource) -> int:
	if tree == null or not is_instance_valid(tree) or tree.felled_flag:
		return 0
	if tree.wood_yield() > 0:
		return harvest_tree(tree)
	return fell_tree(tree)


## An animal eats one unit of wood off the tree before a birth (user spec 2026-12-21,
## AnimalManager): like harvest_tree, but without the chopping sound and without
## yielding the wood to anyone. The tree drops a growth stage; its last wood removes it.
## A plague animal eats `bites` = 2 (user spec 2026-12-22), or what is left of it.
## Returns the wood eaten (0: nothing to eat, burning or gone). Callers re-validate.
func browse_tree(tree: TreeResource, bites: int = 1) -> int:
	if tree == null or not is_instance_valid(tree) or tree.felled_flag or tree.is_burning():
		return 0
	var wood: int = 0
	for i in range(bites):
		wood += tree.harvest_one()   # 0 once it is felled
	if tree.felled_flag:
		_remove_tree(tree)
	return wood


## Fells a tree with one blow (the Genesis golem, 2026-11-17): returns its whole
## current yield and removes it. 0 for a tree that is already gone and for magic thorns,
## which no blow fells.
func fell_tree(tree: TreeResource) -> int:
	if tree == null or not is_instance_valid(tree) or tree.felled_flag or tree.is_ram_only():
		return 0
	var wood: int = tree.wood_yield()
	if is_inside_tree():
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null:
			audio.play_sfx(&"wood_chop", tree.position, 250)
	tree.felled_flag = true
	_remove_tree(tree)
	return wood


## A flak bolt strikes the tree (user spec 2026-12-12): it drops one growth
## stage WITHOUT yielding wood; on its last stage (1 wood, or a sapling) it is
## felled and removed. A fern goes at once, whatever its stage (user spec 2026-12-22).
## Magic thorns stop the bolt like any bush and stay whole.
## Burning or already felled trees are ignored. Returns true when the tree was hit (callers must re-validate their reference afterwards).
func damage_tree(tree: TreeResource) -> bool:
	if tree == null or not is_instance_valid(tree) or tree.felled_flag or tree.is_burning():
		return false
	if is_inside_tree():
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null:
			audio.play_sfx(&"wood_chop", tree.position, 250)
	if tree.is_ram_only():
		return true
	if tree.stage > 1 and not tree.is_undergrowth():
		tree.set_stage(tree.stage - 1)
	else:
		tree.felled_flag = true
		_remove_tree(tree)
	return true


## Standing trees whose cell lies in the flat box around a->b grown by `margin`
## (the flak bolt's line test, 2026-12-12). Cell-indexed: a short bolt step
## touches only a handful of cells instead of whole position buckets.
func trees_along(a: Vector3, b: Vector3, margin: float) -> Array[TreeResource]:
	var out: Array[TreeResource] = []
	var x0: int = int(floorf((minf(a.x, b.x) - margin) / TerrainData.CELL_SIZE))
	var x1: int = int(floorf((maxf(a.x, b.x) + margin) / TerrainData.CELL_SIZE))
	var z0: int = int(floorf((minf(a.z, b.z) - margin) / TerrainData.CELL_SIZE))
	var z1: int = int(floorf((maxf(a.z, b.z) + margin) / TerrainData.CELL_SIZE))
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var tree: TreeResource = _occupied.get(Vector2i(cx, cz), null)
			if tree != null and is_instance_valid(tree) and not tree.felled_flag:
				out.append(tree)
	return out


## Deregisters a tree (registry, cell index) and frees the node. Used by
## harvesting, burning down and the tornado.
func _remove_tree(tree: TreeResource) -> void:
	if tree.keeper != self:
		return
	tree.keeper = null
	tree.growing = false   # drops off the list of the growing with its next turn
	_burning.erase(tree)
	_count_in_region(tree, -1)
	trees.erase(tree)
	version += 1
	if tree.is_undergrowth():
		_fern_count -= 1
	var bucket: Vector2i = _pos_bucket(tree.position)
	if _pos_buckets.has(bucket):
		_pos_buckets[bucket].erase(tree)
		if _pos_buckets[bucket].is_empty():
			_pos_buckets.erase(bucket)
	var c: Vector2i = _tree_cells.get(tree, Vector2i(-1, -1))
	_tree_cells.erase(tree)
	if c.x >= 0:
		_occupied.erase(c)
		_set_blocking(tree, c, false)
	if tree.is_inside_tree():
		tree.queue_free()
	else:
		tree.free()


# --- Forester queries (phase 7d) --------------------------------------------

## Number of standing trees (no undergrowth) whose cell lies within `radius` (Chebyshev
## cells) of `center` cell — the forester's local density readout.
func trees_in_area(center: Vector2i, radius: int) -> int:
	var count: int = 0
	for z in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			var tree: TreeResource = _occupied.get(Vector2i(x, z), null)
			if tree != null and tree.is_wood_tree():
				count += 1
	return count


## True when a sapling may be planted on `cell`: walkable (excludes water,
## steep ground and building footprints), free of trees and with no tree within
## `spacing` cells (forester plantings may pack denser than the wild MIN_SPACING; a fern
## only keeps its own cell).
func can_plant_at(cell: Vector2i, spacing: int) -> bool:
	if nav_grid == null or not nav_grid.is_cell_free_ground(cell):
		return false
	if _occupied.has(cell):
		return false
	if terrain_data != null and terrain_data.is_scorched(cell):
		return false   # burnt ground takes no sapling
	for dz in range(-spacing, spacing + 1):
		for dx in range(-spacing, spacing + 1):
			var other: TreeResource = _occupied.get(cell + Vector2i(dx, dz), null)
			if other != null and not other.is_undergrowth():
				return false
	return true


# --- Fire & tornado (phase 7d) ----------------------------------------------

## Ignites every standing tree within `radius` (world XZ) — fire spells and
## lava call this. Returns how many trees were freshly set alight. A magic thorn bush only
## shows the fire for a moment (TreeResource.ignite) and does not count.
func ignite_in_radius(pos: Vector3, radius: float) -> int:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	var count: int = 0
	for tree in _trees_in_buckets(pos, radius):
		if not is_instance_valid(tree) or tree.felled_flag or tree.is_burning():
			continue
		if Vector2(tree.position.x, tree.position.z).distance_to(flat) <= radius:
			tree.ignite()
			if tree.is_burning():
				count += 1
	return count


## One flame burst of a fire ram on the magic thorns within `radius`: every bush loses a stage
## or catches fire (TreeResource.sear), once per burst — `struck` holds the instance ids the
## running burst already hit (FireRam._burst_struck). Returns how many bushes it hit.
func sear_in_radius(pos: Vector3, radius: float, struck: Dictionary) -> int:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	var count: int = 0
	for tree in _trees_in_buckets(pos, radius):
		if not is_instance_valid(tree) or not tree.is_ram_only() or tree.felled_flag \
				or tree.is_burning() or struck.has(tree.get_instance_id()):
			continue
		if Vector2(tree.position.x, tree.position.z).distance_to(flat) <= radius:
			struck[tree.get_instance_id()] = true
			tree.sear()
			count += 1
	return count


## Standing thorn bushes of both kinds within `radius` of `pos` that are not yet burning down,
## the nearest to `from` first (the fire ram's burn order).
func thorns_near(pos: Vector3, radius: float, from: Vector3) -> Array[TreeResource]:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	var scored: Array = []   # [squared distance to `from`, tree] pairs
	for tree in _trees_in_buckets(pos, radius):
		if not is_instance_valid(tree) or not tree.is_thorn() or tree.felled_flag or tree.is_burning():
			continue
		var at: Vector2 = Vector2(tree.position.x, tree.position.z)
		if at.distance_to(flat) <= radius:
			scored.append([at.distance_squared_to(Vector2(from.x, from.z)), tree])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array[TreeResource] = []
	for pair in scored:
		out.append(pair[1])
	return out


## Destroys every standing tree within `radius` (world XZ) outright — the
## tornado shreds trees (no wood, no burn).
## Drowns every tree inside `rect` that the sea now covers and returns how many
## were lost. Called after a terrain deformation (phase 10a) — a flooded tree
## goes under instead of standing in the sea. Water is defined by the sea level
## alone; there is no modelled depth.
func remove_flooded(rect: Rect2i) -> int:
	if terrain_data == null:
		return 0
	var lost: int = 0
	for tree in trees_in_rect(rect):
		if not is_instance_valid(tree):
			continue
		var c: Vector2i = Vector2i(
			int(floor(tree.position.x / TerrainData.CELL_SIZE)),
			int(floor(tree.position.z / TerrainData.CELL_SIZE)))
		if not rect.has_point(c):
			continue
		if terrain_data.get_height(tree.position.x, tree.position.z) \
				> TerrainData.SEA_LEVEL + Unit.WATER_EPS:
			continue
		_remove_tree(tree)
		lost += 1
	return lost


func destroy_in_radius(pos: Vector3, radius: float) -> void:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	for tree in _trees_in_buckets(pos, radius):
		if not is_instance_valid(tree):
			continue
		if Vector2(tree.position.x, tree.position.z).distance_to(flat) <= radius:
			_remove_tree(tree)


## Uproots every tree within `radius`: removes them and returns one entry per
## tree {position, wood} (wood = its current yield) so the caller can whirl each
## one away (the tornado turns them into flying wood — saplings carry 0 wood). Magic thorns
## hold their ground.
func uproot_in_radius(pos: Vector3, radius: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var flat: Vector2 = Vector2(pos.x, pos.z)
	for tree in _trees_in_buckets(pos, radius):
		if not is_instance_valid(tree) or tree.is_ram_only():
			continue
		if Vector2(tree.position.x, tree.position.z).distance_to(flat) <= radius:
			out.append({"position": tree.position, "wood": tree.wood_yield()})
			_remove_tree(tree)
	return out
