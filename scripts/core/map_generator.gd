class_name MapGenerator extends RefCounted

## Skirmish map registry (phase 7i). Each map knows its grid size, whether the
## minimap uses the round island mask, how many players it places bases for and
## how to fill its heightmap + base anchors. Generation is deterministic from
## the match seed, so player and AI get identical terrain.
##
## Base anchors and terrain generation share the same anchor cells (corners /
## halves), so bases always land on the raised / flat build spots.

## Kantenlänge der Standardkarte. Explizit 144 und NICHT `TerrainData.SIZE`: die
## Scheibe (Phase 10j) mit R = 72 hat 16 286 Zellen gegen 16 384 der alten
## 128er-Quadratkarte — 99,4 %, die Spielfläche bleibt also erhalten, obwohl die
## Ecken wegfallen. `TerrainData.SIZE` bleibt bei 128 als Default-/Testgröße.
## 144 = 9 × `Terrain.CHUNK` und 288 = 18 × `Terrain.CHUNK`: `_chunk_count`
## trunkiert eine Division, eine Kantenlänge ohne Chunk-Ausrichtung ließe einen
## unvernetzten, aber begehbaren Streifen stehen.
const STANDARD_SIZE: int = 144
const LARGE_SIZE: int = 2 * STANDARD_SIZE      # 288, "twice the standard map"
## Three times the standard edge (user spec 2026-12-05): 432 = 27 x Terrain.CHUNK.
const HUGE_SIZE: int = 3 * STANDARD_SIZE       # 432

const DEFAULT_MAP: String = "island"
## The island at twice the edge (288; user spec 2026-11-19, survival on the large map). Since
## 2026-12-05 also in the skirmish list (user spec: more and bigger skirmish maps).
const ISLAND_LARGE: String = "island_large"

# --- Generation tuning --------------------------------------------------------
const SEA: float = TerrainData.SEA_LEVEL       # 2.0
const LAND: float = 6.0                        # flat land base height

# Seenland
const LAKE_RADIUS_F: float = 0.22              # * size
const LAKE_DEPTH: float = 8.0                  # below LAND
const CORNER_RAISE: float = 10.0               # extra height at the corners
const CORNER_REACH_F: float = 0.30             # * size, corner bump reach

# Bergpass
const RIDGE_HALF_F: float = 0.10               # * size, half-width of the ridge band
const RIDGE_HEIGHT: float = 26.0               # above LAND
const PASS_HALF: int = 4                        # half-width of a walkable pass (cells)

# Anker
## Abstand der Eckanker vom Kartenrand als Anteil der Kantenlänge (siehe
## _corner_cells). NICHT mit RIDGE_ANCHOR_OFFSET_F verwechseln.
const CORNER_INSET_F: float = 0.22
## Achsparalleler z-Versatz der Bergpass-Anker vom Grat — KEIN Eckabstand: radial
## liegt der Anker bei 0,269 · size und damit sehr weit innen.
const RIDGE_ANCHOR_OFFSET_F: float = 0.18

# Flusstal (2026-12-05)
const RIVER_HALF: float = 5.0                  # half-width of the river bed (cells)
const RIVER_DEPTH: float = 3.0                 # bed below the sea line
const RIVER_MEANDER_F: float = 0.06            # * size, meander amplitude
const FORD_HALF: int = 5                       # half-width of a ford (cells)
const RIVER_BANK_Z_F: float = 0.22             # * size, anchor offset from the river

# Kontinent (2026-12-05, 3x)
const CONT_ANCHOR_R_F: float = 0.27            # * size, anchor distance from the centre
const CONT_LAKE_R_F: float = 0.075             # * size, central lake
const CONT_RIDGE_HALF: float = 7.0             # half-width of a mountain ridge (cells)
const CONT_RIDGE_HEIGHT: float = 28.0         # 4 m per cell: steeper than MAX_SLOPE
const CONT_PASS_HALF: float = 7.0              # half-width of a pass (cells)
const CONT_FLAT_R: float = 26.0                # flattened build area around an anchor (cells)
## The ridges between the player's southern third and the AIs' northern arc (angles in
## radians, 0 = east, PI/2 = south like _circle_anchors) and the passes on each
## (distance from the centre as a share of the size).
const CONT_RIDGE_ANGLES: Array[float] = [PI / 6.0, 5.0 * PI / 6.0]
const CONT_PASSES_F: Array[float] = [0.17, 0.36]

