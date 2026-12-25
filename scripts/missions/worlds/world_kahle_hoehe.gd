class_name WorldKahleHoehe extends RefCounted

## Kahle Höhe (campaign I, mission 6, user spec 2026-12-24): a bare world of grey rock in the
## rain, as large as the large skirmish maps. A long scarp cuts it in two.
##
## The high ground (north and west) belongs to the harpy: her fortress on a plateau with one
## ramp in the west, and the road from the western rim to that ramp, on which the wagon with
## the stones rolls. The low ground in the south-east is the far corner: a wide hollow for the
## settlement, behind a rock wall with two gaps, and a totem beyond a narrow cleft. The only
## way down is the serpentines in the scarp.
##
## Trees grow in two places: the harpy's wood in the fortress and a clump behind rocks near the
## settlement (plant()). The mission clears the rest and keeps new ones from sprouting.
##
## A mission world, not a skirmish map. The places the mission works with: sites().

const MAP_ID: String = "kahle_hoehe"

const LOW: float = 5.6
const HIGH: float = 17.0
const HILLS: float = 1.7
const DETAIL: float = 0.45

## The scarp: its middle line from the southern to the eastern rim, points from the centre
## (x east, y south), x rising. High ground lies north-west of it. It drops in two steps with
## a slanting band between them, all of it too steep to climb.
const SCARP: Array[Vector2] = [
	Vector2(-72.0, 226.0), Vector2(-40.0, 158.0), Vector2(-14.0, 104.0), Vector2(26.0, 58.0),
	Vector2(66.0, 30.0), Vector2(128.0, 26.0), Vector2(172.0, 4.0), Vector2(230.0, -18.0)]
const SCARP_WANDER: float = 2.2

## The fortress: a plateau on the high ground, its ramp in the west.
const FORT: Vector2 = Vector2(25.0, -135.0)
const FORT_R: float = 48.0
const FORT_HEIGHT: float = 13.0
const FORT_EDGE: float = 3.8
const RAMP_HALF: float = 5.0
const RAMP_LENGTH: float = 28.0

## The road, from the rim to the foot of the ramp.
const ROAD: Array[Vector2] = [
	Vector2(-187.0, 78.0), Vector2(-152.0, 48.0), Vector2(-128.0, 8.0), Vector2(-116.0, -36.0),
	Vector2(-92.0, -74.0), Vector2(-76.0, -110.0), Vector2(-52.0, -133.0)]
const ROAD_HALF: float = 6.0

## The serpentines: points with the height of the floor, top to foot. Three wide bends.
const TRAIL: Array[Vector3] = [
	Vector3(62.0, 17.0, -10.0), Vector3(74.0, 16.6, 0.0), Vector3(124.0, 14.2, 2.0),
	Vector3(126.0, 13.3, 19.0), Vector3(75.0, 10.9, 19.0), Vector3(74.0, 10.0, 36.0),
	Vector3(123.0, 7.6, 36.0), Vector3(123.0, 6.7, 52.0), Vector3(101.0, 5.8, 58.0)]
const TRAIL_HALF: float = 4.6
## The crest beside the way: higher than the way by this much, risen within TRAIL_WALL cells,
## so nobody steps from one bend down to the next.
const TRAIL_CREST: float = 4.0
const TRAIL_WALL: float = 2.2
const TRAIL_REACH: float = 13.0

