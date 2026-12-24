class_name WorldFurtwacht extends RefCounted

## Furtwacht (campaign I, mission 4, user spec 2026-12-23): a river cuts the world in two.
## It springs from the mountain in the east, drops over two steps into a pool (SpringFall)
## and runs west over the rim. Two fords lead across it, one before each camp of the harpy
## on the north bank. The mountain closes the east; a narrow trail behind the spring is the
## third way over (the "back door").
##
## South bank: the camp ground of the werewolf, and the woodcutter's glade at the foot of
## the mountain. Laid out like the planet of the campaign menu (DiscPlanet, "furtwacht").
##
## A mission world, not a skirmish map. The places the mission works with: sites().

const MAP_ID: String = "furtwacht"

const LAND: float = 6.4
const SEA: float = TerrainData.SEA_LEVEL
const HILLS: float = 2.2
const DETAIL: float = 0.4

## The river: its middle line from the pool to the western rim (z over x, from the centre).
const RIVER_HALF: float = 8.0
const RIVER_BANK: float = 5.0
const RIVER_DEPTH: float = 2.4
## The fords (x from the centre): flat sand a hand above the water, long ramps to both banks.
const FORDS: Array[float] = [-58.0, 14.0]
const FORD_HALF: float = 4.5
const FORD_HEIGHT: float = SEA + 0.6
const FORD_RAMP: float = 11.0

## The mountain: a chain from its western head to beyond the rim, stepped like the Dornkamm
## (WorldDornwildnis.terrace), so nobody climbs it beside the trail.
const MOUNTAIN_HEAD: Vector2 = Vector2(78.0, -12.0)
const MOUNTAIN_END: Vector2 = Vector2(170.0, -4.0)
const MOUNTAIN_HEIGHT: float = 27.0
const MOUNTAIN_SLOPE: float = 1.0
const MOUNTAIN_HALF: float = MOUNTAIN_HEIGHT / MOUNTAIN_SLOPE + 4.0

## The trail over the mountain: points (from the centre) with the height of its floor.
const TRAIL: Array[Vector3] = [
	Vector3(86.0, LAND, 40.0), Vector3(97.0, 6.8, 26.0), Vector3(105.0, 13.2, 10.0),
	Vector3(105.0, 15.0, -8.0), Vector3(99.0, 12.6, -25.0), Vector3(90.0, 7.4, -40.0),
	Vector3(80.0, LAND, -52.0)]
const TRAIL_HALF: float = 2.6
const TRAIL_WALL: float = 4.0

## The spring: its lip on the mountain's head, the way the water falls (towards the camera
## and the pool), and the profile of the water along that way:
## (metres from the lip, height of the surface, half width). It starts inside the rock: the
## spring comes out from under the wall at the back.
const LIP: Vector2 = Vector2(66.0, -2.0)
const FALL_DIR: Vector2 = Vector2(-0.4191, 0.9080)
const BROOK_START: float = -13.0
const BROOK_HEIGHT: float = 17.0
const LEDGE_HEIGHT: float = 10.1
const LEDGE_FROM: float = 1.0
const LEDGE_TO: float = 4.3
const FALL_FOOT: float = 6.2
const WATER_PROFILE: Array[Vector3] = [
	Vector3(-13.0, 17.45, 0.9), Vector3(-9.0, 17.25, 1.6), Vector3(-4.0, 17.05, 2.0),
	Vector3(-0.8, 16.95, 2.3), Vector3(0.1, 16.75, 2.4), Vector3(0.8, 15.9, 2.5),
	Vector3(1.35, 14.3, 2.6), Vector3(1.7, 12.4, 2.7), Vector3(1.95, 10.4, 2.9),
	Vector3(2.5, 10.2, 2.9), Vector3(4.0, 10.1, 2.9), Vector3(4.8, 9.85, 3.0),
	Vector3(5.5, 8.9, 3.2), Vector3(6.1, 7.1, 3.3), Vector3(6.55, 4.9, 3.5),
	Vector3(6.85, 1.9, 3.8)]