# Plateau
const PLATEAU_HEIGHT: float = 12.0             # above LAND (hard-edged)
const PLATEAU_HALF: int = 16                    # half side of the flat top (cells)
const RAMP_HALF_WIDTH: float = 3.0             # walkable ramp toward map centre


# --- Registry -----------------------------------------------------------------

static func map_ids() -> PackedStringArray:
	return PackedStringArray(["island", "plateau", "seenland", "bergpass", ISLAND_LARGE,
		"flusstal", "kontinent"])

static func display_name(map_id: String) -> String:
	match map_id:
		"island": return "Insel"
		ISLAND_LARGE: return "Große Insel"
		"seenland": return "Seenland"
		"bergpass": return "Bergpass"
		"plateau": return "Plateau"
		"flusstal": return "Flusstal"
		"kontinent": return "Kontinent"
	return map_id

static func map_size(map_id: String) -> int:
	match map_id:
		"seenland", "bergpass", "flusstal", ISLAND_LARGE: return LARGE_SIZE
		"kontinent": return HUGE_SIZE
	return STANDARD_SIZE

## Jede Karte IST eine Scheibe (Phase 10j) — die Maske ist keine Kosmetik der
## Minimap mehr, sie ist die Welt. Bleibt als Funktion erhalten, damit die Absicht
## dokumentiert und die Minimap testbar bleibt.
static func round_mask(_map_id: String) -> bool:
	return true

## How many distinct player bases the map places (min 2).
static func max_players(map_id: String) -> int:
	return 4


# --- Terrain creation ---------------------------------------------------------

static func create_terrain(map_id: String, p_seed: int) -> TerrainData:
	var td: TerrainData = TerrainData.new(map_size(map_id))
	generate(td, map_id, p_seed)
	return td

static func generate(td: TerrainData, map_id: String, p_seed: int) -> void:
	match map_id:
		"seenland": _gen_seenland(td, p_seed)
		"bergpass": _gen_bergpass(td, p_seed)
		"plateau": _gen_plateau(td, p_seed)
		"flusstal": _gen_flusstal(td, p_seed)
		"kontinent": _gen_kontinent(td, p_seed)
		_: td.generate_island(p_seed)


# --- Base anchors -------------------------------------------------------------

## Base anchor cells for `count` tribes (index 0 = player). Clamped to what the
## map supports; always at least the requested count on the supported maps.
static func spawn_anchors(td: TerrainData, map_id: String, count: int) -> Array[Vector2i]:
	match map_id:
		"seenland", "plateau": return _corner_anchors(td, count)
		"bergpass": return _half_anchors(td, count)
		"flusstal": return _river_anchors(td, count)
		"kontinent": return _continent_anchors(td, count)
		_: return _circle_anchors(td, count)