## The settlement's hollow and the rock wall north of it. The wall has two gaps, both beyond
## the foot of the serpentines.
const HOLLOW: Vector2 = Vector2(115.0, 114.0)
const HOLLOW_R: float = 33.0
const WALLS: Array = [
	[Vector2(-12.0, 109.0), Vector2(18.0, 114.0), Vector2(46.0, 106.0), Vector2(72.0, 94.0)],
	[Vector2(88.0, 82.0), Vector2(106.0, 74.0), Vector2(124.0, 76.0)],
	[Vector2(140.0, 86.0), Vector2(164.0, 98.0), Vector2(190.0, 101.0), Vector2(228.0, 100.0)],
	# The ridge before the totem, with the cleft between its two parts.
	[Vector2(38.0, 108.0), Vector2(36.0, 122.0), Vector2(33.0, 131.0)],
	[Vector2(35.0, 145.5), Vector2(40.0, 162.0), Vector2(46.0, 188.0), Vector2(56.0, 226.0)],
	# The niche where she studies the stones, open towards the settlement.
	[Vector2(104.0, 150.0), Vector2(105.0, 158.0), Vector2(113.0, 163.0), Vector2(121.0, 158.0), Vector2(122.0, 150.0)],
	# Rocks that hide the clump of trees from the settlement and from the serpentines.
	[Vector2(154.0, 63.0), Vector2(151.0, 73.0), Vector2(157.0, 81.0)],
]
const WALL_HEIGHT: float = 6.5
const WALL_TOP: float = 1.7
const WALL_FOOT: float = 4.4

const TOTEM: Vector2 = Vector2(5.0, 143.0)
const TOTEM_R: float = 10.0
const CLUMP: Vector2 = Vector2(168.0, 73.0)
const CLUMP_R: float = 6.5
const CLUMP_TREES: int = 12
## Where the harpy's army gathers: half way, above the serpentines.
const CAMP: Vector2 = Vector2(52.0, -26.0)
const CAMP_R: float = 15.0

## The harpy's wood, from the fortress' middle.
const WOOD: Vector2 = Vector2(28.0, -10.0)
const WOOD_R: float = 14.0
const WOOD_TREES: int = 46

## Middle of the fortress' buildings, from its middle.
const FORT_SITES: Dictionary = {
	"tower_1": Vector2(-37.0, -13.0),
	"tower_2": Vector2(-37.0, 13.0),
	"tower_3": Vector2(-2.0, 41.0),
	"tower_4": Vector2(30.0, 28.0),
	"muster": Vector2(-28.0, 0.0),
	"hut_1": Vector2(-24.0, -26.0),
	"hut_2": Vector2(-12.0, -34.0),
	"hut_3": Vector2(1.0, -36.0),
	"hut_4": Vector2(-24.0, 26.0),
	"hut_5": Vector2(-12.0, 32.0),
	"barracks": Vector2(-12.0, -17.0),
	"temple": Vector2(-11.0, 15.0),
	"hall": Vector2(3.0, -19.0),
	"workshop": Vector2(5.0, 3.0),
	"wharf": Vector2(9.0, 24.0),
}

## Crags scattered over the bare ground, one field of CRAG_GRID cells each at most.
const CRAG_GRID: float = 31.0
const CRAG_SHARE_HIGH: float = 0.52
const CRAG_SHARE_LOW: float = 0.30
const CRAG_REACH: float = 14.0
const CRAG_SLOPE: float = 2.1
const SALT: int = 6107


static func _centre(td: TerrainData) -> Vector2:
	return Vector2(float(td.size), float(td.size)) * 0.5


