class_name WorldDornenwelt extends RefCounted

## Dornenwelt (campaign I, mission 5, user spec 2026-12-24): a dry wilderness of thorns
## without water. The werewolf lands in a closed clearing in the south; an overgrown village
## lies beside it, a lookout hill with building ground at its foot north of it. Hedges of thorn
## bushes part the land between them into clearings, crags stand in some. The north belongs to
## the harpy: a round field with three pits, closed all round by a ring of magic thorns that
## only a fire ram opens (TreeResource.MAGIC_THORN).
##
## Two layers: generate() makes the ground, plant() sets the hedges on it (they are trees of
## the simulation, so they come with the mission, not with the terrain).
##
## A mission world, not a skirmish map. The places the mission works with: sites().

const MAP_ID: String = "dornenwelt"

const LAND: float = 6.4
const HILLS: float = 1.8
const DETAIL: float = 0.4

## The places, from the centre (x east, y south), with the radius of their level ground.
const LANDING: Vector2 = Vector2(0.0, 80.0)
## Room for her circle and the people around it, but not for a hut (user spec 2026-12-24).
const LANDING_R: float = 6.0
const RUINS: Vector2 = Vector2(-50.0, 86.0)
const RUINS_R: float = 15.0
const HILL: Vector2 = Vector2(-4.0, 32.0)
const HILL_TOP_R: float = 4.0
const HILL_R: float = 19.0
const HILL_HEIGHT: float = 9.0
const YARD: Vector2 = Vector2(28.0, 27.0)
const YARD_R: float = 17.0

## The magic ring: its middle line around the harpy's field, and half its thickness (three
## bushes). ring_radius() sways a little, so it is no circle drawn with a compass.
const RING: Vector2 = Vector2(0.0, -62.0)
const RING_R: float = 55.0
const RING_HALF: float = 3.3
## No ordinary hedge comes closer to the ring than this: a lane runs around it, and where to
## break through is the player's choice.
const RING_LANE: float = 7.0
## Level ground inside the ring.
const FIELD_R: float = 47.0

## The hedges around the landing and the village: from their level ground outward.
const BELT: float = 5.0
## No scattered point of the wilderness closer to the landing than this.
const LANDING_CLEAR: float = 32.0
## The landing is so small that its hedge is thicker: else a wide free lane lay right behind it.
const LANDING_BELT: float = 8.0
## The hedges of the wilderness run along the borders between scattered points, one per field
## of POINT_GRID cells, at most POINT_JITTER of a field off its middle. OPEN_SHARE of the
## borders have no hedge, except those around the three places of the south. The borders wander
## by HEDGE_WANDER cells and are HEDGE_MIN to HEDGE_MAX cells thick.
const POINT_GRID: float = 33.0
const POINT_JITTER: float = 0.34
const OPEN_SHARE: float = 0.30
const HEDGE_WANDER: float = 5.0
const HEDGE_MIN: float = 3.4
const HEDGE_MAX: float = 5.6
## Share of the points that carry a crag (steep on all sides).
const CRAG_SHARE: float = 0.42
const CRAG_SLOPE: float = 2.1
const CRAG_REACH: float = 12.0
const SALT: int = 5105

## The pits of the excavation, from the ring's middle: [place, radius of the floor]. Walkable
## from every side.
const PITS: Array[Vector2] = [Vector2(12.0, -24.0), Vector2(31.0, -23.0), Vector2(23.0, -5.0)]
const PIT_FLOOR: float = 2.6
const PIT_SIDE: float = 4.4
const PIT_DEPTH: float = 2.6

## Where the camp's buildings go (middle of the building), from the ring's middle.
const CAMP_SITES: Dictionary = {
	"hut_1": Vector2(-10.0, -37.0),
	"hut_2": Vector2(-24.0, -29.0),
	"hut_3": Vector2(-34.0, -15.0),
	"hut_4": Vector2(-33.0, 14.0),
	"hut_5": Vector2(-22.0, 27.0),
	"barracks": Vector2(-19.0, -8.0),
	"temple": Vector2(-5.0, -20.0),
	"tower_south": Vector2(0.0, 43.0),
	"tower_west": Vector2(-44.0, 0.0),
	"muster": Vector2(-1.0, 15.0),
	"forester": Vector2(43.0, 8.0),
	"captain": Vector2(22.0, -16.0),
}


## The places in the south that the hedges of the wilderness go around.
const PLACES: Array[Vector2] = [LANDING, RUINS, HILL, YARD]


