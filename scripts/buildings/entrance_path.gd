class_name EntrancePath extends RefCounted

## Path from a building's door to open ground (user spec 2026-12-11).
##
## The graded plot is level at the flatten target. Next to a hang its edge becomes
## a step: the doorway (graded flush) would be a pit between the solid building and
## a wall too high to walk, and nobody could reach the finished building. So the
## cells from the door outward are searched (breadth first, shortest first, at most
## Balance.ENTRANCE_PATH_MAX_CELLS) for a path whose graded end touches walkable
## ground of the area the plot is served from. Along the path the ground is cut or
## filled toward the target, at most Balance.ENTRANCE_PATH_SLOPE per step away from
## the plot — a ramp up the hang or a trench along the wall, whatever is shorter.
## Ground that already fits stays untouched, so on level ground the path is just
## the doorway.
##
## Used twice with the same answer: TribeCommands.can_place_at refuses a plot
## without such a path (the build ghost turns red), and Building.init_construction
## grades it. Works before the plot is reserved (placement check) and after (the
## site): the own footprint is excluded by its rect, not by the NavGrid.

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
## Slack below TerrainData.MAX_SLOPE for a planned cell to count as walkable.
const SLOPE_MARGIN: float = 0.05
enum {DEAD_END, GROWS, REACHES}
## Height change below which a vertex counts as untouched (Building.FLATTEN_EPS).
const EPS: float = 0.02

var terrain: TerrainData = null
var nav: NavGrid = null
var rect: Rect2i = Rect2i()
var orientation: int = 0
var target: float = 0.0


func _init(p_terrain: TerrainData, p_nav: NavGrid, p_rect: Rect2i, p_orientation: int,
		p_target: float) -> void:
	terrain = p_terrain
	nav = p_nav
	rect = p_rect
	orientation = p_orientation
	target = p_target


## Average vertex height of a footprint — the level it is graded to.
static func flatten_target_of(p_terrain: TerrainData, p_rect: Rect2i) -> float:
	var total: float = 0.0
	var count: int = 0
	for vz in range(p_rect.position.y, p_rect.end.y + 1):
		for vx in range(p_rect.position.x, p_rect.end.x + 1):
			total += p_terrain.vertex_height(vx, vz)
			count += 1
	return total / float(count)


func entrance() -> Vector2i:
	return Building.entrance_cell_for(rect.position, rect.size, orientation)


## The shortest path of cells from the doorway whose graded form reaches open
## ground; empty when there is none (cliff, sea, other buildings in the way).
## Without a NavGrid (headless tests) the doorway alone.
func find() -> Array[Vector2i]:
	var none: Array[Vector2i] = []
	var e: Vector2i = entrance()
	if not cell_ok(e):
		return none
	if nav == null:
		return [e]
	# The area the plot is served from: where workers stand before any grading.
	var appr: Vector2i = Building.approach_cell_for(nav, rect.position, rect.size, orientation)
	var home: int = nav.island_at(appr) if appr.x >= 0 else -1
	if home < 0:
		return none
	var parent: Dictionary[Vector2i, Vector2i] = {e: Vector2i(-1, -1)}
	var step: Dictionary[Vector2i, int] = {e: 0}
	var queue: Array[Vector2i] = [e]
	var head: int = 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		var path: Array[Vector2i] = []
		var p: Vector2i = c
		while p.x >= 0:
			path.push_front(p)
			p = parent[p]
		var verdict: int = _judge(path, home)
		if verdict == REACHES:
			return path
		# A path that cannot be graded walkable (or would dig into another
		# building) only gets worse when it grows: that branch ends here. Keeps
		# the search short at cliffs — can_place_at runs it for the build ghost
		# and the AI plot search.
		if verdict == DEAD_END or step[c] >= Balance.ENTRANCE_PATH_MAX_CELLS - 1:
			continue
		for d in DIRS:
			var n: Vector2i = c + d
			if step.has(n) or not cell_ok(n):
				continue
			step[n] = step[c] + 1
			parent[n] = c
			queue.append(n)
	return none