## The named places as cells: landing (where she arrives, on the road), wagon (20 m ahead),
## road_1 .. road_7 (the way of the wagon), ramp_foot, gate (top of the ramp), fort, the
## places of FORT_SITES and wood; camp (the harpy's army), trail_top, trail_foot, line (where
## warriors bring the harpy at once); hollow, circle, forester_1 / forester_2, stack_1 /
## stack_2, niche (where she studies the stones), gap_west, gap_east; clump, cleft, totem.
static func sites(td: TerrainData) -> Dictionary:
	var c: Vector2 = _centre(td)
	var out: Dictionary = {
		"landing": c + ROAD[0],
		"wagon": c + ROAD[0] + (ROAD[1] - ROAD[0]).normalized() * 20.0,
		"ramp_foot": c + ROAD[-1],
		"gate": c + FORT + Vector2(-FORT_R + 4.0, 0.0),
		"fort": c + FORT,
		"wood": c + FORT + WOOD,
		"camp": c + CAMP,
		"trail_top": c + _flat(TRAIL[0]),
		"trail_foot": c + _flat(TRAIL[-1]),
		"line": c + Vector2(97.0, 62.0),
		"hollow": c + HOLLOW,
		"circle": c + HOLLOW + Vector2(3.0, -6.0),
		"forester_1": c + HOLLOW + Vector2(-20.0, 15.0),
		"forester_2": c + HOLLOW + Vector2(17.0, 19.0),
		"stack_1": c + HOLLOW + Vector2(-6.0, -4.0),   # near the circle: the sidebar counts 12 m around buildings
		"stack_2": c + HOLLOW + Vector2(-6.0, 0.0),
		"niche": c + HOLLOW + Vector2(-2.0, 38.0),
		"gap_west": c + Vector2(80.0, 88.0),
		"gap_east": c + Vector2(132.0, 81.0),
		"clump": c + CLUMP,
		"cleft": c + Vector2(34.0, 138.0),
		"totem": c + TOTEM,
	}
	for i in range(ROAD.size()):
		out["road_%d" % (i + 1)] = c + ROAD[i]
	for key in FORT_SITES:
		out[key] = c + FORT + (FORT_SITES[key] as Vector2)
	var cells: Dictionary = {}
	for key in out:
		var p: Vector2 = out[key]
		cells[key] = Vector2i(int(round(p.x)), int(round(p.y)))
	return cells


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## The serpentines as map positions, top to foot (markers, tests).
static func trail_points(td: TerrainData) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p in TRAIL:
		out.append(_centre(td) + _flat(p))
	return out


## Distance of `p` to the line through `points`.
static func _line_distance(p: Vector2, points: Array) -> float:
	var best: float = INF
	for i in range(1, points.size()):
		best = minf(best, p.distance_squared_to(
			Geometry2D.get_closest_point_to_segment(p, points[i - 1], points[i])))
	return sqrt(best)


static func _bounds(points: Array) -> Rect2:
	var out: Rect2 = Rect2(points[0], Vector2.ZERO)
	for p in points:
		out = out.expand(p)
	return out


## How far `rel` lies on the high side of the scarp, negative below it. Exact up to ten metres
## from it; further off just the side counts.
static func scarp_distance(rel: Vector2) -> float:
	var line_y: float = SCARP[-1].y
	if rel.x <= SCARP[0].x:
		return 60.0
	for i in range(1, SCARP.size()):
		if rel.x < SCARP[i].x:
			line_y = lerpf(SCARP[i - 1].y, SCARP[i].y, inverse_lerp(SCARP[i - 1].x, SCARP[i].x, rel.x))
			break
	var down: float = rel.y - line_y
	if absf(down) > 26.0:
		return -signf(down) * 60.0
	return -signf(down) * _line_distance(rel, SCARP)


## Share of the height of the scarp at `d` (scarp_distance): two steps and a band.
static func _scarp_rise(d: float) -> float:
	return 0.4 * clampf((d + 2.5) / 1.9, 0.0, 1.0) + 0.2 * clampf((d + 0.6) / 1.2, 0.0, 1.0) \
		+ 0.4 * clampf((d - 0.6) / 1.9, 0.0, 1.0)


## [distance to the serpentines, height of the floor there, metres from the nearer end].
static func _trail_at(rel: Vector2) -> Vector3:
	var best: Vector3 = Vector3(INF, LOW, 0.0)
	var along: float = 0.0
	for i in range(1, TRAIL.size()):
		var a: Vector2 = _flat(TRAIL[i - 1])
		var ab: Vector2 = _flat(TRAIL[i]) - a
		var length: float = ab.length()
		var t: float = clampf((rel - a).dot(ab) / (length * length), 0.0, 1.0)
		var dist: float = rel.distance_to(a + ab * t)
		if dist < best.x:
			best = Vector3(dist, lerpf(TRAIL[i - 1].y, TRAIL[i].y, t), along + t * length)
		along += length
	best.z = minf(best.z, along - best.z)
	return best