static func _centre(td: TerrainData) -> Vector2:
	return Vector2(float(td.size), float(td.size)) * 0.5


## The named places as cells: landing (where she arrives), circle, ruins (the overgrown
## village), ruin_1 .. ruin_5 (its huts), old_workshop (where the plans lie), hill (the
## lookout), yard (building ground), ring_south (the lane before the ring), field (middle of
## the harpy's ground), pit_1 .. pit_3, and the places of CAMP_SITES.
static func sites(td: TerrainData) -> Dictionary:
	var c: Vector2 = _centre(td)
	var out: Dictionary = {
		"landing": c + LANDING + Vector2(-2.0, -3.0),
		"circle": c + LANDING + Vector2(1.0, 1.0),
		"ruins": c + RUINS,
		"old_workshop": c + RUINS + Vector2(-4.0, -7.0),
		"ruin_1": c + RUINS + Vector2(7.0, -8.0),
		"ruin_2": c + RUINS + Vector2(10.0, 3.0),
		"ruin_3": c + RUINS + Vector2(2.0, 10.0),
		"ruin_4": c + RUINS + Vector2(-8.0, 7.0),
		"ruin_5": c + RUINS + Vector2(-12.0, -1.0),
		"hill": c + HILL,
		"yard": c + YARD,
		"ring_south": c + RING + Vector2(0.0, RING_R + RING_HALF + 4.0),
		"field": c + RING,
	}
	for i in range(PITS.size()):
		out["pit_%d" % (i + 1)] = c + RING + PITS[i]
	for key in CAMP_SITES:
		out[key] = c + RING + (CAMP_SITES[key] as Vector2)
	var cells: Dictionary = {}
	for key in out:
		var p: Vector2 = out[key]
		cells[key] = Vector2i(int(round(p.x)), int(round(p.y)))
	return cells


## Radius of the ring's middle line in direction `angle`.
static func ring_radius(angle: float) -> float:
	return RING_R + 1.4 * sin(angle * 3.0 + 0.4) + 0.8 * sin(angle * 7.0 + 1.9)


## How far `rel` (from the centre) lies outside the ring's middle line, negative inside.
static func ring_distance(rel: Vector2) -> float:
	var off: Vector2 = rel - RING
	return off.length() - ring_radius(off.angle())


# --- The plan of the hedges ------------------------------------------------------------------

## The scattered point of field (gx, gz), from the centre. Vector2.INF where it would lie too
## close to one of the places or to the ring.
static func _point(gx: int, gz: int) -> Vector2:
	var p: Vector2 = Vector2(
		(float(gx) + (GroundDecor.hash01(gx, gz, SALT) - 0.5) * 2.0 * POINT_JITTER) * POINT_GRID,
		(float(gz) + (GroundDecor.hash01(gx, gz, SALT + 1) - 0.5) * 2.0 * POINT_JITTER) * POINT_GRID)
	if p.distance_to(LANDING) < LANDING_CLEAR or p.distance_to(RUINS) < RUINS_R + 20.0 \
			or p.distance_to(HILL) < HILL_R + 17.0 or p.distance_to(YARD) < YARD_R + 17.0 \
			or ring_distance(p) < RING_HALF + 12.0:
		return Vector2.INF
	return p


## All points of the world, row by row, POINT_SPAN fields to each side of the centre.
const POINT_SPAN: int = 7
const POINT_ROW: int = POINT_SPAN * 2 + 1

static func _all_points() -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for gz in range(-POINT_SPAN, POINT_SPAN + 1):
		for gx in range(-POINT_SPAN, POINT_SPAN + 1):
			out.append(_point(gx, gz))
	return out


static func _carries_crag(gx: int, gz: int) -> bool:
	return GroundDecor.hash01(gx, gz, SALT + 2) < CRAG_SHARE


