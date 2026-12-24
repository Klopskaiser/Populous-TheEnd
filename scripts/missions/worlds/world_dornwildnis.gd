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
## sways around it. A mountain chain, not a wall (user report 2026-12-21: "komplett
## senkrechte Hänge"): on average its flanks rise RIDGE_SLOPE metres per cell (45
## degrees), but in steps (terrace()): rock bands of about 64 degrees, steeper than
## TerrainData.MAX_SLOPE in every direction, with sloping ledges between them. Every way
## up crosses a rock band, so the ridge stays closed outside the passes. A rounded crest
## (RIDGE_CREST_ROUND), a soft foot (RIDGE_TOE). Its height rises and falls along the
## chain between RIDGE_HEIGHT - RIDGE_HEIGHT_VAR / 2 and RIDGE_HEIGHT + RIDGE_HEIGHT_VAR:
## the high peaks carry snow (WorldLook.snow_height), on the ledges above all.
## RIDGE_HALF is the widest flank (at the highest peak); everything that has to keep
## clear of the ridge measures from it.
const RIDGE_OFFSET: float = 38.0
const RIDGE_HEIGHT: float = 19.0
const RIDGE_HEIGHT_VAR: float = 10.0
const RIDGE_SLOPE: float = 1.0
const RIDGE_CREST_ROUND: float = 2.5
const RIDGE_TOE: float = 1.6
const RIDGE_HALF: float = (RIDGE_HEIGHT + RIDGE_HEIGHT_VAR) / RIDGE_SLOPE + 2.0
## The rock steps of the flanks (terrace()): from TERRACE_START metres on, every
## TERRACE_STEP metres of the plain flank become a rock band (TERRACE_CLIFF of the way
## across, rising TERRACE_STEP * (1 - TERRACE_LEDGE)) and a ledge (the rest, rising
## TERRACE_STEP * TERRACE_LEDGE). Rock band slope = RIDGE_SLOPE * (1 - LEDGE) / CLIFF.
const TERRACE_START: float = 2.0
const TERRACE_STEP: float = 5.0
const TERRACE_CLIFF: float = 0.38
const TERRACE_LEDGE: float = 0.2
## The pass ends lie this far from the ridge line.
const PASS_END: float = RIDGE_HALF + 5.0
## The two passes, as positions along the ridge (0 = the point nearest the centre,
## positive = toward the south-east), and their half widths.
const ROAD_U: float = 30.0
const ROAD_HALF: float = 6.0
const TRAIL_U: float = -92.0
const TRAIL_HALF: float = 3.5

## The den: a rock horseshoe open toward the north-east around a level hollow. Its crags
## have flanks of DEN_RING_SLOPE (radial: steeper than MAX_SLOPE in every direction).
const DEN_OFFSET: Vector2 = Vector2(-82.0, 64.0)
const DEN_RING: float = 11.0
const DEN_RING_HEIGHT: float = 7.5
const DEN_RING_SLOPE: float = 1.8
const DEN_RING_HALF: float = DEN_RING_HEIGHT / DEN_RING_SLOPE + 1.0
const DEN_OPENING: float = 0.95        # radians to each side of the north-east

## The clearing before the den's opening where the first deer grazes (user spec
## 2026-12-23): its place along the ridge line and how far south-west of it.
const CLEARING_U: float = -22.0
const CLEARING_ACROSS: float = 47.0
const CLEARING_R: float = 9.0

## The village terrace (an edge too steep to climb all round, two ramps) and the totem
## knoll on it. The edge drops over VILLAGE_EDGE cells.
const VILLAGE_DIST: float = 70.0       # from the centre toward the north-east
const VILLAGE_R: float = 27.0
const VILLAGE_HEIGHT: float = LAND + 3.5
const VILLAGE_EDGE: float = 2.3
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