static func _noise(p_seed: int, freq: float) -> FastNoiseLite:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = p_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = freq
	return n


## True where no crag may stand: `room` metres around everything somebody walks or builds on.
static func _is_used(p: Vector2, room: float) -> bool:
	if p.distance_to(FORT) < FORT_R + 12.0 + room or p.distance_to(HOLLOW) < HOLLOW_R + 5.0 + room \
			or p.distance_to(CAMP) < CAMP_R + room or p.distance_to(TOTEM) < TOTEM_R + 2.0 + room \
			or p.distance_to(CLUMP) < CLUMP_R + 2.0 + room:
		return true
	var at: Vector2 = _flat(TRAIL[0])
	if _line_distance(p, ROAD) < ROAD_HALF + room \
			or _line_distance(p, [ROAD[-1], FORT + Vector2(-FORT_R, 0.0)]) < RAMP_HALF + 6.0 + room \
			or _line_distance(p, [ROAD[-1], CAMP, at]) < 8.0 + room \
			or _line_distance(p, [_flat(TRAIL[-1]), Vector2(80.0, 88.0), HOLLOW]) < 8.0 + room \
			or _line_distance(p, [_flat(TRAIL[-1]), Vector2(132.0, 81.0), CLUMP]) < 7.0 + room \
			or _line_distance(p, [HOLLOW, Vector2(34.0, 138.0), TOTEM]) < 6.0 + room:
		return true
	for i in range(1, TRAIL.size()):
		if _line_distance(p, [_flat(TRAIL[i - 1]), _flat(TRAIL[i])]) < TRAIL_HALF + 4.0 + room:
			return true
	return absf(scarp_distance(p)) < 5.0 + room


## The crags: (x, y from the centre, height).
static func _crags() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for gz in range(-8, 9):
		for gx in range(-8, 9):
			var p: Vector2 = Vector2(
				(float(gx) + (GroundDecor.hash01(gx, gz, SALT) - 0.5) * 0.9) * CRAG_GRID,
				(float(gz) + (GroundDecor.hash01(gx, gz, SALT + 1) - 0.5) * 0.9) * CRAG_GRID)
			var share: float = CRAG_SHARE_HIGH if scarp_distance(p) > 0.0 else CRAG_SHARE_LOW
			if p.length() > 208.0 or GroundDecor.hash01(gx, gz, SALT + 2) > share or _is_used(p, 7.0):
				continue
			out.append(Vector3(p.x, p.y, 2.5 + 9.0 * pow(GroundDecor.hash01(gx, gz, SALT + 3), 1.6)))
	return out


