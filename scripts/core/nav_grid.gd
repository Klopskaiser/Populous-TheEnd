class_name NavGrid extends RefCounted

## Grid-based pathfinding on top of TerrainData, wrapping AStarGrid2D.
##
## No NavMesh: after a terrain deformation only the affected cells are
## re-evaluated (update_region), which makes the Landbridge spell trivial and
## keeps everything headless-testable. Building footprints are blocked via
## fill_solid_region() and survive terrain-driven region updates.

## Max ring distance when snapping an unwalkable target to the nearest
## walkable cell (covers e.g. a click into the middle of a lake).
const MAX_SNAP_RADIUS: int = 32

var terrain: TerrainData = null

## Phase 8.1 (Stufe A): when set, every unit-grid solidity change is mirrored to
## the off-main-thread PathWorker as a compact delta. NavGrid stays the single
## source of truth; the worker only holds a private clone. Null → fully
## synchronous (tests, headless, A/B fallback).
var path_worker: PathWorker = null

var _astar: AStarGrid2D = AStarGrid2D.new()
var _building_cells: Dictionary[Vector2i, bool] = {}  # cells blocked by buildings
## Reserved footprint cells that stay WALKABLE (user report 2026-12-11): a bare
## construction plot that is still being graded. It holds the plot against other
## buildings (is_cell_blocked_by_building) but units — the graders above all — walk
## across it like open ground. Subset of _building_cells.
var _open_plot_cells: Dictionary[Vector2i, bool] = {}
## Flat walkability mirror of the unit grid (index = z * size + x, 1 =
## walkable): the C2 movement kernels check their steps against this without
## an AStarGrid2D object call per unit. Maintained by update_region — the
## single solidity writer (fill_solid_region funnels through it).
var walkable_map: PackedByteArray = PackedByteArray()
## Second grid for wide vehicles (siege engine, phase 7f): a cell is passable
## only when at least one fully walkable 2x2 block contains it — 1-cell gaps
## and narrow ledges stay closed to vehicles. Derived from the unit grid on
## every update.
var _vehicle_astar: AStarGrid2D = AStarGrid2D.new()
## Cells occupied by PARKED (unmanned, stationary) vehicles — refcounted so
## overlapping footprints stack. Only the vehicle grid honours these, so OTHER
## vehicles path around a parked hulk instead of shoving through it (user
## report); pedestrians and the pedestrian-only PathWorker are unaffected.
var _vehicle_obstacles: Dictionary[Vector2i, int] = {}
## Lava avoidance (user spec 2026-12-07): cells under molten lava stay WALKABLE
## but cost Balance.LAVA_PATH_WEIGHT times as much to enter, on the unit grid,
## the vehicle grid and the PathWorker clone alike — so A* takes any reasonable
## detour and only crosses the lava when there is no other way to the goal.
## Refcount per cell (index = z * size + x): overlapping lava bodies stack.
## Written only by the lava bodies via replace_hazard_cells (LavaCommon).
var _hazard: PackedInt32Array = PackedInt32Array()
## Bumped whenever a cell turns hazardous or safe again. Walking units compare
## it against the version they last checked their route at (Unit._advance_path)
## and only then look ahead for lava — no per-step cost while nothing changes.
var hazard_version: int = 0
## Swim grid (user spec 2026-12-12, the lamia swims): like the unit grid, but open
## water is passable too — only cliffs, building footprints and the void stay
## closed. Built on the first swimmer's request (most games have none) and from
## then on kept in step by update_region, the single solidity writer.
var _swim_astar: AStarGrid2D = null


func _init(p_terrain: TerrainData) -> void:
	terrain = p_terrain
	walkable_map.resize(terrain.size * terrain.size)
	_hazard.resize(terrain.size * terrain.size)
	_astar.region = Rect2i(0, 0, terrain.size, terrain.size)
	_astar.cell_size = Vector2(TerrainData.CELL_SIZE, TerrainData.CELL_SIZE)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	_vehicle_astar.region = _astar.region
	_vehicle_astar.cell_size = _astar.cell_size
	_vehicle_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_vehicle_astar.update()
	update_region(Rect2i(0, 0, terrain.size, terrain.size))