## A cell the path may run over: on the disc, above the sea, outside the own
## footprint and every other building or plot.
func cell_ok(c: Vector2i) -> bool:
	if not terrain.in_bounds(c) or not terrain.in_disc(c) or rect.has_point(c):
		return false
	if nav != null and nav.is_cell_blocked_by_building(c):
		return false
	return terrain.cell_height(c) > TerrainData.SEA_LEVEL + 0.1


## Graded height of every vertex of the path cells. A vertex may differ from the
## target by ENTRANCE_PATH_SLOPE per step of its distance from the plot
## (footprint and doorway vertices: 0); ground within that band is left alone.
func goals(path: Array[Vector2i]) -> Dictionary[Vector2i, float]:
	var dist: Dictionary[Vector2i, int] = {}
	for v in cell_vertices(path[0]):
		dist[v] = 0   # the doorway is level with the plot
	for c in path:
		for v in cell_vertices(c):
			if is_footprint_vertex(v):
				dist[v] = 0
	# Two vertices of one path cell are one step apart (diagonals included), so
	# no graded cell spans more than one step of the ramp.
	var changed: bool = true
	while changed:
		changed = false
		for c in path:
			var m: int = 1 << 30
			for v in cell_vertices(c):
				if dist.has(v):
					m = mini(m, dist[v])
			if m == 1 << 30:
				continue
			for v in cell_vertices(c):
				if not dist.has(v) or dist[v] > m + 1:
					dist[v] = m + 1
					changed = true
	var out: Dictionary[Vector2i, float] = {}
	for v: Vector2i in dist.keys():
		var band: float = float(dist[v]) * Balance.ENTRANCE_PATH_SLOPE
		out[v] = clampf(terrain.vertex_height(v.x, v.y), target - band, target + band)
	return out


func planned_height(v: Vector2i, g: Dictionary[Vector2i, float]) -> float:
	if g.has(v):
		return g[v]
	if is_footprint_vertex(v):
		return target
	return terrain.vertex_height(v.x, v.y)


static func cell_vertices(c: Vector2i) -> Array[Vector2i]:
	return [c, c + Vector2i(1, 0), c + Vector2i(0, 1), c + Vector2i(1, 1)]


func is_footprint_vertex(v: Vector2i) -> bool:
	return v.x >= rect.position.x and v.x <= rect.end.x \
		and v.y >= rect.position.y and v.y <= rect.end.y


## REACHES when the graded `path` is walkable and its last cell touches walkable
## ground of island `home`; GROWS when it is walkable but ends nowhere yet;
## DEAD_END when it cannot be graded walkable or would move a vertex of another
## building.
func _judge(path: Array[Vector2i], home: int) -> int:
	var g: Dictionary[Vector2i, float] = goals(path)
	for v: Vector2i in g.keys():
		if absf(g[v] - terrain.vertex_height(v.x, v.y)) > EPS and _touches_foreign_building(v):
			return DEAD_END
	for c in path:
		if not _walkable_with(c, g):
			return DEAD_END
	var last: Vector2i = path[path.size() - 1]
	for d in DIRS:
		var n: Vector2i = last + d
		if n in path or not terrain.in_bounds(n) or rect.has_point(n) \
				or nav.is_cell_blocked_by_building(n):
			continue
		if nav.island_at(n) == home and _walkable_with(n, g):
			return REACHES
	return GROWS


## TerrainData.is_walkable with the planned heights.
func _walkable_with(c: Vector2i, g: Dictionary[Vector2i, float]) -> bool:
	if not terrain.in_bounds(c) or not terrain.in_disc(c):
		return false
	var lo: float = INF
	var hi: float = -INF
	for v in cell_vertices(c):
		var h: float = planned_height(v, g)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return (lo + hi) * 0.5 > TerrainData.SEA_LEVEL \
		and hi - lo <= TerrainData.MAX_SLOPE - SLOPE_MARGIN


func _touches_foreign_building(v: Vector2i) -> bool:
	for c in [v, v - Vector2i(1, 0), v - Vector2i(0, 1), v - Vector2i(1, 1)]:
		if not rect.has_point(c) and nav.is_cell_blocked_by_building(c):
			return true
	return false
