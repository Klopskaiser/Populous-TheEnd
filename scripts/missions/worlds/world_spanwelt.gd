class_name WorldSpanwelt extends RefCounted

## Spanwelt (campaign I, mission 2, user spec 2026-12-22): a work world of the harpy, bare
## and dusty, clear-felled down to the stumps, without a sea. In the south-east a terraced
## pit with the great fire on its floor; the muster ground lies on its rim and the
## Fahrweg winds from there past two sawmills down to the fire. A hill in the north-east,
## the barracks off the way in the south-west, and in the north-west the jump stone on its
## hill inside a ring of crags with one gate. Laid out like the planet of the campaign
## menu (DiscPlanet, look "spanwelt").
##
## A mission world, not a skirmish map. The places the mission works with: sites().

const MAP_ID: String = "spanwelt"

## The plain: below Terrain.ROCK_BOTTOM (10 m) nearly everywhere, so it reads as earth.
const LAND: float = 8.4
const HILLS: float = 1.3
const DETAIL: float = 0.4

## The pit: a sandy floor and one ledge, each edge a drop over PIT_WALL cells (still
## steeper than TerrainData.MAX_SLOPE; within a single cell the wall shows saw teeth),
## three ramps out of it.
const PIT: Vector2 = Vector2(40.0, 30.0)          # from the centre
const PIT_FLOOR_R: float = 27.0
const PIT_LEDGE_R: float = 35.0
const PIT_FLOOR: float = 2.5
const PIT_LEDGE: float = 5.45
const PIT_WALL: float = 1.9
const PIT_RIM_R: float = 43.0                     # level ground up to here
const RAMP_IN: float = 24.0
const RAMP_OUT: float = 42.0

## The hill of the third cage.
const HILL: Vector2 = Vector2(62.0, -66.0)
const HILL_R: float = 14.0
const HILL_HEIGHT: float = LAND + 4.5
## The hill of the jump stone, inside a ring of crags with one gate toward the centre.
const STONE: Vector2 = Vector2(-72.0, -58.0)
const STONE_R: float = 9.0
const STONE_HEIGHT: float = LAND + 5.0
const HILL_EDGE: float = 2.2
const HILL_RAMP: float = 15.0
const RING_R: float = 36.0
const RING_HEIGHT: float = 9.0
const RING_SLOPE: float = 1.9
const RING_HALF: float = RING_HEIGHT / RING_SLOPE + 1.0
const GATE_HALF: float = 7.0                      # metres to each side of the gate's axis

const MUSTER_R: float = 15.0


static func _centre(td: TerrainData) -> Vector2:
	return Vector2(float(td.size), float(td.size)) * 0.5


## The named places as cells:
## muster (where she falls), road_1 .. road_4 (the Fahrweg, down to the pit floor), mill_a /
## mill_b (the two sawmills at it), fire (the great fire), wagon (where the cage wagon
## stops), cage_1, ramp_mid / ramp_north (upper ends of the other two ramps), mill_c (the
## sawmill in the middle), cage_2, catapult_1, hill_foot, cage_3, tower_3, barracks, gate,
## cage_4, catapult_2, stone_foot, stone.
static func sites(td: TerrainData) -> Dictionary:
	var c: Vector2 = _centre(td)
	var pit: Vector2 = c + PIT
	var hill: Vector2 = c + HILL
	var stone: Vector2 = c + STONE
	var out: Dictionary = {
		"muster": c + Vector2(80.0, 66.0),
		"road_1": c + Vector2(58.0, 86.0),
		"road_2": c + Vector2(28.0, 88.0),
		"road_3": pit + ramp_dir(0) * (RAMP_OUT + 2.0),
		"road_4": pit + ramp_dir(0) * (RAMP_IN - 4.0),
		"mill_a": c + Vector2(50.0, 101.0),
		"mill_b": c + Vector2(16.0, 104.0),
		"fire": pit,
		"wagon": pit + ramp_dir(0) * 5.0,
		"cage_1": pit + ramp_dir(1).rotated(-0.45) * 19.0,
		"ramp_mid": pit + ramp_dir(1) * (RAMP_OUT + 2.0),
		"ramp_north": pit + ramp_dir(2) * (RAMP_OUT + 2.0),
		"mill_c": c + Vector2(-24.0, 14.0),
		"cage_2": c + Vector2(-24.0, 0.0),
		"catapult_1": c + Vector2(-12.0, 5.0),
		"hill_foot": hill + hill_dir() * (HILL_R + HILL_RAMP + 3.0),
		"cage_3": hill - hill_dir() * 6.0,
		"tower_3": hill + hill_dir() * 5.0,
		"barracks": c + Vector2(-62.0, 60.0),
		"gate": stone + gate_dir() * RING_R,
		"cage_4": stone + gate_dir() * (RING_R + 11.0) + gate_dir().orthogonal() * 7.0,
		"catapult_2": stone + gate_dir() * (RING_R + 8.0) - gate_dir().orthogonal() * 6.0,
		"stone_foot": stone + gate_dir() * (STONE_R + HILL_RAMP + 2.0),
		"stone": stone,
	}
	var cells: Dictionary = {}
	for key in out:
		var p: Vector2 = out[key]
		cells[key] = Vector2i(int(round(p.x)), int(round(p.y)))
	return cells