# --- Cell <-> world conversion ------------------------------------------------

func world_to_cell(pos: Vector3) -> Vector2i:
	return Vector2i(
		clampi(int(floor(pos.x / TerrainData.CELL_SIZE)), 0, terrain.size - 1),
		clampi(int(floor(pos.z / TerrainData.CELL_SIZE)), 0, terrain.size - 1))


## World position of a cell centre, with Y from the terrain heightmap.
func cell_to_world(cell: Vector2i) -> Vector3:
	var wx: float = (float(cell.x) + 0.5) * TerrainData.CELL_SIZE
	var wz: float = (float(cell.y) + 0.5) * TerrainData.CELL_SIZE
	return Vector3(wx, terrain.get_height(wx, wz), wz)


# --- Pathfinding ---------------------------------------------------------------

## Finds a path between two world positions. Unwalkable start/target cells are
## snapped to the nearest walkable cell. Returns an empty array if no path
## exists (e.g. target on a separate landmass) — unless `allow_partial` is set
## (attack-move waves, phase 8.2): then the path ends at the closest REACHABLE
## cell toward the target instead of failing.
func find_path(from: Vector3, to: Vector3, allow_partial: bool = false) -> PackedVector3Array:
	var result: PackedVector3Array = PackedVector3Array()
	var from_cell: Vector2i = nearest_walkable_cell(world_to_cell(from))
	var target_cell: Vector2i = world_to_cell(to)
	var to_cell: Vector2i = nearest_walkable_cell(target_cell)
	if from_cell.x < 0 or to_cell.x < 0:
		return result
	var id_path: Array[Vector2i] = _astar.get_id_path(from_cell, to_cell, allow_partial)
	if id_path.is_empty():
		return result
	for cell in id_path:
		result.append(cell_to_world(cell))
	# If the exact click point lies inside the reached target cell, end the
	# path there instead of at the cell centre (a partial path may end
	# elsewhere — only rewrite when the target cell was actually reached).
	if to_cell == target_cell and id_path[id_path.size() - 1] == to_cell:
		result[result.size() - 1] = Vector3(to.x, terrain.get_height(to.x, to.z), to.z)
	return result


func is_cell_walkable(cell: Vector2i) -> bool:
	return terrain.in_bounds(cell) and not _astar.is_point_solid(cell)


# --- Islands (connected components) ----------------------------------------------

## Two world positions share an island when they are mutually reachable on
## foot — an O(1) reachability prefilter for target choosers (trees, piles,
## delivery buildings), so braves stop picking beeline-near but blocked
## targets below cliffs. Labels refresh lazily after walkability changes, at
## most once per ISLAND_REFRESH_MS (briefly stale labels self-heal).
const ISLAND_REFRESH_MS: int = 1000

## Island labels as horizontal RUNS of walkable cells (perf 2026-12-07): per row
## the runs [start, end) in x, their island label, and where each row's runs
## begin (_row_first[z] .. _row_first[z + 1]). A per-cell flood fill over the
## 432 maps took 40-70 ms in GDScript and ran every second while a golem
## trampled; the runs are found with the native find() and joined row to row,
## so the work scales with the number of runs (a few per row), not with cells.
var _run_start: PackedInt32Array = PackedInt32Array()
var _run_end: PackedInt32Array = PackedInt32Array()
var _run_label: PackedInt32Array = PackedInt32Array()
var _row_first: PackedInt32Array = PackedInt32Array()
var _islands_dirty: bool = true
var _islands_computed_ms: int = 0

## Monotonic walkability-change counter (bumped by every update_region).
## Consumers use it to invalidate cached reachability verdicts the moment the
## grid changes (e.g. TreeManager.best_tree's negative-path cache).
var change_version: int = 0
## Only changes when paths on the unit grid can actually change.
var solidity_version: int = 0

## Telemetry for the benchmarks (pattern: Unit.dbg_plan_*) — pure counters.
static var dbg_island_fills: int = 0
static var dbg_island_us: int = 0