## True where the plan has a hedge of ordinary thorns. `rel` from the centre, `wander` and
## `wide` are noise values (-1 .. 1), `points` comes from _all_points().
static func _hedge_at(rel: Vector2, wander: Vector2, wide: float, points: PackedVector2Array) -> bool:
	if ring_distance(rel) < RING_HALF + RING_LANE:
		return false
	# The two closed belts.
	for belt: Vector4 in [Vector4(LANDING.x, LANDING.y, LANDING_R, LANDING_BELT),
			Vector4(RUINS.x, RUINS.y, RUINS_R, BELT)]:
		var out: float = rel.distance_to(Vector2(belt.x, belt.y)) - belt.z - wide
		if out < 0.0:
			return false
		if out < belt.w:
			return true
	# Between the scattered points: the border of the two nearest.
	var p: Vector2 = rel + wander * HEDGE_WANDER
	var first: float = INF
	var second: float = INF
	var first_at: Vector2 = Vector2.ZERO
	var second_at: Vector2 = Vector2.ZERO
	var first_id: int = 0
	var second_id: int = 0
	var gx: int = clampi(int(round(p.x / POINT_GRID)), 2 - POINT_SPAN, POINT_SPAN - 2) + POINT_SPAN - 2
	var gz: int = clampi(int(round(p.y / POINT_GRID)), 2 - POINT_SPAN, POINT_SPAN - 2) + POINT_SPAN - 2
	for i in range(PLACES.size() + 25):
		var at: Vector2
		var id: int
		if i < PLACES.size():
			at = PLACES[i]
			id = -mini(i, 2) - 1   # the hill and the yard are one place
		else:
			var k: int = i - PLACES.size()
			@warning_ignore("integer_division")
			id = (gz + k / 5) * POINT_ROW + gx + k % 5
			at = points[id]
			if at == Vector2.INF:
				continue
		var dist: float = p.distance_squared_to(at)
		if dist < first:
			second = first
			second_at = first_at
			second_id = first_id
			first = dist
			first_at = at
			first_id = id
		elif dist < second:
			second = dist
			second_at = at
			second_id = id
	# No scattered points lie between the hill and the ring's lane: a hedge of its own.
	if first_id == -3 and ring_distance(rel) < RING_HALF + RING_LANE + BELT + wide:
		return true
	if second == INF or first_id == second_id:
		return false
	if first_id >= 0 and second_id >= 0 \
			and GroundDecor.hash01(mini(first_id, second_id), maxi(first_id, second_id), SALT + 3) < OPEN_SHARE:
		return false
	var border: float = (second - first) / (2.0 * first_at.distance_to(second_at))
	return border < lerpf(HEDGE_MIN, HEDGE_MAX, 0.5 + 0.5 * wide) * 0.5


## The cells of the hedges: {"thorn": cells, "magic": cells}. Every cell in them is meant to
## be closed; how many bushes that takes is plant()'s business.
static func hedge_cells(td: TerrainData) -> Dictionary:
	var sway_x: FastNoiseLite = _noise(SALT + 11, 0.045)
	var sway_z: FastNoiseLite = _noise(SALT + 12, 0.045)
	var width: FastNoiseLite = _noise(SALT + 13, 0.09)
	var points: PackedVector2Array = _all_points()
	var c: Vector2 = _centre(td)
	var thorn: Array[Vector2i] = []
	var magic: Array[Vector2i] = []
	for z in range(td.size):
		for x in range(td.size):
			var cell: Vector2i = Vector2i(x, z)
			if not td.in_disc(cell):
				continue
			var rel: Vector2 = Vector2(float(x) + 0.5, float(z) + 0.5) - c
			if absf(ring_distance(rel)) < RING_HALF:
				magic.append(cell)
			elif _hedge_at(rel, Vector2(sway_x.get_noise_2d(x, z), sway_z.get_noise_2d(x, z)),
					clampf(width.get_noise_2d(x, z) * 1.6, -1.0, 1.0), points):
				thorn.append(cell)
	return {"thorn": thorn, "magic": magic}


## Sets the hedges: bushes in scattered order, each on a cell no bush closes yet, until every
## cell of the plan is closed. Returns {"thorn": count, "magic": count}.
static func plant(td: TerrainData, nav: NavGrid, trees: TreeManager) -> Dictionary:
	var plan: Dictionary = hedge_cells(td)
	return {
		"magic": _plant(plan["magic"], TreeResource.TreeType.MAGIC_THORN, nav, trees),
		"thorn": _plant(plan["thorn"], TreeResource.TreeType.THORN, nav, trees),
	}


static func _plant(cells: Array[Vector2i], type: TreeResource.TreeType, nav: NavGrid,
		trees: TreeManager) -> int:
	var order: PackedInt64Array = PackedInt64Array()
	for i in range(cells.size()):
		var wild: TreeResource = trees.tree_at(cells[i])
		if wild != null and not wild.is_thorn():
			trees.destroy_in_radius(wild.position, 0.4)   # nothing else grows in a hedge
		order.append((int(GroundDecor.hash01(cells[i].x, cells[i].y, SALT + 4) * 16777216.0) << 24) | i)
	order.sort()
	var count: int = 0
	for key in order:
		var cell: Vector2i = cells[key & 0xFFFFFF]
		if not nav.is_cell_free_ground(cell):
			continue   # rock, or closed by a bush already
		trees.spawn_tree(cell, 2, type)
		count += 1
	return count