const POOL: Vector2 = Vector2(60.4, 10.2)
const POOL_R: float = 9.5

const CAMP: Vector2 = Vector2(-14.0, 74.0)
const CAMP_R: float = 19.0
const GLADE: Vector2 = Vector2(62.0, 56.0)
const GLADE_R: float = 9.0
const RIGHT_BASE: Vector2 = Vector2(42.0, -70.0)
const RIGHT_BASE_R: float = 20.0
const LEFT_BASE: Vector2 = Vector2(-60.0, -66.0)
const LEFT_BASE_R: float = 24.0


static func _centre(td: TerrainData) -> Vector2:
	return Vector2(float(td.size), float(td.size)) * 0.5


## Middle line of the river: z at `x` (both from the centre).
static func river_z(x: float) -> float:
	var free: float = smoothstep(0.0, 40.0, POOL.x - x)
	return POOL.y + free * (5.0 * sin((x - POOL.x) * 0.045) - 4.0)


## The named places as cells: camp (where she arrives), circle, glade (the woodcutter),
## trail_foot / trail_mid / trail_end, hall (Technikerhütte), stone (half dug out),
## right_base, left_base, ford_1 / ford_2 (middle of the fords, west first), post_1 /
## post_2 (the armies on the north bank), landing_1 / landing_2 (south of the fords), pool.
static func sites(td: TerrainData) -> Dictionary:
	var c: Vector2 = _centre(td)
	var out: Dictionary = {
		"camp": c + CAMP,
		"circle": c + CAMP + Vector2(4.0, 13.0),
		"glade": c + GLADE,
		"trail_foot": c + _flat(TRAIL[0]),
		"trail_mid": c + _flat(TRAIL[3]),
		"trail_end": c + _flat(TRAIL[-1]),
		"hall": c + RIGHT_BASE + Vector2(2.0, -2.0),
		"stone": c + RIGHT_BASE + Vector2(-15.0, -10.0),
		"right_base": c + RIGHT_BASE,
		"left_base": c + LEFT_BASE,
		"pool": c + POOL,
	}
	for i in range(FORDS.size()):
		var x: float = FORDS[i]
		out["ford_%d" % (i + 1)] = c + Vector2(x, river_z(x))
		out["post_%d" % (i + 1)] = c + Vector2(x, river_z(x) - RIVER_HALF - FORD_RAMP - 6.0)
		out["landing_%d" % (i + 1)] = c + Vector2(x, river_z(x) + RIVER_HALF + FORD_RAMP + 2.0)
	var cells: Dictionary = {}
	for key in out:
		var p: Vector2 = out[key]
		cells[key] = Vector2i(int(round(p.x)), int(round(p.y)))
	return cells


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## The trail as map positions, foot to end (markers, clearing the trees, tests).
static func trail_points(td: TerrainData) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for p in TRAIL:
		out.append(_centre(td) + _flat(p))
	return out