static func generate(td: TerrainData, p_seed: int) -> void:
	var hills: FastNoiseLite = _noise(p_seed + 17, 0.016)
	var detail: FastNoiseLite = _noise(p_seed + 41, 0.075)
	var wander: FastNoiseLite = _noise(p_seed + 53, 0.045)
	var c: Vector2 = _centre(td)
	# Level ground: [centre, radius].
	var level: Array = [[HOLLOW, HOLLOW_R], [CAMP, CAMP_R], [TOTEM, TOTEM_R], [CLUMP, CLUMP_R],
		[_flat(TRAIL[0]), 7.0], [_flat(TRAIL[-1]), 7.0], [ROAD[-1], 8.0]]
	var walls: Array = WALLS.map(func(wall: Array) -> Rect2: return _bounds(wall).grow(WALL_FOOT + 2.4))
	var rim: float = c.x + 3.0
	for vz in range(td.verts):
		for vx in range(td.verts):
			var rel: Vector2 = Vector2(float(vx), float(vz)) - c
			if rel.length_squared() > rim * rim:
				td.heights[vz * td.verts + vx] = HIGH if scarp_distance(rel) > 0.0 else LOW
				continue
			var rough: float = detail.get_noise_2d(float(vx), float(vz))
			var sway: float = wander.get_noise_2d(float(vx), float(vz))
			var bump: float = hills.get_noise_2d(float(vx), float(vz)) * HILLS + rough * DETAIL
			var smooth: float = 0.0
			for entry in level:
				var ld: float = rel.distance_to(entry[0])
				var lr: float = float(entry[1])
				if ld < lr + 7.0:
					smooth = maxf(smooth, 1.0 - smoothstep(lr, lr + 7.0, ld))
			var rise: float = _scarp_rise(scarp_distance(rel) + sway * SCARP_WANDER)
			var h: float = lerpf(LOW, HIGH, rise) + bump * (1.0 - smooth) * lerpf(0.6, 1.0, rise)
			if rel.x < ROAD[-1].x + 10.0:
				var road: float = _line_distance(rel, ROAD)
				if road < ROAD_HALF + 5.0:
					# The road: the hills stay, the bumps go, a little hollowed by the wheels.
					h -= (rough * DETAIL + 0.35) * (1.0 - smoothstep(ROAD_HALF - 3.0, ROAD_HALF + 5.0, road))
			h = _with_walls(h, rel, rough, sway, walls)
			h = _with_fort(h, rel, rough, sway)
			h = _with_trail(h, rel, rough)
			td.heights[vz * td.verts + vx] = h
	for crag in _crags():
		_raise_crag(td, crag, detail)


## An outcrop: a long broken back of three blocks, sinking towards one end, all outcrops tilted
## the same way like the layers of one rock. Crags keep off everything else (_is_used), so they
## simply go on top of the finished ground.
static func _raise_crag(td: TerrainData, crag: Vector3, detail: FastNoiseLite) -> void:
	var middle: Vector2 = _centre(td) + Vector2(crag.x, crag.y)
	var turn: float = GroundDecor.hash01(int(crag.x), int(crag.y), SALT + 5)
	var dir: Vector2 = Vector2.from_angle(-0.6 + 0.9 * turn)
	var step: float = 2.6 + 0.22 * crag.z
	for vz in range(maxi(floori(middle.y - CRAG_REACH), 0), mini(ceili(middle.y + CRAG_REACH), td.verts - 1) + 1):
		for vx in range(maxi(floori(middle.x - CRAG_REACH), 0), mini(ceili(middle.x + CRAG_REACH), td.verts - 1) + 1):
			var off: Vector2 = Vector2(float(vx), float(vz)) - middle
			var rough: float = detail.get_noise_2d(float(vx), float(vz))
			var side: Vector2 = dir.orthogonal() * (turn - 0.5) * 3.0
			var up: float = _block(off + dir * step, crag.z, 1.6, rough)
			up = maxf(up, _block(off - side, crag.z * 0.72, 1.9, rough))
			up = maxf(up, _block(off - dir * step * 1.1, crag.z * 0.42, 1.4, rough))
			td.heights[vz * td.verts + vx] += maxf(up, 0.0)


static func _block(off: Vector2, height: float, top_r: float, rough: float) -> float:
	var far: float = maxf(off.length() + rough * 2.2 - top_r, 0.0)
	return WorldDornwildnis.flank(far, height, CRAG_SLOPE, 0.6, 0.8) + (rough * 0.9 + off.x * 0.12) \
		* smoothstep(1.0, 3.0, height - far * CRAG_SLOPE)


## The rock walls of the low ground.
static func _with_walls(h: float, rel: Vector2, rough: float, sway: float,
		bounds: Array) -> float:
	if rel.y < 50.0:
		return h
	var out: float = h
	for i in range(WALLS.size()):
		if not (bounds[i] as Rect2).has_point(rel):
			continue
		var d: float = _line_distance(rel, WALLS[i]) + rough * 1.5 + sway * 0.8
		if d < WALL_FOOT:
			var top: float = LOW + WALL_HEIGHT + sway * 3.5 + rough * 2.5
			out = maxf(out, lerpf(top, LOW - 0.3, clampf((d - WALL_TOP) / (WALL_FOOT - WALL_TOP), 0.0, 1.0)))
	return out