## The next reachability question sees the grid as it is now, not up to
## ISLAND_REFRESH_MS old. For rare moments when somebody stands on ground that has only
## just opened and must be able to walk off at once (PrisonCage, 2026-12-22).
func refresh_islands() -> void:
	if _islands_dirty:
		_islands_computed_ms = -ISLAND_REFRESH_MS


func same_island(a: Vector3, b: Vector3) -> bool:
	var ia: int = island_at(nearest_walkable_cell(world_to_cell(a)))
	return ia >= 0 and ia == island_at(nearest_walkable_cell(world_to_cell(b)))


func island_at(cell: Vector2i) -> int:
	if cell.x < 0 or not terrain.in_bounds(cell):
		return -1
	_ensure_islands()
	# Binary search for the run of this row that could hold cell.x.
	var lo: int = _row_first[cell.y]
	var hi: int = _row_first[cell.y + 1] - 1
	while lo <= hi:
		var mid: int = (lo + hi) >> 1
		if cell.x < _run_start[mid]:
			hi = mid - 1
		elif cell.x >= _run_end[mid]:
			lo = mid + 1
		else:
			return _run_label[mid]
	return -1


## Labels the walkable grid's connected components (4-connected — matching
## DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES, where a diagonal never connects cells
## that are not already 4-connected). Reads walkable_map, the byte mirror of
## the A* solidity that update_region keeps in lockstep.
func _ensure_islands() -> void:
	if not _islands_dirty:
		return
	var now: int = Time.get_ticks_msec()
	if not _row_first.is_empty() and now - _islands_computed_ms < ISLAND_REFRESH_MS:
		return
	_islands_dirty = false
	_islands_computed_ms = now
	var t0: int = Time.get_ticks_usec()
	dbg_island_fills += 1
	var size: int = terrain.size
	var starts: PackedInt32Array = PackedInt32Array()
	var ends: PackedInt32Array = PackedInt32Array()
	var row_first: PackedInt32Array = PackedInt32Array()
	row_first.resize(size + 1)
	var parent: PackedInt32Array = PackedInt32Array()
	var walk: PackedByteArray = walkable_map
	var prev_a: int = 0   # previous row's runs: [prev_a, prev_b)
	var prev_b: int = 0
	for z in range(size):
		var row: PackedByteArray = walk.slice(z * size, (z + 1) * size)
		var first: int = starts.size()
		row_first[z] = first
		var x: int = row.find(1)
		var k: int = prev_a
		while x >= 0:
			var e: int = row.find(0, x)
			if e < 0:
				e = size
			var r: int = starts.size()
			starts.append(x)
			ends.append(e)
			parent.append(r)
			# Join every run of the row above that overlaps [x, e) (shares a column).
			while k < prev_b and ends[k] <= x:
				k += 1
			var j: int = k
			while j < prev_b and starts[j] < e:
				var ra: int = _uf_find(parent, r)
				var rb: int = _uf_find(parent, j)
				if ra != rb:
					parent[maxi(ra, rb)] = mini(ra, rb)
				j += 1
			if e >= size:
				break
			x = row.find(1, e)
		prev_a = first
		prev_b = starts.size()
	row_first[size] = starts.size()
	# Dense labels 0..n-1 in scan order (the first cell of an island names it).
	var labels: PackedInt32Array = PackedInt32Array()
	labels.resize(starts.size())
	var next_id: int = 0
	for r in range(starts.size()):
		var root: int = _uf_find(parent, r)
		if root == r:
			labels[r] = next_id
			next_id += 1
		else:
			labels[r] = labels[root]   # root < r: already labelled
	_run_start = starts
	_run_end = ends
	_run_label = labels
	_row_first = row_first
	dbg_island_us += Time.get_ticks_usec() - t0