## Direction of the pit's ramps: 0 = the Fahrweg (south-west), 1 = toward the middle,
## 2 = toward the hill in the north.
static func ramp_dir(i: int) -> Vector2:
	match i:
		0: return Vector2(-0.45, 0.89).normalized()
		1: return Vector2(-0.94, -0.34).normalized()
	return Vector2(0.24, -0.97).normalized()


## The ramp of the hill of the third cage, toward the pit and the middle.
static func hill_dir() -> Vector2:
	return Vector2(-0.6, 0.8)


## From the stone toward the gate (to the centre of the world).
static func gate_dir() -> Vector2:
	return -STONE.normalized()


static func _noise(p_seed: int, freq: float) -> FastNoiseLite:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = p_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = freq
	return n


static func generate(td: TerrainData, p_seed: int) -> void:
	var hills: FastNoiseLite = _noise(p_seed + 3, 0.014)
	var detail: FastNoiseLite = _noise(p_seed + 23, 0.06)
	var c: Vector2 = _centre(td)
	var pit: Vector2 = c + PIT
	var hill: Vector2 = c + HILL
	var stone: Vector2 = c + STONE
	var s: Dictionary = sites(td)
	# Level ground for buildings: [centre, radius].
	var level: Array = [
		[Vector2(s["muster"]), MUSTER_R], [Vector2(s["mill_a"]), 9.0], [Vector2(s["mill_b"]), 9.0],
		[Vector2(s["mill_c"]), 9.0], [Vector2(s["cage_2"]), 6.0], [Vector2(s["barracks"]), 12.0],
		[Vector2(s["cage_4"]), 6.0], [Vector2(s["catapult_2"]), 5.0],
	]
	var gate_angle: float = gate_dir().angle()
	for vz in range(td.verts):
		for vx in range(td.verts):
			var p: Vector2 = Vector2(float(vx), float(vz))
			var rough: float = detail.get_noise_2d(p.x, p.y)
			var h: float = LAND + hills.get_noise_2d(p.x, p.y) * HILLS + rough * DETAIL
			for entry in level:
				var ld: float = p.distance_to(entry[0])
				var lr: float = float(entry[1])
				if ld < lr + 6.0:
					h = lerpf(h, LAND, 1.0 - smoothstep(lr, lr + 6.0, ld))
			h = _hill(h, p.distance_to(hill), HILL_R, HILL_HEIGHT, rough)
			var sd: float = p.distance_to(stone)
			h = _hill(h, sd, STONE_R, STONE_HEIGHT, rough)
			# The crags around the stone: the ring sways and its crest rises and falls,
			# always too steep to climb. At the gate it tapers off.
			var ang: float = (p - stone).angle()
			var sway: float = 1.6 * sin(ang * 3.0 + 0.4) + 0.8 * sin(ang * 8.0 + 1.9)
			var ring: float = absf(sd - RING_R - sway)
			var off: float = absf(angle_difference(ang, gate_angle)) * RING_R
			if ring < RING_HALF + 2.0 and off > GATE_HALF:
				var crag: float = 0.68 + 0.32 * absf(sin(ang * 6.0 + 0.8))
				crag *= smoothstep(GATE_HALF, GATE_HALF + 8.0, off)
				h += WorldDornwildnis.flank(ring, RING_HEIGHT * crag, RING_SLOPE, 1.0, 0.8)
			# The pit.
			var pd: float = p.distance_to(pit)
			if pd < PIT_RIM_R + 8.0:
				h = lerpf(LAND + rough * 0.2, h, smoothstep(PIT_RIM_R, PIT_RIM_R + 8.0, pd))
				h = lerpf(PIT_LEDGE + rough * 0.25, h, _wall(pd, PIT_LEDGE_R))
				h = lerpf(PIT_FLOOR + rough * 0.25, h, _wall(pd, PIT_FLOOR_R))
			td.heights[vz * td.verts + vx] = h

	for i in range(3):
		var dir: Vector2 = ramp_dir(i)
		td.raise_line(pit + dir * RAMP_IN, pit + dir * RAMP_OUT,
			4.0 if i == 0 else 3.0, PIT_FLOOR, LAND, 1.2)
	td.raise_line(hill + hill_dir() * (HILL_R - 1.0), hill + hill_dir() * (HILL_R + HILL_RAMP),
		3.0, HILL_HEIGHT, LAND, 1.2)
	td.raise_line(stone + gate_dir() * (STONE_R - 1.0), stone + gate_dir() * (STONE_R + HILL_RAMP),
		3.5, STONE_HEIGHT, LAND, 1.2)


## 0 inside the wall at `radius`, 1 outside it. The middle of the drop lies half a cell
## out, so along the axes one whole cell is steep and nobody slips through.
static func _wall(dist: float, radius: float) -> float:
	return clampf((dist - radius - 0.5) / PIT_WALL + 0.5, 0.0, 1.0)


## A flat-topped hill whose edge drops over HILL_EDGE cells to level ground.
static func _hill(h: float, dist: float, radius: float, top: float, rough: float) -> float:
	if dist < radius + HILL_EDGE:
		return lerpf(top + rough * 0.2, LAND, clampf((dist - radius) / HILL_EDGE, 0.0, 1.0))
	if dist < radius + HILL_EDGE + 7.0:
		return lerpf(LAND, h, smoothstep(radius + HILL_EDGE, radius + HILL_EDGE + 7.0, dist))
	return h