static func _with_fort(h: float, rel: Vector2, rough: float, sway: float) -> float:
	var off: Vector2 = rel - FORT
	if off.length_squared() > pow(FORT_R + RAMP_LENGTH + 8.0, 2.0):
		return h
	var top: float = HIGH + FORT_HEIGHT
	# The edge wanders, but not beside the ramp.
	var calm: float = smoothstep(7.0, 16.0, absf(off.y)) if off.x < 0.0 else 1.0
	var edge: float = off.length() - FORT_R + (sway * 3.0 + rough * 0.8) * calm
	var out: float = lerpf(top + rough * 0.15, h, clampf(edge / FORT_EDGE, 0.0, 1.0))
	# The ramp: from the plateau's western edge down to the road.
	var along: float = -off.x - (FORT_R - 2.0)
	if along > -2.0 and along < RAMP_LENGTH + 2.0 and absf(off.y) < RAMP_HALF + 3.0:
		var floor_h: float = lerpf(top, HIGH, clampf(along / RAMP_LENGTH, 0.0, 1.0))
		out = lerpf(maxf(floor_h, h - 0.3) if along > RAMP_LENGTH - 4.0 else floor_h, out,
			clampf((absf(off.y) - RAMP_HALF) / 2.2, 0.0, 1.0))
	return out


static func _with_trail(h: float, rel: Vector2, rough: float) -> float:
	if rel.x < 46.0 or rel.x > 142.0 or rel.y < -28.0 or rel.y > 76.0:
		return h
	var at: Vector3 = _trail_at(rel)
	at.x = maxf(at.x + rough * 1.3, 0.0)   # no wall drawn with a ruler
	if at.x > TRAIL_REACH:
		return h
	# Towards both ends the crest sinks away and the way runs out into open ground.
	var open: float = smoothstep(5.0, 15.0, at.z)
	var crest: float = maxf(at.y + TRAIL_CREST + rough * 1.4, h)
	var beside: float = lerpf(crest, h, smoothstep(TRAIL_HALF + TRAIL_WALL + 1.0, TRAIL_REACH, at.x))
	beside = lerpf(h, beside, open)
	return lerpf(at.y + rough * 0.15, beside,
		clampf((at.x - TRAIL_HALF) / TRAIL_WALL, 0.0, 1.0))


# --- The trees --------------------------------------------------------------------------------

## The two places with trees, all full-grown: the harpy's wood and the hidden clump. Returns
## {"wood": count, "clump": count}.
static func plant(td: TerrainData, nav: NavGrid, trees: TreeManager) -> Dictionary:
	var at: Dictionary = sites(td)
	return {
		"wood": _plant(at["wood"], WOOD_R, WOOD_TREES, nav, trees),
		"clump": _plant(at["clump"], CLUMP_R, CLUMP_TREES, nav, trees),
	}


static func _plant(middle: Vector2i, radius: float, count: int, nav: NavGrid, trees: TreeManager) -> int:
	var order: Array[Vector2i] = []
	var reach: int = ceili(radius)
	for z in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			if Vector2(x, z).length() <= radius:
				order.append(middle + Vector2i(x, z))
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return GroundDecor.hash01(a.x, a.y, SALT + 4) < GroundDecor.hash01(b.x, b.y, SALT + 4))
	var planted: int = 0
	for cell in order:
		if planted >= count:
			break
		if trees.can_plant_at(cell, TreeManager.MIN_SPACING - 1):
			trees.spawn_tree(cell, TreeResource.MAX_STAGE)
			planted += 1
	return planted