## The cell of island `island` nearest to `cell` (straight-line distance) — where an
## attack-move toward ANOTHER island ends. A* with allow_partial finds that shore too,
## but only after exploring the whole island, per unit (perf 2026-12-07: a wave of 400
## re-ordered every 4 s kept the path thread busy for seconds). Walks the island's runs,
## a few per row. (-1, -1) when the island has no cell.
func nearest_cell_on_island(island: int, cell: Vector2i) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	if island < 0:
		return best
	_ensure_islands()
	var best_d: int = 9223372036854775807
	for z in range(terrain.size):
		var dz: int = z - cell.y
		var dz2: int = dz * dz
		if dz2 >= best_d:
			if dz > 0:
				break   # every further row is farther still
			continue
		for r in range(_row_first[z], _row_first[z + 1]):
			if _run_label[r] != island:
				continue
			var x: int = clampi(cell.x, _run_start[r], _run_end[r] - 1)
			var d: int = (x - cell.x) * (x - cell.x) + dz2
			if d < best_d:
				best_d = d
				best = Vector2i(x, z)
	return best


static func _uf_find(parent: PackedInt32Array, i: int) -> int:
	var root: int = i
	while parent[root] != root:
		root = parent[root]
	while parent[i] != root:
		var nxt: int = parent[i]
		parent[i] = root
		i = nxt
	return root


## True when the cell is reserved by a building footprint (steep-but-empty
## cells are not "blocked" in this sense — they can be flattened).
func is_cell_blocked_by_building(cell: Vector2i) -> bool:
	return _building_cells.has(cell)


## Nearest walkable cell via outward ring search; (-1, -1) if none in range.
## The entry clamp is RADIAL (phase 10j): on a disc the rectangle corners lie
## further from land than MAX_SNAP_RADIUS reaches.
func nearest_walkable_cell(cell: Vector2i) -> Vector2i:
	cell = TerrainData.clamp_cell_into_disc(cell, terrain.size)
	if not _astar.is_point_solid(cell):
		return cell
	for radius in range(1, MAX_SNAP_RADIUS + 1):
		var best: Vector2i = Vector2i(-1, -1)
		var best_dist: float = INF
		for candidate in _ring_cells(cell, radius):
			if not terrain.in_bounds(candidate):
				continue
			if _astar.is_point_solid(candidate):
				continue
			var d: float = Vector2(candidate - cell).length_squared()
			if d < best_dist:
				best_dist = d
				best = candidate
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