## Rock outcrops scattered through the forest; kept away from every named place. Broad,
## low knolls (2026-12-21, they were needles and then still shards): the noise above
## ROCK_THRESHOLD ramps over ROCK_RAMP into ROCK_MAX metres with a smoothstep, so tops
## are round, and the noise is slow enough that the sides stay under about 1 m per cell.
## Toward a named place or the ridge they fade out over ROCK_FADE cells, not in a cut.
const ROCK_THRESHOLD: float = 0.42
const ROCK_RAMP: float = 0.5
const ROCK_MAX: float = 4.0
const ROCK_FREQ: float = 0.025
const ROCK_FADE: float = 8.0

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
## den, clearing (before its opening), road (the Holzweg in the ridge), road_south / road_north (its two ends),
## trail (the Wildwechsel), trail_south / trail_north, camp (lumber camp), pond,
## village (terrace centre), gate_top / gate_foot (main ramp), back_top / back_foot
## (rear ramp), totem.
static func sites(td: TerrainData) -> Dictionary:
	var c: Vector2 = _centre(td)
	var village: Vector2 = c - SW * VILLAGE_DIST
	var back_dir: Vector2 = -ALONG
	var out: Dictionary = {
		"den": c + DEN_OFFSET,
		"clearing": ridge_point(td, CLEARING_U, CLEARING_ACROSS),
		"road": ridge_point(td, ROAD_U),
		"road_south": ridge_point(td, ROAD_U, PASS_END),
		"road_north": ridge_point(td, ROAD_U, -PASS_END),
		"trail": ridge_point(td, TRAIL_U),
		"trail_south": ridge_point(td, TRAIL_U, PASS_END),
		"trail_north": ridge_point(td, TRAIL_U, -PASS_END),
		"camp": ridge_point(td, ROAD_U + 12.0, -(PASS_END + CAMP_R + 4.0)),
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


## Thorn thickets of the Dornwildnis (2026-12-21, the world's name): centres on a
## coarse grid (THICKET_GRID cells), every THICKET_SHARE-th one by hash, out in the
## forest only: off the ridge and its feet, away from every named place, the den,
## the village with its ramps, the camp and the pond, so no way of the mission runs
## through one.
const THICKET_GRID: int = 13
const THICKET_SHARE: float = 0.45
const THICKET_KEEP_CLEAR: float = 20.0

static func thicket_spots(td: TerrainData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var c: Vector2 = _centre(td)
	var s: Dictionary = sites(td)
	var village: Vector2 = Vector2(s["village"])
	var den: Vector2 = c + DEN_OFFSET
	@warning_ignore("integer_division")
	var steps: int = td.size / THICKET_GRID
	for gz in range(steps):
		for gx in range(steps):
			var i: int = gz * steps + gx
			if GroundDecor.hash01(gx, gz, 4401) > THICKET_SHARE:
				continue
			var p: Vector2 = Vector2(
				(float(gx) + 0.2 + 0.6 * GroundDecor.hash01(i, 1, 4402)) * float(THICKET_GRID),
				(float(gz) + 0.2 + 0.6 * GroundDecor.hash01(i, 2, 4403)) * float(THICKET_GRID))
			var cell: Vector2i = Vector2i(int(p.x), int(p.y))
			if not td.in_disc(cell) or p.distance_to(c) > float(td.size) * 0.5 - 10.0:
				continue
			var rel: Vector2 = p - c
			if absf(rel.dot(SW) - ridge_offset(rel.dot(ALONG))) < RIDGE_HALF + 10.0:
				continue
			if p.distance_to(den) < DEN_RING + DEN_RING_HALF + 14.0 \
					or p.distance_to(village) < VILLAGE_R + RAMP_LENGTH + 12.0:
				continue
			var near: bool = false
			for key in s:
				if p.distance_to(Vector2(s[key])) < THICKET_KEEP_CLEAR:
					near = true
					break
			if not near:
				out.append(cell)
	return out


static func _noise(p_seed: int, freq: float) -> FastNoiseLite:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = p_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = freq
	return n


## Height a rounded flank of `slope` adds at `dist` from its crest line, for a crest of
## `height`: a hyperbola (round top over `crest_round` cells, straight flank below), then
## a soft foot over `toe` metres instead of a kink at the ground.
static func flank(dist: float, height: float, slope: float, crest_round: float, toe: float) -> float:
	var x: float = height - slope * (sqrt(dist * dist + crest_round * crest_round) - crest_round)
	if x < -slope * 8.0:
		return 0.0   # far below the foot (what is cut off here is a few centimetres)
	return 0.5 * (x + sqrt(x * x + toe * toe))


## The rock steps of a ridge flank: `rise` metres of plain flank (RIDGE_SLOPE) become a
## band of rock and a ledge per TERRACE_STEP. Monotonic, equal to `rise` at every step
## boundary and below TERRACE_START (the soft foot stays as it is).
static func terrace(rise: float) -> float:
	if rise <= TERRACE_START:
		return rise
	var t: float = (rise - TERRACE_START) / TERRACE_STEP
	var k: float = floorf(t)
	var f: float = t - k
	var g: float
	if f < TERRACE_CLIFF:
		g = f / TERRACE_CLIFF * (1.0 - TERRACE_LEDGE)
	else:
		g = (1.0 - TERRACE_LEDGE) + (f - TERRACE_CLIFF) / (1.0 - TERRACE_CLIFF) * TERRACE_LEDGE
	return TERRACE_START + (k + g) * TERRACE_STEP


## Crest height of the ridge at `u` (above the ground), without the passes.
static func ridge_crest(peaks: FastNoiseLite, u: float) -> float:
	var n: float = peaks.get_noise_1d(u)   # -1 .. 1, mostly -0.6 .. 0.6
	return RIDGE_HEIGHT + RIDGE_HEIGHT_VAR * clampf(n * 1.6, -0.5, 1.0)


static func generate(td: TerrainData, p_seed: int) -> void:
	var hills: FastNoiseLite = _noise(p_seed, 0.012)
	var detail: FastNoiseLite = _noise(p_seed + 17, 0.05)
	var rocks: FastNoiseLite = _noise(p_seed + 41, ROCK_FREQ)
	var peaks: FastNoiseLite = _noise(p_seed + 59, 0.028)
	var c: Vector2 = _centre(td)
	var s: Dictionary = sites(td)
	var den: Vector2 = c + DEN_OFFSET
	var village: Vector2 = c - SW * VILLAGE_DIST
	var totem: Vector2 = village - SW * TOTEM_DIST
	var camp: Vector2 = Vector2(s["camp"])
	var pond: Vector2 = Vector2(s["pond"])
	var clearing: Vector2 = Vector2(s["clearing"])
	var north_east: float = (-SW).angle()
	# Places the outcrops keep clear of: [centre, radius].
	var clear: Array = [
		[den, DEN_RING + 14.0], [village, VILLAGE_R + RAMP_LENGTH + 10.0],
		[camp, CAMP_R + 8.0], [pond, POND_R + 6.0], [clearing, CLEARING_R + 6.0],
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
				var fade: float = smoothstep(RIDGE_HALF + 4.0, RIDGE_HALF + 4.0 + ROCK_FADE, ridge_dist)
				for entry in clear:
					fade = minf(fade, smoothstep(float(entry[1]), float(entry[1]) + ROCK_FADE,
						p.distance_to(entry[0])))
				h += fade * ROCK_MAX * smoothstep(0.0, 1.0, (rock - ROCK_THRESHOLD) / ROCK_RAMP)

			# The lumber camp: a levelled clearing.
			var cd: float = p.distance_to(camp)
			if cd < CAMP_R + 6.0:
				h = lerpf(h, LAND + 0.2, 1.0 - smoothstep(CAMP_R, CAMP_R + 6.0, cd))

			# The clearing before the den.
			var gd: float = p.distance_to(clearing)
			if gd < CLEARING_R + 6.0:
				h = lerpf(h, LAND + 0.2, 1.0 - smoothstep(CLEARING_R, CLEARING_R + 6.0, gd))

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
				if ring < DEN_RING_HALF + 2.0 and off > DEN_OPENING:
					var crag: float = 0.62 + 0.38 * absf(sin(ang * 5.0 + 1.3))
					# The two ends of the horseshoe taper off instead of ending in a cut.
					crag *= smoothstep(DEN_OPENING, DEN_OPENING + 0.3, off)
					h += flank(ring, DEN_RING_HEIGHT * crag, DEN_RING_SLOPE, 1.0, 0.8)

			# The village terrace: flat top, the edge drops within one cell.
			var vd: float = p.distance_to(village)
			if vd < VILLAGE_R + VILLAGE_EDGE:
				h = lerpf(VILLAGE_HEIGHT, minf(h, LAND + 0.5),
					smoothstep(VILLAGE_R, VILLAGE_R + VILLAGE_EDGE, vd))
				# The totem knoll: a low rise with a level top.
				var td2: float = p.distance_to(totem)
				if td2 < KNOLL_R + 4.0 and vd < VILLAGE_R:
					h += KNOLL_RISE * (1.0 - smoothstep(KNOLL_R, KNOLL_R + 4.0, td2))
			elif vd < VILLAGE_R + VILLAGE_EDGE + 7.0:
				# Level ground at the foot, so the drop is a clean edge all round.
				h = lerpf(minf(h, LAND + 0.5), h,
					smoothstep(VILLAGE_R + VILLAGE_EDGE, VILLAGE_R + VILLAGE_EDGE + 7.0, vd))

			# The ridge; open only in the two passes. A pass is a saddle: a level floor
			# between walls that rise at the flank slope, not a cut.
			if ridge_dist < RIDGE_HALF + 8.0:
				var pass_d: float = minf(absf(u - ROAD_U) - ROAD_HALF, absf(u - TRAIL_U) - TRAIL_HALF)
				var crest: float = ridge_crest(peaks, u)
				if pass_d < 6.0:
					# Closer to a pass the crest comes down to the floor.
					crest = minf(crest, RIDGE_SLOPE * maxf(pass_d, 0.0))
					# The floor of the pass is level ground.
					var floor_w: float = 1.0 - smoothstep(0.0, 6.0, pass_d)
					floor_w *= 1.0 - smoothstep(RIDGE_HALF, RIDGE_HALF + 8.0, ridge_dist)
					h = lerpf(h, LAND + detail.get_noise_2d(p.x, p.y) * 0.3, floor_w)
				if crest > 0.0:
					var rise: float = flank(ridge_dist, crest, RIDGE_SLOPE, RIDGE_CREST_ROUND, RIDGE_TOE)
					# Rock steps, and a little roughness that grows with the height (kept
					# small: it must not soften a rock band below MAX_SLOPE).
					h += terrace(rise) + detail.get_noise_2d(p.x * 1.7, p.y * 1.7) * 0.5 \
						* minf(rise / RIDGE_HEIGHT, 1.0)
			td.heights[vz * td.verts + vx] = h

	# The two ramps onto the terrace: the gate toward the lumber camp, the rear one
	# toward the pond.
	td.raise_line(village + SW * (VILLAGE_R - 1.0), village + SW * (VILLAGE_R + RAMP_LENGTH),
		GATE_RAMP_HALF, VILLAGE_HEIGHT, LAND + 0.3, 1.0)
	td.raise_line(village - ALONG * (VILLAGE_R - 1.0),
		village - ALONG * (VILLAGE_R + RAMP_LENGTH),
		BACK_RAMP_HALF, VILLAGE_HEIGHT, LAND + 0.3, 1.0)