# --- The ground --------------------------------------------------------------------------------

static func _noise(p_seed: int, freq: float) -> FastNoiseLite:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = p_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = freq
	return n


## The crags: (x, y from the centre, height).
static func _crags() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for gz in range(-5, 6):
		for gx in range(-5, 6):
			var p: Vector2 = _point(gx, gz)
			if p != Vector2.INF and _carries_crag(gx, gz) and ring_distance(p) > RING_HALF + RING_LANE + 9.0:
				out.append(Vector3(p.x, p.y, 5.0 + 6.0 * GroundDecor.hash01(gx, gz, SALT + 5)))
	return out


## One block of a crag: a top of `top_r` cells, sloping a little, above steep sides.
static func _block(off: Vector2, height: float, top_r: float, rough: float) -> float:
	var out: float = maxf(off.length() + rough * 1.2 - top_r, 0.0)
	return WorldDornwildnis.flank(out, height, CRAG_SLOPE, 0.6, 0.8) + (rough * 0.9 + off.x * 0.12) \
		* smoothstep(1.0, 3.0, height - out * CRAG_SLOPE)


static func generate(td: TerrainData, p_seed: int) -> void:
	var hills: FastNoiseLite = _noise(p_seed + 13, 0.02)
	var detail: FastNoiseLite = _noise(p_seed + 31, 0.07)
	var c: Vector2 = _centre(td)
	var level: Array = [[LANDING, LANDING_R], [RUINS, RUINS_R], [YARD, YARD_R], [RING, FIELD_R]]
	var crags: Array[Vector3] = _crags()
	for vz in range(td.verts):
		for vx in range(td.verts):
			var rel: Vector2 = Vector2(float(vx), float(vz)) - c
			var rough: float = detail.get_noise_2d(float(vx), float(vz))
			var h: float = LAND + hills.get_noise_2d(float(vx), float(vz)) * HILLS + rough * DETAIL
			for entry in level:
				var ld: float = rel.distance_to(entry[0])
				var lr: float = float(entry[1])
				if ld < lr + 7.0:
					h = lerpf(h, LAND + rough * 0.12, 1.0 - smoothstep(lr, lr + 7.0, ld))
			# The lookout: a bald hill anybody can climb from every side.
			var hd: float = rel.distance_to(HILL)
			if hd < HILL_R:
				var turn: float = (rel - HILL).angle()
				var spur: float = (1.8 * sin(turn * 3.0 + 0.9) + 1.0 * sin(turn * 5.0 + 2.2)) * smoothstep(3.0, 9.0, hd)
				var up: float = 1.0 - smoothstep(HILL_TOP_R, HILL_R, minf(hd + spur * (1.0 - hd / HILL_R) * 2.0, HILL_R))
				h += HILL_HEIGHT * up + rough * 1.1 * up * smoothstep(2.0, 6.0, hd)
			for pit in PITS:
				var pd: float = rel.distance_to(RING + pit)
				if pd < PIT_FLOOR + PIT_SIDE:
					h -= PIT_DEPTH * (1.0 - smoothstep(PIT_FLOOR, PIT_FLOOR + PIT_SIDE, pd))
				elif pd < PIT_FLOOR + PIT_SIDE + 2.6:
					# The spoil they threw out: a low bank around the pit.
					h += 0.55 * sin((pd - PIT_FLOOR - PIT_SIDE) / 2.6 * PI)
			for crag in crags:
				var off: Vector2 = rel - Vector2(crag.x, crag.y)
				if off.length_squared() > CRAG_REACH * CRAG_REACH:
					continue
				# A main block and two lower ones leaning on it.
				var lean: Vector2 = Vector2.from_angle(crag.x + crag.y)
				var rise: float = _block(off, crag.z, 2.6, rough)
				rise = maxf(rise, _block(off - lean * 3.8, crag.z * 0.62, 2.2, rough))
				rise = maxf(rise, _block(off + lean.rotated(0.8) * 3.4, crag.z * 0.42, 1.8, rough))
				h += rise
			td.heights[vz * td.verts + vx] = h