## Evenly spaced on a circle around the centre; the player starts in the south
## (matches the previous island behaviour).
static func _circle_anchors(td: TerrainData, count: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var center: float = float(td.size) * 0.5
	var radius: float = float(td.size) * 0.2
	var n: int = maxi(count, 1)
	for i in range(count):
		var angle: float = TAU * float(i) / float(n) + PI * 0.5
		result.append(Vector2i(
			int(round(center + cos(angle) * radius)),
			int(round(center + sin(angle) * radius))))
	return result


## The four corners, ordered so 2 players start diagonally opposite.
## Abstand vom Kartenrand: 0,18 → 0,22 in Phase 10j. Bei 0,18 lag der Anker
## radial `(0,5 − 0,18) · size · √2 = 0,4525 · size` von der Mitte, also nur 6,9
## (144) bzw. 13,9 (288) Zellen innerhalb des Scheibenrands — zu wenig für eine
## Basis. Mit 0,22 sind es 15,4 / 29,5. Weiter nach innen geht nicht, ohne den
## Basisabstand unter `Balance.AI_CRAMPED_ARENA` zu drücken: das Plateau würde als
## ENG eingestuft und wechselte sein komplettes Baumuster.
static func _corner_cells(td: TerrainData) -> Array[Vector2i]:
	var m: int = int(round(float(td.size) * CORNER_INSET_F))
	var lo: int = m
	var hi: int = td.size - m
	# order: top-left, bottom-right, top-right, bottom-left
	return [Vector2i(lo, lo), Vector2i(hi, hi), Vector2i(hi, lo), Vector2i(lo, hi)]


static func _corner_anchors(td: TerrainData, count: int) -> Array[Vector2i]:
	var corners: Array[Vector2i] = _corner_cells(td)
	var result: Array[Vector2i] = []
	for i in range(count):
		result.append(corners[i % corners.size()])
	return result


## Two players per half (split by the ridge at z = centre); bases sit a moderate
## distance from the ridge so they are relatively close across the passes.
static func _half_anchors(td: TerrainData, count: int) -> Array[Vector2i]:
	var s: int = td.size
	var off: int = int(round(float(s) * RIDGE_ANCHOR_OFFSET_F))
	var top_z: int = s / 2 - off
	var bot_z: int = s / 2 + off
	var xl: int = int(round(float(s) * 0.3))
	var xr: int = int(round(float(s) * 0.7))
	# order alternates halves so 2 players face off across the ridge
	var slots: Array[Vector2i] = [
		Vector2i(xl, top_z), Vector2i(xr, bot_z),
		Vector2i(xr, top_z), Vector2i(xl, bot_z)]
	var result: Array[Vector2i] = []
	for i in range(count):
		result.append(slots[i % slots.size()])
	return result


## Flusstal (2026-12-05): the player on the south bank in the west; the next two
## slots on the NORTH bank, so with two or three AIs they are each other's nearest
## neighbours (same bank) and the player is not; the fourth slot is the player's
## neighbour on the south bank. Same-bank neighbours stand 0,4 * size apart, across
## the river they would have to use a ford.
static func _river_anchors(td: TerrainData, count: int) -> Array[Vector2i]:
	var s: int = td.size
	var off: int = int(round(float(s) * RIVER_BANK_Z_F))
	var xl: int = int(round(float(s) * 0.3))
	var xr: int = int(round(float(s) * 0.7))
	var north: int = s / 2 - off
	var south: int = s / 2 + off
	var slots: Array[Vector2i] = [
		Vector2i(xl, south), Vector2i(xr, north), Vector2i(xl, north), Vector2i(xr, south)]
	var result: Array[Vector2i] = []
	for i in range(count):
		result.append(slots[i % slots.size()])
	return result


## Kontinent (2026-12-05): the player in the south, the AIs on an arc in the north at
## 210 / 270 / 330 degrees - neighbouring AIs stand 0,27 * size apart, the player
## 0,47 * size from the nearest AI and behind a mountain ridge with passes. Two
## players: the AI straight north; three: the two flanks (an equilateral triangle).
static func _continent_anchors(td: TerrainData, count: int) -> Array[Vector2i]:
	var angles: Array[float] = [PI * 0.5]
	match count:
		1:
			pass
		2:
			angles.append(PI * 1.5)
		3:
			angles.append_array([PI * 7.0 / 6.0, PI * 11.0 / 6.0])
		_:
			angles.append_array([PI * 7.0 / 6.0, PI * 1.5, PI * 11.0 / 6.0])
	var c: float = float(td.size) * 0.5
	var r: float = float(td.size) * CONT_ANCHOR_R_F
	var result: Array[Vector2i] = []
	for i in range(count):
		var a: float = angles[i % angles.size()]
		result.append(Vector2i(int(round(c + cos(a) * r)), int(round(c + sin(a) * r))))
	return result


# --- Generators ---------------------------------------------------------------

static func _noise(p_seed: int, freq: float) -> FastNoiseLite:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = p_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = freq
	return n


## Seenland: mostly land, a round lake in the middle, raised corners; players
## start in the (flat, elevated) corners. Twice the standard size.
static func _gen_seenland(td: TerrainData, p_seed: int) -> void:
	var noise: FastNoiseLite = _noise(p_seed, 0.035)
	var center: Vector2 = Vector2(float(td.size), float(td.size)) * 0.5
	var lake_r: float = float(td.size) * LAKE_RADIUS_F
	var reach: float = float(td.size) * CORNER_REACH_F
	var corners: Array[Vector2i] = _corner_cells(td)
	for vz in range(td.verts):
		for vx in range(td.verts):
			var p: Vector2 = Vector2(float(vx), float(vz))
			var h: float = LAND + noise.get_noise_2d(float(vx), float(vz)) * 2.0
			# Central lake: smoothstep dip below the sea line.
			var ld: float = p.distance_to(center)
			if ld < lake_r:
				var t: float = 1.0 - smoothstep(0.0, lake_r, ld)   # 1 at centre
				h = lerpf(h, SEA - LAKE_DEPTH, t)
			# Raised corners (nearest corner bump).
			var best: float = INF
			for c in corners:
				best = minf(best, p.distance_to(Vector2(c)))
			if best < reach:
				var ct: float = 1.0 - smoothstep(0.0, reach, best)
				h += CORNER_RAISE * ct * ct
			td.heights[vz * td.verts + vx] = h


## Bergpass: flat, no water, a high ridge across the middle with 3 narrow passes
## and steep foothills; two players per half. Twice the standard size.
static func _gen_bergpass(td: TerrainData, p_seed: int) -> void:
	var noise: FastNoiseLite = _noise(p_seed, 0.05)
	var s: int = td.size
	var mid: float = float(s) * 0.5
	var half: float = float(s) * RIDGE_HALF_F
	# Three passes at 1/4, 1/2, 3/4 across x.
	var passes: Array[int] = [s / 4, s / 2, s * 3 / 4]
	for vz in range(td.verts):
		for vx in range(td.verts):
			var h: float = LAND + noise.get_noise_2d(float(vx), float(vz)) * 1.5
			var dz: float = absf(float(vz) - mid)
			if dz < half:
				# On the ridge band — high, unless inside a pass corridor.
				var in_pass: bool = false
				for px in passes:
					if absi(vx - px) <= PASS_HALF:
						in_pass = true
						break
				if not in_pass:
					# Steep foothills: near-vertical rise over a couple of cells.
					var rise: float = smoothstep(half, half - 3.0, dz)  # 0 at edge -> 1 inside
					h += RIDGE_HEIGHT * rise
			td.heights[vz * td.verts + vx] = h


## Plateau: each player on a smooth, strongly raised flat plateau with hard
## cliff edges; the rest is flat, no water. One walkable ramp per plateau leads
## down toward the map centre (so a hard-edged start is still playable).
## Standard size.
static func _gen_plateau(td: TerrainData, p_seed: int) -> void:
	var noise: FastNoiseLite = _noise(p_seed, 0.05)
	# Flat base everywhere.
	for vz in range(td.verts):
		for vx in range(td.verts):
			td.heights[vz * td.verts + vx] = LAND + noise.get_noise_2d(float(vx), float(vz)) * 1.0
	# Hard-edged raised plateaus at each corner anchor.
	var center: Vector2 = Vector2(float(td.size), float(td.size)) * 0.5
	var top: float = LAND + PLATEAU_HEIGHT
	for c in _corner_cells(td):
		for dz in range(-PLATEAU_HALF, PLATEAU_HALF + 1):
			for dx in range(-PLATEAU_HALF, PLATEAU_HALF + 1):
				var vx: int = c.x + dx
				var vz: int = c.y + dz
				if vx < 0 or vx >= td.verts or vz < 0 or vz >= td.verts:
					continue
				td.heights[vz * td.verts + vx] = top
		# One ramp from the plateau edge toward the map centre.
		var dir: Vector2 = (center - Vector2(c)).normalized()
		var edge: Vector2 = Vector2(c) + dir * float(PLATEAU_HALF)
		var foot: Vector2 = Vector2(c) + dir * float(PLATEAU_HALF + 12)
		td.raise_line(edge, foot, RAMP_HALF_WIDTH, top, LAND, 1.0)


## River centre line (z) at column x for Flusstal: a gentle meander across the map.
static func _river_z(s: int, x: float) -> float:
	return float(s) * 0.5 + float(s) * RIVER_MEANDER_F * sin(x / float(s) * TAU * 1.5)


## Flusstal (2026-12-05): rolling land cut west-to-east by a meandering river that
## pours off the disc on both sides; three fords (1/4, 1/2, 3/4 across) are the only
## dry crossings. Twice the standard size.
static func _gen_flusstal(td: TerrainData, p_seed: int) -> void:
	var noise: FastNoiseLite = _noise(p_seed, 0.03)
	var s: int = td.size
	var fords: Array[int] = [s / 4, s / 2, s * 3 / 4]
	for vz in range(td.verts):
		for vx in range(td.verts):
			var h: float = LAND + noise.get_noise_2d(float(vx), float(vz)) * 2.5
			var d: float = absf(float(vz) - _river_z(s, float(vx)))
			var in_ford: bool = false
			for fx in fords:
				if absi(vx - fx) <= FORD_HALF:
					in_ford = true
					break
			if d < RIVER_HALF + 3.0:
				if in_ford:
					h = LAND   # a flat, dry ford across the whole river band
				else:
					# Banks slope down over three cells into the bed below the sea line.
					var t: float = 1.0 - smoothstep(RIVER_HALF, RIVER_HALF + 3.0, d)
					h = lerpf(h, SEA - RIVER_DEPTH, t)
			td.heights[vz * td.verts + vx] = h


## (perpendicular distance, distance along) of point `p` relative to the ray at
## angle `a` out of `c`; INF perpendicular distance behind the centre.
static func _ray_dist(p: Vector2, c: Vector2, a: float) -> Vector2:
	var dir: Vector2 = Vector2(cos(a), sin(a))
	var rel: Vector2 = p - c
	var along: float = rel.dot(dir)
	if along < 0.0:
		return Vector2(INF, along)
	return Vector2(absf(rel.cross(dir)), along)


## Kontinent (2026-12-05, user spec "a 3x map"): three times the standard edge. Rolling
## hills, a lake in the middle and two mountain ridges from the lake to the rim that
## cut the player's southern third off the AIs' northern arc - two passes on each
## ridge are the only ways through. The AI bases share open land, so they meet each
## other first. Build areas around every anchor are flattened.
static func _gen_kontinent(td: TerrainData, p_seed: int) -> void:
	var hills: FastNoiseLite = _noise(p_seed, 0.012)
	var detail: FastNoiseLite = _noise(p_seed + 17, 0.05)
	var s: int = td.size
	var c: Vector2 = Vector2(float(s), float(s)) * 0.5
	var lake_r: float = float(s) * CONT_LAKE_R_F
	var anchors: Array[Vector2i] = _continent_anchors(td, 4)
	for vz in range(td.verts):
		for vx in range(td.verts):
			var p: Vector2 = Vector2(float(vx), float(vz))
			var h: float = LAND + hills.get_noise_2d(p.x, p.y) * 4.0 \
				+ detail.get_noise_2d(p.x, p.y) * 1.0
			# Flattened build areas around the anchors (smooth blend at the edge).
			for a in anchors:
				var ad: float = p.distance_to(Vector2(a))
				if ad < CONT_FLAT_R + 8.0:
					var ft: float = 1.0 - smoothstep(CONT_FLAT_R, CONT_FLAT_R + 8.0, ad)
					h = lerpf(h, LAND + detail.get_noise_2d(p.x, p.y) * 0.5, ft)
			# Mountain ridges with passes.
			for ra in CONT_RIDGE_ANGLES:
				var rd: Vector2 = _ray_dist(p, c, ra)
				if rd.x >= CONT_RIDGE_HALF:
					continue
				var in_pass: bool = false
				for pf in CONT_PASSES_F:
					if absf(rd.y - float(s) * pf) <= CONT_PASS_HALF:
						in_pass = true
						break
				if not in_pass:
					# A sharp crest (tent profile): no flat, walkable top anywhere on it.
					h += CONT_RIDGE_HEIGHT * (CONT_RIDGE_HALF - rd.x) / CONT_RIDGE_HALF
			# Central lake (after the ridges: they start inside it, so it seals them).
			var ld: float = p.distance_to(c)
			if ld < lake_r:
				var lt: float = 1.0 - smoothstep(0.0, lake_r, ld)
				h = lerpf(h, SEA - LAKE_DEPTH, minf(1.0, lt * 1.6))
			td.heights[vz * td.verts + vx] = h