func _ring_cells(center: Vector2i, radius: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for dx in range(-radius, radius + 1):
		cells.append(center + Vector2i(dx, -radius))
		cells.append(center + Vector2i(dx, radius))
	for dz in range(-radius + 1, radius):
		cells.append(center + Vector2i(-radius, dz))
		cells.append(center + Vector2i(radius, dz))
	return cells


# --- Walkability updates --------------------------------------------------------

## Re-reads walkability of all cells in the rect from TerrainData (call with the
## Rect2i returned by TerrainData.raise_area after a deformation).
func update_region(rect: Rect2i) -> void:
	change_version += 1
	var r: Rect2i = rect.intersection(Rect2i(0, 0, terrain.size, terrain.size))
	var delta_cells: PackedInt32Array = PackedInt32Array()
	var delta_solids: PackedByteArray = PackedByteArray()
	var changed: Rect2i
	var initial: bool = change_version == 1
	for z in range(r.position.y, r.position.y + r.size.y):
		for x in range(r.position.x, r.position.x + r.size.x):
			var cell: Vector2i = Vector2i(x, z)
			var solid: bool = (_building_cells.has(cell) and not _open_plot_cells.has(cell)) \
				or not terrain.is_walkable(cell)
			if not initial:
				if _astar.is_point_solid(cell) == solid:
					continue
				changed = changed.merge(Rect2i(cell, Vector2i.ONE)) if changed.has_area() else Rect2i(cell, Vector2i.ONE)
			_astar.set_point_solid(cell, solid)
			walkable_map[z * terrain.size + x] = 0 if solid else 1
			if path_worker != null:
				delta_cells.append(z * terrain.size + x)
				delta_solids.append(1 if solid else 0)
	# A submerged cliff may change for swimmers alone. Vehicle clearance
	# and island connectivity depend only on actual unit solidity changes.
	if _swim_astar != null:
		_refresh_swim_region(r)
	if not initial and not changed.has_area():
		return
	solidity_version += 1
	_refresh_vehicle_region(r if initial else changed)
	_islands_dirty = true
	# Mirror the unit-grid change to the worker AFTER the local grid is updated,
	# so the worker's clone converges to the same state (FIFO-ordered vs. later
	# path requests). The vehicle grid stays main-thread only (siege pathing is
	# synchronous and rare — not routed through the worker in Stufe A).
	if path_worker != null and delta_cells.size() > 0:
		path_worker.push_delta(delta_cells, delta_solids)


## Full unit-grid solidity snapshot (index = z * size + x, 1 = solid) used to
## seed a fresh PathWorker clone so it starts perfectly in sync.
func solid_snapshot() -> PackedByteArray:
	var snap: PackedByteArray = PackedByteArray()
	snap.resize(terrain.size * terrain.size)
	for z in range(terrain.size):
		for x in range(terrain.size):
			snap[z * terrain.size + x] = 1 if _astar.is_point_solid(Vector2i(x, z)) else 0
	return snap


# --- Swimmers (the lamia, user spec 2026-12-12) -----------------------------------

## A swimmer may enter the cell: walkable ground or open water, no footprint.
func is_cell_swimmable(cell: Vector2i) -> bool:
	_ensure_swim_grid()
	return terrain.in_bounds(cell) and not _swim_astar.is_point_solid(cell)


## find_path for swimmers: same contract, on the swim grid (water is passable).
## Start and target snap to the nearest swimmable cell; there are no islands to a
## swimmer, so only cliffs and buildings can make a target unreachable.
func find_swim_path(from: Vector3, to: Vector3, allow_partial: bool = false) -> PackedVector3Array:
	_ensure_swim_grid()
	var result: PackedVector3Array = PackedVector3Array()
	var from_cell: Vector2i = _nearest_swim_cell(world_to_cell(from))
	var target_cell: Vector2i = world_to_cell(to)
	var to_cell: Vector2i = _nearest_swim_cell(target_cell)
	if from_cell.x < 0 or to_cell.x < 0:
		return result
	var id_path: Array[Vector2i] = _swim_astar.get_id_path(from_cell, to_cell, allow_partial)
	if id_path.is_empty():
		return result
	for cell in id_path:
		result.append(cell_to_world(cell))
	if to_cell == target_cell and id_path[id_path.size() - 1] == to_cell:
		result[result.size() - 1] = Vector3(to.x, terrain.get_height(to.x, to.z), to.z)
	return result


func _ensure_swim_grid() -> void:
	if _swim_astar != null:
		return
	_swim_astar = AStarGrid2D.new()
	_swim_astar.region = _astar.region
	_swim_astar.cell_size = _astar.cell_size
	_swim_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_swim_astar.update()
	_refresh_swim_region(Rect2i(0, 0, terrain.size, terrain.size))


func _refresh_swim_region(r: Rect2i) -> void:
	for z in range(r.position.y, r.position.y + r.size.y):
		for x in range(r.position.x, r.position.x + r.size.x):
			var cell: Vector2i = Vector2i(x, z)
			var solid: bool = _astar.is_point_solid(cell)
			if solid and not (_building_cells.has(cell) and not _open_plot_cells.has(cell)):
				solid = not terrain.is_swimmable_cell(cell)
			_swim_astar.set_point_solid(cell, solid)


func _nearest_swim_cell(cell: Vector2i) -> Vector2i:
	cell = TerrainData.clamp_cell_into_disc(cell, terrain.size)
	if not _swim_astar.is_point_solid(cell):
		return cell
	for radius in range(1, MAX_SNAP_RADIUS + 1):
		var best: Vector2i = Vector2i(-1, -1)
		var best_dist: float = INF
		for candidate in _ring_cells(cell, radius):
			if not terrain.in_bounds(candidate) or _swim_astar.is_point_solid(candidate):
				continue
			var d: float = Vector2(candidate - cell).length_squared()
			if d < best_dist:
				best_dist = d
				best = candidate
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


# --- Vehicle navigation (siege engine, phase 7f) ----------------------------------

## A vehicle-sized unit (~1x2 m, rotating) fits on a cell when at least one
## 2x2 block of walkable cells contains it.
func is_cell_vehicle_walkable(cell: Vector2i) -> bool:
	return terrain.in_bounds(cell) and not _vehicle_astar.is_point_solid(cell)


## Recomputes vehicle passability from the unit grid. Grown by 1 because a
## cell's vehicle flag depends on its neighbours.
func _refresh_vehicle_region(rect: Rect2i) -> void:
	var r: Rect2i = rect.grow(1).intersection(Rect2i(0, 0, terrain.size, terrain.size))
	for z in range(r.position.y, r.position.y + r.size.y):
		for x in range(r.position.x, r.position.x + r.size.x):
			var cell: Vector2i = Vector2i(x, z)
			_vehicle_astar.set_point_solid(cell,
				not _vehicle_passable(cell) or _vehicle_obstacles.has(cell))


func _vehicle_passable(cell: Vector2i) -> bool:
	if not terrain.in_bounds(cell) or _astar.is_point_solid(cell):
		return false
	# Any of the four 2x2 blocks containing the cell fully walkable?
	for oz in range(-1, 1):
		for ox in range(-1, 1):
			if _block_walkable(cell + Vector2i(ox, oz)):
				return true
	return false


## Whether the 2x2 block with top-left `origin` is fully walkable.
func _block_walkable(origin: Vector2i) -> bool:
	for dz in range(2):
		for dx in range(2):
			var c: Vector2i = origin + Vector2i(dx, dz)
			if not terrain.in_bounds(c) or _astar.is_point_solid(c):
				return false
	return true


## A cell a straight-driving tank may not cross (SteamTank._straight_clear, user spec
## 2026-12-21): out of the map, a building footprint (open plots excepted) or a parked
## vehicle. Slopes, trees and units are NOT asked — that is the point.
func is_cell_hard_blocked(cell: Vector2i) -> bool:
	if not terrain.in_bounds(cell):
		return true
	return (_building_cells.has(cell) and not _open_plot_cells.has(cell)) \
		or _vehicle_obstacles.has(cell)


## find_path for vehicles: same contract, on the eroded vehicle grid. Start/
## target snap to the nearest VEHICLE-passable cell; empty when no wide-enough
## route exists (the engine then stays put).
func find_vehicle_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var result: PackedVector3Array = PackedVector3Array()
	var from_cell: Vector2i = _nearest_vehicle_cell(world_to_cell(from))
	var target_cell: Vector2i = world_to_cell(to)
	var to_cell: Vector2i = _nearest_vehicle_cell(target_cell)
	if from_cell.x < 0 or to_cell.x < 0:
		return result
	var id_path: Array[Vector2i] = _vehicle_astar.get_id_path(from_cell, to_cell)
	if id_path.is_empty():
		return result
	for cell in id_path:
		result.append(cell_to_world(cell))
	if to_cell == target_cell:
		result[result.size() - 1] = Vector3(to.x, terrain.get_height(to.x, to.z), to.z)
	return result


## Nearest vehicle-passable cell via outward ring search; (-1, -1) if none.
func _nearest_vehicle_cell(cell: Vector2i) -> Vector2i:
	cell = TerrainData.clamp_cell_into_disc(cell, terrain.size)
	if not _vehicle_astar.is_point_solid(cell):
		return cell
	for radius in range(1, MAX_SNAP_RADIUS + 1):
		var best: Vector2i = Vector2i(-1, -1)
		var best_dist: float = INF
		for candidate in _ring_cells(cell, radius):
			if not terrain.in_bounds(candidate):
				continue
			if _vehicle_astar.is_point_solid(candidate):
				continue
			var d: float = Vector2(candidate - cell).length_squared()
			if d < best_dist:
				best_dist = d
				best = candidate
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


## Blocks/unblocks a parked vehicle's footprint cells on the VEHICLE grid only
## (refcounted). A stationary unmanned vehicle registers its cells so other
## vehicles route around it; it clears them when crewed/moving/destroyed. The
## unit grid and PathWorker are untouched — pedestrians ignore parked vehicles.
func set_vehicle_obstacle(cells: Array[Vector2i], solid: bool) -> void:
	for cell in cells:
		if not terrain.in_bounds(cell):
			continue
		if solid:
			_vehicle_obstacles[cell] = int(_vehicle_obstacles.get(cell, 0)) + 1
			_vehicle_astar.set_point_solid(cell, true)
		else:
			var n: int = int(_vehicle_obstacles.get(cell, 0)) - 1
			if n > 0:
				_vehicle_obstacles[cell] = n
				continue
			_vehicle_obstacles.erase(cell)
			# Restore the cell's natural vehicle passability (terrain/erosion).
			_vehicle_astar.set_point_solid(cell, not _vehicle_passable(cell))


# --- Lava hazard (path cost, not solidity) ----------------------------------------

## True while molten lava covers the cell (see _hazard).
func is_hazard_cell(cell: Vector2i) -> bool:
	return terrain.in_bounds(cell) and _hazard[cell.y * terrain.size + cell.x] > 0


## Swaps one lava body's registered cells (cell indices z * size + x): `added`
## are counted up FIRST, then `removed` down, so a cell in both never flips.
## Only cells whose hazard state really changes touch the A* weights and are
## mirrored to the PathWorker (FIFO-ordered with its requests, like solidity).
func replace_hazard_cells(removed: PackedInt32Array, added: PackedInt32Array) -> void:
	var flipped: PackedInt32Array = PackedInt32Array()
	var n: int = _hazard.size()
	for idx in added:
		if idx < 0 or idx >= n:
			continue
		_hazard[idx] += 1
		if _hazard[idx] == 1:
			flipped.append(idx)
	for idx in removed:
		if idx < 0 or idx >= n or _hazard[idx] <= 0:
			continue
		_hazard[idx] -= 1
		if _hazard[idx] == 0:
			flipped.append(idx)
	if flipped.is_empty():
		return
	hazard_version += 1
	var weights: PackedFloat32Array = PackedFloat32Array()
	weights.resize(flipped.size())
	for i in range(flipped.size()):
		var idx: int = flipped[i]
		# A cell counted up and back down within this call appears twice; its
		# final state decides.
		var w: float = Balance.LAVA_PATH_WEIGHT if _hazard[idx] > 0 else 1.0
		@warning_ignore("integer_division")
		var cell: Vector2i = Vector2i(idx % terrain.size, idx / terrain.size)
		_astar.set_point_weight_scale(cell, w)
		_vehicle_astar.set_point_weight_scale(cell, w)
		weights[i] = w
	if path_worker != null:
		path_worker.push_weights(flipped, weights)


## Blocks/unblocks cells for a building footprint (persists across
## terrain-driven update_region calls).
func fill_solid_region(rect: Rect2i, solid: bool) -> void:
	var r: Rect2i = rect.intersection(Rect2i(0, 0, terrain.size, terrain.size))
	for z in range(r.position.y, r.position.y + r.size.y):
		for x in range(r.position.x, r.position.x + r.size.x):
			var cell: Vector2i = Vector2i(x, z)
			if solid:
				_building_cells[cell] = true
			else:
				_building_cells.erase(cell)
				_open_plot_cells.erase(cell)
	update_region(r)


## Opens (or closes again) a reserved footprint for walking: the cells stay
## blocked for building (is_cell_blocked_by_building) but become walkable where
## the ground allows. Used by construction sites while they are graded
## (Building._sync_plot_open). Only cells already reserved by fill_solid_region
## are opened.
func set_plot_open(rect: Rect2i, open: bool) -> void:
	var r: Rect2i = rect.intersection(Rect2i(0, 0, terrain.size, terrain.size))
	for z in range(r.position.y, r.position.y + r.size.y):
		for x in range(r.position.x, r.position.x + r.size.x):
			var cell: Vector2i = Vector2i(x, z)
			if open and _building_cells.has(cell):
				_open_plot_cells[cell] = true
			else:
				_open_plot_cells.erase(cell)
	update_region(r)


## True when the cell is walkable open ground: no building or construction plot
## reserves it (an open plot is walkable, but nothing may grow on it).
func is_cell_free_ground(cell: Vector2i) -> bool:
	return is_cell_walkable(cell) and not _building_cells.has(cell)
