class_name WorldDornwildnis extends RefCounted

## Dornwildnis (campaign I, mission 1, user spec 2026-12-20): the werewolf's home, a
## forest world of the doubled edge without a sea. A sharp rock ridge (the Dornkamm)
## runs from the north-west rim to the south-east rim and cuts the wolf's den in the
## south-west off the harpy's people in the north-east. Two ways lead through it: the
## Holzweg, a wide, guarded cut, and the Wildwechsel, a narrow trail far in the north-west.
## Beyond the ridge lie a lumber camp and, on a low hard-edged terrace, the village
## Federhang with its totem.
##
## A mission world, not a skirmish map: one way in, no equal start places. The named
## places the mission script works with come from sites().

const MAP_ID: String = "dornwildnis"

const LAND: float = 6.8
const SEA: float = TerrainData.SEA_LEVEL

## The ridge: its line lies RIDGE_OFFSET cells from the centre toward the south-west and
## sways around it; a tent profile RIDGE_HALF cells to each side, nowhere walkable.
const RIDGE_OFFSET: float = 38.0
const RIDGE_HALF: float = 7.0
const RIDGE_HEIGHT: float = 26.0
## The two passes, as positions along the ridge (0 = the point nearest the centre,
## positive = toward the south-east), and their half widths.
const ROAD_U: float = 30.0
const ROAD_HALF: float = 6.0
const TRAIL_U: float = -92.0
const TRAIL_HALF: float = 3.5

## The den: a rock horseshoe open toward the north-east around a level hollow.
const DEN_OFFSET: Vector2 = Vector2(-82.0, 64.0)
const DEN_RING: float = 11.0
const DEN_RING_HALF: float = 3.0
const DEN_RING_HEIGHT: float = 9.0
const DEN_OPENING: float = 0.95        # radians to each side of the north-east

## The village terrace (hard edge all round, two ramps) and the totem knoll on it.
const VILLAGE_DIST: float = 70.0       # from the centre toward the north-east
const VILLAGE_R: float = 27.0
const VILLAGE_HEIGHT: float = LAND + 3.5
const RAMP_LENGTH: float = 15.0
const GATE_RAMP_HALF: float = 4.0
const BACK_RAMP_HALF: float = 2.4
const TOTEM_DIST: float = 15.0         # from the village centre toward the north-east
const KNOLL_R: float = 4.5
const KNOLL_RISE: float = 1.4

## The lumber camp (a levelled clearing behind the Holzweg) and the pond.
const CAMP_R: float = 16.0
const POND_R: float = 11.0
const POND_DEPTH: float = 3.0

## Rock outcrops scattered through the forest; kept away from every named place.
const ROCK_THRESHOLD: float = 0.55
const ROCK_GAIN: float = 60.0
const ROCK_MAX: float = 9.0

const SQRT_HALF: float = 0.70710678
## Unit vectors: toward the south-west (the den's side) and along the ridge (to the south-east).
const SW: Vector2 = Vector2(-SQRT_HALF, SQRT_HALF)
const ALONG: Vector2 = Vector2(SQRT_HALF, SQRT_HALF)


## How far the ridge line lies from the centre toward the south-west at position `u`.
static func ridge_offset(u: float) -> float:
	return RIDGE_OFFSET + 6.0 * sin(u * 0.045) + 3.0 * sin(u * 0.11 + 1.3)


static func _centre(td: TerrainData) -> Vector2:
	return Vector2(float(td.size), float(td.size)) * 0.5


## Point on the ridge line at `u`, moved `across` cells toward the south-west
## (negative = north-east, the village side).
static func ridge_point(td: TerrainData, u: float, across: float = 0.0) -> Vector2:
	return _centre(td) + SW * (ridge_offset(u) + across) + ALONG * u


## The named places of the world as cells:
## den, road (the Holzweg in the ridge), road_south / road_north (its two ends),
## trail (the Wildwechsel), trail_south / trail_north, camp (lumber camp), pond,
## village (terrace centre), gate_top / gate_foot (main ramp), back_top / back_foot
## (rear ramp), totem.
static func sites(td: TerrainData) -> Dictionary:
	var c: Vector2 = _centre(td)
	var village: Vector2 = c - SW * VILLAGE_DIST
	var back_dir: Vector2 = -ALONG
	var out: Dictionary = {
		"den": c + DEN_OFFSET,
		"road": ridge_point(td, ROAD_U),
		"road_south": ridge_point(td, ROAD_U, 16.0),
		"road_north": ridge_point(td, ROAD_U, -16.0),
		"trail": ridge_point(td, TRAIL_U),
		"trail_south": ridge_point(td, TRAIL_U, 14.0),
		"trail_north": ridge_point(td, TRAIL_U, -14.0),
		"camp": ridge_point(td, ROAD_U + 12.0, -34.0),
		"pond": c - SW * 22.0 - ALONG * 62.0,
		"village": village,
		"gate_top": village + SW * (VILLAGE_R - 3.0),
		"gate_foot": village + SW * (VILLAGE_R + RAMP_LENGTH + 2.0),
		"back_top": village + back_dir * (VILLAGE_R - 3.0),
		"back_foot": village + back_dir * (VILLAGE_R + RAMP_LENGTH + 2.0),
		"totem": village - SW * TOTEM_DIST,
	}
	var cells: Dictionary = {}
	for key in out:
		var p: Vector2 = out[key]
		cells[key] = Vector2i(int(round(p.x)), int(round(p.y)))
	return cells


static func _noise(p_seed: int, freq: float) -> FastNoiseLite:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = p_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = freq
	return n