## [distance to the trail, height of its floor at the nearest point] of `rel`.
static func _trail_at(rel: Vector2) -> Vector2:
	var best: Vector2 = Vector2(INF, LAND)
	for i in range(1, TRAIL.size()):
		var a: Vector2 = _flat(TRAIL[i - 1])
		var ab: Vector2 = _flat(TRAIL[i]) - a
		var t: float = clampf((rel - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var dist: float = rel.distance_to(a + ab * t)
		if dist < best.x:
			best = Vector2(dist, lerpf(TRAIL[i - 1].y, TRAIL[i].y, t))
	return best


static func _noise(p_seed: int, freq: float) -> FastNoiseLite:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = p_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = freq
	return n


static func generate(td: TerrainData, p_seed: int) -> void:
	var hills: FastNoiseLite = _noise(p_seed + 11, 0.018)
	var detail: FastNoiseLite = _noise(p_seed + 37, 0.06)
	var c: Vector2 = _centre(td)
	# Level ground: [centre, radius].
	var level: Array = [[CAMP, CAMP_R], [GLADE, GLADE_R], [RIGHT_BASE, RIGHT_BASE_R],
		[LEFT_BASE, LEFT_BASE_R], [_flat(TRAIL[0]), 5.0], [_flat(TRAIL[-1]), 5.0]]
	for x in FORDS:
		level.append([Vector2(x, river_z(x) - RIVER_HALF - FORD_RAMP - 6.0), 11.0])
		level.append([Vector2(x, river_z(x) + RIVER_HALF + FORD_RAMP + 4.0), 6.0])
	for vz in range(td.verts):
		for vx in range(td.verts):
			var rel: Vector2 = Vector2(float(vx), float(vz)) - c
			var rough: float = detail.get_noise_2d(float(vx), float(vz))
			var h: float = LAND + hills.get_noise_2d(float(vx), float(vz)) * HILLS + rough * DETAIL
			for entry in level:
				var ld: float = rel.distance_to(entry[0])
				var lr: float = float(entry[1])
				if ld < lr + 7.0:
					h = lerpf(h, LAND, 1.0 - smoothstep(lr, lr + 7.0, ld))
			h = _with_river(h, rel, rough)
			h = _with_mountain(h, rel, rough)
			h = _with_spring(h, rel, rough)
			td.heights[vz * td.verts + vx] = h


static func _with_river(h: float, rel: Vector2, rough: float) -> float:
	if rel.x > POOL.x:
		return h
	var d: float = absf(rel.y - river_z(rel.x))
	if d > RIVER_HALF + FORD_RAMP + 1.0:
		return h
	var edge: float = d + rough * 1.6
	var wet: float = lerpf(SEA - RIVER_DEPTH, h, smoothstep(RIVER_HALF - 3.0, RIVER_HALF + RIVER_BANK, edge))
	var off: float = INF
	for x in FORDS:
		off = minf(off, absf(rel.x - x))
	var dry: float = lerpf(FORD_HEIGHT, h, smoothstep(RIVER_HALF - 1.0, RIVER_HALF + FORD_RAMP, d))
	return lerpf(dry, wet, smoothstep(FORD_HALF, FORD_HALF + 5.0, off))


static func _with_mountain(h: float, rel: Vector2, rough: float) -> float:
	var axis: Vector2 = MOUNTAIN_END - MOUNTAIN_HEAD
	var t: float = clampf((rel - MOUNTAIN_HEAD).dot(axis) / axis.length_squared(), 0.0, 1.0)
	var along: float = t * axis.length()
	var sway: float = (2.6 * sin(along * 0.11 + 0.6) + 1.4 * sin(along * 0.27)) * smoothstep(4.0, 20.0, along)
	var side: float = signf(rel.y - (MOUNTAIN_HEAD.y + axis.y * t))
	var d: float = maxf(rel.distance_to(MOUNTAIN_HEAD + axis * t) + side * sway, 0.0)
	# Gullies and spurs: the foot wanders in and out along the chain.
	d = maxf(d + 1.8 * sin(along * 0.42 + rel.y * 0.10) * smoothstep(3.0, 14.0, along), 0.0)
	var out: float = h
	if d < MOUNTAIN_HALF + 4.0:
		# Two peaks with a saddle for the trail between them.
		var crest: float = MOUNTAIN_HEIGHT + 4.5 * sin(along * 0.16 + 0.4) + rough * 2.0
		var rise: float = WorldDornwildnis.flank(d, crest, MOUNTAIN_SLOPE, 1.6, 1.6)
		out += WorldDornwildnis.terrace(rise) + rough * 0.8 * minf(rise / 15.0, 1.0)
	var trail: Vector2 = _trail_at(rel)
	if trail.x < TRAIL_HALF + TRAIL_WALL:
		out = lerpf(trail.y + rough * 0.15, out, smoothstep(TRAIL_HALF, TRAIL_HALF + TRAIL_WALL, trail.x))
	return out


## The brook in its notch, the two steps and the pool below them.
static func _with_spring(h: float, rel: Vector2, rough: float) -> float:
	var out: float = h
	var pd: float = rel.distance_to(POOL) + rough * 1.5
	if pd < POOL_R + 4.0:
		out = lerpf(SEA - RIVER_DEPTH, out, smoothstep(POOL_R - 2.5, POOL_R + 4.0, pd))
	var off: Vector2 = rel - LIP
	var s: float = off.dot(FALL_DIR)
	var side: float = absf(off.dot(FALL_DIR.orthogonal()))
	if s < BROOK_START - 2.0 or s > FALL_FOOT + 1.5 or side > 9.0:
		return out
	var bed: float
	if s < LEDGE_FROM:
		bed = lerpf(BROOK_HEIGHT - 0.6, LEDGE_HEIGHT - 0.7, smoothstep(-0.3, LEDGE_FROM, s))
	else:
		bed = lerpf(LEDGE_HEIGHT - 0.7, SEA - RIVER_DEPTH, smoothstep(LEDGE_TO, FALL_FOOT, s))
	var half: float = lerpf(1.6, 3.2, smoothstep(-10.0, 0.0, s))
	# Rock shoulders beside the water: never lower than the water they hold back.
	var hold: float = lerpf(BROOK_HEIGHT + 1.6, LEDGE_HEIGHT + 1.8, smoothstep(0.0, 2.5, s))
	hold = lerpf(hold, SEA + 1.2, smoothstep(LEDGE_TO, FALL_FOOT + 1.0, s))
	var wall: float = maxf(out, lerpf(hold, out, smoothstep(5.5, 9.0, side)))
	var back: float = smoothstep(BROOK_START - 1.5, BROOK_START + 0.5, s)
	return lerpf(out, lerpf(bed, wall, smoothstep(half, half + 1.8, side)), back)


## Where the water's surface lies at profile point `p` (world, `side` metres to its left).
static func water_point(td: TerrainData, p: Vector3, side: float) -> Vector3:
	var at: Vector2 = _centre(td) + LIP + FALL_DIR * p.x + FALL_DIR.orthogonal() * side
	return Vector3(at.x, p.y, at.y)


## The feet of the two drops, for SpringFall: [metres along, height, foam radius, mist share].
const FALL_STEPS: Array = [[2.3, LEDGE_HEIGHT, 2.7, 0.45], [7.0, SEA, 5.4, 1.0]]
## Boulders around the water: metres along, height of the middle, metres to the side, size.
const BOULDERS: Array[Vector4] = [
	Vector4(-0.4, 17.3, 3.3, 2.6), Vector4(-0.7, 17.2, -3.3, 2.2), Vector4(0.3, 16.9, 0.5, 1.1),
	Vector4(3.6, 10.4, 4.2, 2.4), Vector4(4.0, 10.2, -4.0, 3.4), Vector4(4.6, 9.9, -1.0, 1.2),
	Vector4(7.2, 2.2, 5.6, 3.0), Vector4(8.6, 2.0, -5.8, 3.4), Vector4(9.8, 1.9, 4.4, 1.6),
	Vector4(10.6, 1.8, -3.2, 1.5), Vector4(-6.0, 17.6, 3.0, 1.8), Vector4(-9.0, 17.8, -2.7, 2.0)]


## The animated waterfall of this world.
static func create_fall(td: TerrainData) -> SpringFall:
	return SpringFall.create(WATER_PROFILE, _centre(td) + LIP, FALL_DIR, FALL_STEPS, BOULDERS,
		WorldLook.for_map(MAP_ID))