static func generate(td: TerrainData, p_seed: int) -> void:
	var hills: FastNoiseLite = _noise(p_seed, 0.012)
	var detail: FastNoiseLite = _noise(p_seed + 17, 0.05)
	var rocks: FastNoiseLite = _noise(p_seed + 41, 0.06)
	var c: Vector2 = _centre(td)
	var s: Dictionary = sites(td)
	var den: Vector2 = c + DEN_OFFSET
	var village: Vector2 = c - SW * VILLAGE_DIST
	var totem: Vector2 = village - SW * TOTEM_DIST
	var camp: Vector2 = Vector2(s["camp"])
	var pond: Vector2 = Vector2(s["pond"])
	var north_east: float = (-SW).angle()
	# Places the outcrops keep clear of: [centre, radius].
	var clear: Array = [
		[den, DEN_RING + 14.0], [village, VILLAGE_R + RAMP_LENGTH + 10.0],
		[camp, CAMP_R + 8.0], [pond, POND_R + 6.0],
		[Vector2(s["road_south"]), 14.0], [Vector2(s["road_north"]), 14.0],
		[Vector2(s["trail_south"]), 12.0], [Vector2(s["trail_north"]), 12.0],
	]
	for vz in range(td.verts):
		for vx in range(td.verts):
			var p: Vector2 = Vector2(float(vx), float(vz))
			var rel: Vector2 = p - c
			var across: float = rel.dot(SW)
			var u: float = rel.dot(ALONG)
			var h: float = LAND + hills.get_noise_2d(p.x, p.y) * 2.4 \
				+ detail.get_noise_2d(p.x, p.y) * 0.6

			# Rock outcrops (before everything else, so the named places level them).
			var rock: float = rocks.get_noise_2d(p.x, p.y)
			var ridge_dist: float = absf(across - ridge_offset(u))
			if rock > ROCK_THRESHOLD and ridge_dist > RIDGE_HALF + 4.0:
				var open: bool = true
				for entry in clear:
					if p.distance_to(entry[0]) < float(entry[1]):
						open = false
						break
				if open:
					h += minf(ROCK_MAX, (rock - ROCK_THRESHOLD) * ROCK_GAIN)

			# The lumber camp: a levelled clearing.
			var cd: float = p.distance_to(camp)
			if cd < CAMP_R + 6.0:
				h = lerpf(h, LAND + 0.2, 1.0 - smoothstep(CAMP_R, CAMP_R + 6.0, cd))

			# The pond.
			var pd: float = p.distance_to(pond)
			if pd < POND_R:
				h = lerpf(h, SEA - POND_DEPTH, minf(1.0, (1.0 - smoothstep(0.0, POND_R, pd)) * 1.8))

			# The den: level hollow inside a rock horseshoe that opens to the north-east.
			var dd: float = p.distance_to(den)
			if dd < DEN_RING + DEN_RING_HALF + 5.0:
				h = lerpf(h, LAND + 0.3,
					1.0 - smoothstep(DEN_RING - 2.0, DEN_RING + DEN_RING_HALF + 5.0, dd))
				# Crags, not a wall: the ring sways in and out and its crest rises and
				# falls (5.6 to 9 m, always too steep to climb).
				var ang: float = (p - den).angle()
				var sway: float = 1.4 * sin(ang * 3.0 + 0.7) + 0.8 * sin(ang * 7.0 + 2.1)
				var ring: float = absf(dd - DEN_RING - sway)
				var off: float = absf(angle_difference(ang, north_east))
				if ring < DEN_RING_HALF and off > DEN_OPENING:
					var crag: float = 0.62 + 0.38 * absf(sin(ang * 5.0 + 1.3))
					h += DEN_RING_HEIGHT * crag * (DEN_RING_HALF - ring) / DEN_RING_HALF

			# The village terrace: flat top, the edge drops within one cell.
			var vd: float = p.distance_to(village)
			if vd < VILLAGE_R + 1.0:
				h = lerpf(VILLAGE_HEIGHT, minf(h, LAND + 0.5),
					clampf(vd - VILLAGE_R, 0.0, 1.0))
				# The totem knoll: a low rise with a level top.
				var td2: float = p.distance_to(totem)
				if td2 < KNOLL_R + 4.0 and vd < VILLAGE_R:
					h += KNOLL_RISE * (1.0 - smoothstep(KNOLL_R, KNOLL_R + 4.0, td2))
			elif vd < VILLAGE_R + 8.0:
				# Level ground at the foot, so the drop is a clean wall all round.
				h = lerpf(minf(h, LAND + 0.5), h, smoothstep(VILLAGE_R + 1.0, VILLAGE_R + 8.0, vd))

			# The ridge, a sharp crest; open only in the two passes.
			if ridge_dist < RIDGE_HALF:
				var in_pass: bool = absf(u - ROAD_U) <= ROAD_HALF \
					or absf(u - TRAIL_U) <= TRAIL_HALF
				if in_pass:
					h = LAND + detail.get_noise_2d(p.x, p.y) * 0.3
				else:
					h += RIDGE_HEIGHT * (RIDGE_HALF - ridge_dist) / RIDGE_HALF
			td.heights[vz * td.verts + vx] = h

	# The two ramps onto the terrace: the gate toward the lumber camp, the rear one
	# toward the pond.
	td.raise_line(village + SW * (VILLAGE_R - 1.0), village + SW * (VILLAGE_R + RAMP_LENGTH),
		GATE_RAMP_HALF, VILLAGE_HEIGHT, LAND + 0.3, 1.0)
	td.raise_line(village - ALONG * (VILLAGE_R - 1.0),
		village - ALONG * (VILLAGE_R + RAMP_LENGTH),
		BACK_RAMP_HALF, VILLAGE_HEIGHT, LAND + 0.3, 1.0)
