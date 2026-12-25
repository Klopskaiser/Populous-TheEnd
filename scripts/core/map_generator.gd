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
## The volcano world (2026-12-10): its own look (WorldLook) and its own rules
## (TotemWorld: a totem per tribe that wants sacrifices, volcanoes otherwise).
const VOLCANO_WORLD: String = "vulkanwelt"

# --- Generation tuning --------------------------------------------------------
const SEA: float = TerrainData.SEA_LEVEL       # 2.0
const LAND: float = 6.0                        # flat land base height

# Seenland
const LAKE_RADIUS_F: float = 0.22              # * size
const LAKE_DEPTH: float = 8.0                  # below LAND
const CORNER_RAISE: float = 10.0               # extra height at the corners
const CORNER_REACH_F: float = 0.30             # * size, corner bump reach

# Anker
## Abstand der Eckanker vom Kartenrand als Anteil der Kantenlänge (siehe
## _corner_cells).
const CORNER_INSET_F: float = 0.22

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

# Inselreich (2026-12-07, 3x): one island per player plus a small neutral one in the middle
const ARCH_ISLAND_D_F: float = 0.285           # * size, player island centre from the map centre
const ARCH_ISLAND_R_F: float = 0.19            # * size, player island radius (82 on 432)
const ARCH_CENTER_R_F: float = 0.07            # * size, neutral middle island radius (30)
## Coastline wobble as a share of the radius. Neighbouring islands stand 174 apart
## with 2 x 82 radius: about 10 cells of open sea plus the two shelves, so the
## +-3 % keep them apart (walkable gap about 12-22 cells, 2-3 landbridge casts).
const ARCH_COAST_WOBBLE: float = 0.03
## Shore profile in cells from the coastline inward (the same on big and small islands):
## a short underwater shelf from the seabed up to the water line, then a gentle,
## walkable beach up to the island's own height.
const ARCH_SHELF: float = 3.0
const ARCH_BEACH: float = 12.0
const ARCH_SEABED: float = SEA - 4.0
const ARCH_FLAT_R: float = 22.0                # flattened build area around an anchor (cells)

# Vier Rampen (2026-12-07, 3x): a high platform per player, a long broad ramp from each
# down to a small flat square in the middle where all four meet; the rest is sea.
const RAMP_PLAT_D_F: float = 0.352             # * size, platform centre from the map centre (152)
const RAMP_PLAT_R_F: float = 0.111             # * size, platform radius (48)
const RAMP_SQUARE_HALF: float = 14.0           # half side of the flat middle square (cells)
const RAMP_WAY_HALF: float = 12.0              # half-width of a ramp (cells), < RAMP_SQUARE_HALF
const RAMP_PLAT_HEIGHT: float = 38.0           # platform top
const RAMP_CENTER_HEIGHT: float = 5.0          # middle square (just above the beach band)
## Ramp gradient = (38 - 5) / 90 = 0.37 m per cell (about 20 degrees): clearly steep,
## but far below TerrainData.MAX_SLOPE (walkable) and Unit.STEEP_ROLL_SLOPE (no rolling).
const RAMP_CLIFF: float = 3.0                  # cells over which every edge drops into the sea
const RAMP_SEABED: float = SEA - 4.0

# Plateau
# Vulkanwelt
const VOLC_ANCHOR_D_F: float = 0.30              # * size, base anchor from the map centre (86)
const VOLC_CENTER_R_F: float = 0.10              # * size, the restless ash plain in the middle (29)
const VOLC_CENTER_HEIGHT: float = LAND           # the plain's height; TotemWorld levels it back to this
const VOLC_COAST_R_F: float = 0.43               # * size, coastline from the map centre (124)
const VOLC_LAKE_D_F: float = 0.26                # * size, the four lakes on the diagonals
const VOLC_LAKE_R_F: float = 0.055               # * size, lake radius (16)
const VOLC_FLAT_R: float = 24.0                  # flattened build area around an anchor (cells)
const VOLC_TOTEM_PAD_R: float = 6.0              # level pad under each totem at the plain's edge (cells)

const PLATEAU_HEIGHT: float = 12.0             # above LAND (hard-edged)
const PLATEAU_HALF: int = 16                    # half side of the flat top (cells)
const RAMP_HALF_WIDTH: float = 3.0             # walkable ramp toward map centre


# --- Registry -----------------------------------------------------------------

static func map_ids() -> PackedStringArray:
	return PackedStringArray(["island", "plateau", "seenland", ISLAND_LARGE,
		"flusstal", "kontinent", "inselreich", "rampen", VOLCANO_WORLD])

## Worlds of the campaign missions (2026-12-20): generated like the maps, but not in
## map_ids() - the skirmish menu does not offer them.
static func mission_map_ids() -> PackedStringArray:
	return PackedStringArray([WorldDornwildnis.MAP_ID, WorldSpanwelt.MAP_ID, WorldNebeltal.MAP_ID,
		WorldFurtwacht.MAP_ID, WorldDornenwelt.MAP_ID, WorldKahleHoehe.MAP_ID])

static func display_name(map_id: String) -> String:
	match map_id:
		WorldDornwildnis.MAP_ID: return "Dornwildnis"
		WorldSpanwelt.MAP_ID: return "Spanwelt"
		WorldNebeltal.MAP_ID: return "Nebeltal"
		WorldFurtwacht.MAP_ID: return "Furtwacht"
		WorldDornenwelt.MAP_ID: return "Dornenwelt"
		WorldKahleHoehe.MAP_ID: return "Kahle Höhe"
		"island": return "Insel"
		ISLAND_LARGE: return "Große Insel"
		"seenland": return "Seenland"
		"plateau": return "Plateau"
		"flusstal": return "Flusstal"
		"kontinent": return "Kontinent"
		"inselreich": return "Inselreich"
		"rampen": return "Vier Rampen"
		VOLCANO_WORLD: return "Vulkanwelt"
	return map_id

## "bergpass" (removed 2026-12-07) keeps its size so a save from it still fits its heights.
static func map_size(map_id: String) -> int:
	match map_id:
		"seenland", "flusstal", ISLAND_LARGE, "bergpass", VOLCANO_WORLD, \
				WorldDornwildnis.MAP_ID, WorldSpanwelt.MAP_ID, WorldNebeltal.MAP_ID, \
				WorldFurtwacht.MAP_ID, WorldDornenwelt.MAP_ID: return LARGE_SIZE
		"kontinent", "inselreich", "rampen", WorldKahleHoehe.MAP_ID: return HUGE_SIZE
	return STANDARD_SIZE

## Most wild trees on a skirmish map (user spec 2026-12-22), by its size.
static func max_trees(map_id: String) -> int:
	match map_size(map_id):
		STANDARD_SIZE: return Balance.TREE_MAX_SMALL
		LARGE_SIZE: return Balance.TREE_MAX_MEDIUM
	return Balance.TREE_MAX_HUGE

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
		"plateau": _gen_plateau(td, p_seed)
		"flusstal": _gen_flusstal(td, p_seed)
		"kontinent": _gen_kontinent(td, p_seed)
		"inselreich": _gen_inselreich(td, p_seed)
		"rampen": _gen_rampen(td, p_seed)
		VOLCANO_WORLD: _gen_vulkanwelt(td, p_seed)
		WorldDornwildnis.MAP_ID: WorldDornwildnis.generate(td, p_seed)
		WorldSpanwelt.MAP_ID: WorldSpanwelt.generate(td, p_seed)
		WorldNebeltal.MAP_ID: WorldNebeltal.generate(td, p_seed)
		WorldFurtwacht.MAP_ID: WorldFurtwacht.generate(td, p_seed)
		WorldDornenwelt.MAP_ID: WorldDornenwelt.generate(td, p_seed)
		WorldKahleHoehe.MAP_ID: WorldKahleHoehe.generate(td, p_seed)
		_: td.generate_island(p_seed)


# --- Base anchors -------------------------------------------------------------

## Base anchor cells for `count` tribes (index 0 = player). Clamped to what the
## map supports; always at least the requested count on the supported maps.
static func spawn_anchors(td: TerrainData, map_id: String, count: int) -> Array[Vector2i]:
	match map_id:
		"seenland", "plateau": return _corner_anchors(td, count)
		"flusstal": return _river_anchors(td, count)
		"kontinent": return _continent_anchors(td, count)
		"inselreich", "rampen", VOLCANO_WORLD: return _cross_anchors(td, map_id, count)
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


## The four island / platform centres in slot order: player south, then north (two
## players face each other across the middle), west, east.
static func _cross_cells(td: TerrainData, dist_f: float) -> Array[Vector2i]:
	var c: float = float(td.size) * 0.5
	var d: float = float(td.size) * dist_f
	var result: Array[Vector2i] = []
	for a in [PI * 0.5, PI * 1.5, PI, 0.0]:
		result.append(Vector2i(int(round(c + cos(a) * d)), int(round(c + sin(a) * d))))
	return result


## Inselreich / Vier Rampen: one base per island or platform.
static func _cross_anchors(td: TerrainData, map_id: String, count: int) -> Array[Vector2i]:
	var dist_f: float = RAMP_PLAT_D_F
	match map_id:
		"inselreich": dist_f = ARCH_ISLAND_D_F
		VOLCANO_WORLD: dist_f = VOLC_ANCHOR_D_F
	var cells: Array[Vector2i] = _cross_cells(td, dist_f)
	var result: Array[Vector2i] = []
	for i in range(count):
		result.append(cells[i % cells.size()])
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


## Inselreich (2026-12-07, user spec "a 3x map with islands for the players"): four
## round, gently hilly islands, one per player, around a small neutral island in the
## middle; open sea between them and all the way to the rim. No island touches
## another - the way over is the landbridge (the AI bridges on its own, see
## AIController._tick_unblock_path). Build areas around the anchors are flattened.
static func _gen_inselreich(td: TerrainData, p_seed: int) -> void:
	var hills: FastNoiseLite = _noise(p_seed, 0.015)
	var detail: FastNoiseLite = _noise(p_seed + 17, 0.05)
	var coast: FastNoiseLite = _noise(p_seed + 31, 0.02)
	var s: int = td.size
	var c: Vector2 = Vector2(float(s), float(s)) * 0.5
	var anchors: Array[Vector2i] = _cross_cells(td, ARCH_ISLAND_D_F)
	var centres: Array[Vector2] = [c]
	var radii: Array[float] = [float(s) * ARCH_CENTER_R_F]
	for a in anchors:
		centres.append(Vector2(a))
		radii.append(float(s) * ARCH_ISLAND_R_F)
	for vz in range(td.verts):
		for vx in range(td.verts):
			var p: Vector2 = Vector2(float(vx), float(vz))
			# Cells inland from the (wobbling) coastline of the nearest island.
			var wobble: float = 1.0 + coast.get_noise_2d(p.x, p.y) * ARCH_COAST_WOBBLE
			var f: float = -INF
			for i in range(centres.size()):
				f = maxf(f, radii[i] * wobble - p.distance_to(centres[i]))
			var h: float = ARCH_SEABED
			if f > 0.0:
				var land: float = LAND + 1.0 + hills.get_noise_2d(p.x, p.y) * 2.5 \
					+ detail.get_noise_2d(p.x, p.y) * 0.6
				for a in anchors:
					var ad: float = p.distance_to(Vector2(a))
					if ad < ARCH_FLAT_R + 8.0:
						var ft: float = 1.0 - smoothstep(ARCH_FLAT_R, ARCH_FLAT_R + 8.0, ad)
						land = lerpf(land, LAND + 1.0 + detail.get_noise_2d(p.x, p.y) * 0.4, ft)
				if f < ARCH_SHELF:
					h = lerpf(ARCH_SEABED, SEA, f / ARCH_SHELF)
				else:
					h = lerpf(SEA, land, smoothstep(ARCH_SHELF, ARCH_SHELF + ARCH_BEACH, f))
			td.heights[vz * td.verts + vx] = h


## Vier Rampen (2026-12-07, user spec): a flat, high platform per player; from each a
## long, broad, fairly steep ramp runs straight down to the small flat square in the
## middle, where all four meet. Everything else is sea - every edge of platform, ramp
## and square drops off as a cliff, so the ramps are the only ways between the bases.
static func _gen_rampen(td: TerrainData, p_seed: int) -> void:
	var detail: FastNoiseLite = _noise(p_seed + 17, 0.05)
	var s: int = td.size
	var c: Vector2 = Vector2(float(s), float(s)) * 0.5
	var plat_d: float = float(s) * RAMP_PLAT_D_F
	var plat_r: float = float(s) * RAMP_PLAT_R_F
	var ramp_len: float = plat_d - plat_r - RAMP_SQUARE_HALF
	var dirs: Array[Vector2] = [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]
	for vz in range(td.verts):
		for vx in range(td.verts):
			var p: Vector2 = Vector2(float(vx), float(vz))
			var rel: Vector2 = p - c
			# Middle square (Chebyshev distance: axis-aligned, the ramps meet its sides).
			var m: float = maxf(absf(rel.x), absf(rel.y))
			var cover: float = 1.0 - smoothstep(RAMP_SQUARE_HALF, RAMP_SQUARE_HALF + RAMP_CLIFF, m)
			var h: float = lerpf(RAMP_SEABED, RAMP_CENTER_HEIGHT, cover)
			for dir in dirs:
				# Ramp along this axis: linear from the square's edge up to the platform.
				var along: float = rel.dot(dir)
				if along >= 0.0 and along <= plat_d:
					var t: float = 1.0 - smoothstep(RAMP_WAY_HALF, RAMP_WAY_HALF + RAMP_CLIFF,
						absf(rel.cross(dir)))
					if t > 0.0:
						var u: float = clampf((along - RAMP_SQUARE_HALF) / ramp_len, 0.0, 1.0)
						h = maxf(h, lerpf(RAMP_SEABED,
							lerpf(RAMP_CENTER_HEIGHT, RAMP_PLAT_HEIGHT, u), t))
				# The platform at its far end.
				var pd: float = p.distance_to(c + dir * plat_d)
				if pd < plat_r + RAMP_CLIFF:
					var pt: float = 1.0 - smoothstep(plat_r, plat_r + RAMP_CLIFF, pd)
					h = maxf(h, lerpf(RAMP_SEABED,
						RAMP_PLAT_HEIGHT + detail.get_noise_2d(p.x, p.y) * 0.3, pt))
			td.heights[vz * td.verts + vx] = h


## Does this map run the totem rules (TotemWorld)?
static func has_totems(map_id: String) -> bool:
	return map_id == VOLCANO_WORLD


## Centre and radius (metres) of the volcano world's restless middle.
static func volcano_center(td: TerrainData) -> Vector2:
	return Vector2(float(td.size), float(td.size)) * 0.5 * TerrainData.CELL_SIZE


static func volcano_center_radius(td: TerrainData) -> float:
	return float(td.size) * VOLC_CENTER_R_F * TerrainData.CELL_SIZE


## Where the totem of the tribe based at `anchor` stands (world x/z, its centre; user
## spec 2026-12-12): on the line from the map's centre to the base,
## Balance.TOTEM_PLAIN_GAP metres outside the ash plain. Close enough to the restless
## middle that its lava bombs can hit whoever waits there, but not on the plain itself.
static func volcano_totem_site(td: TerrainData, anchor: Vector2i) -> Vector2:
	var c: Vector2 = volcano_center(td)
	var a: Vector2 = (Vector2(anchor) + Vector2(0.5, 0.5)) * TerrainData.CELL_SIZE
	var dir: Vector2 = (a - c).normalized() if a.distance_to(c) > 0.01 else Vector2.DOWN
	return c + dir * (volcano_center_radius(td) + Balance.TOTEM_PLAIN_GAP)


## The cell the totem's footprint starts at so that it stands on volcano_totem_site.
static func volcano_totem_cell(td: TerrainData, anchor: Vector2i, footprint: Vector2i) -> Vector2i:
	var site: Vector2 = volcano_totem_site(td, anchor) / TerrainData.CELL_SIZE
	return Vector2i(int(round(site.x - float(footprint.x) * 0.5)),
		int(round(site.y - float(footprint.y) * 0.5)))


## Vulkanwelt (2026-12-10, user spec "eine neue Welt, doppelt so gross"): one round
## continent in a blood-red sea. Gentle hills, a base for each player on the cross
## axes (flattened), a lake on each diagonal between them and, in the very middle, a
## flat ash plain: that is where volcanoes keep breaking out and where the ground is
## levelled again in between (TotemWorld). The coast drops into the sea all around,
## so the waterfall runs along the whole rim.
static func _gen_vulkanwelt(td: TerrainData, p_seed: int) -> void:
	var hills: FastNoiseLite = _noise(p_seed + 5, 0.014)
	var detail: FastNoiseLite = _noise(p_seed + 17, 0.05)
	var coast: FastNoiseLite = _noise(p_seed + 31, 0.02)
	var s: int = td.size
	var c: Vector2 = Vector2(float(s), float(s)) * 0.5
	var anchors: Array[Vector2i] = _cross_cells(td, VOLC_ANCHOR_D_F)
	var center_r: float = float(s) * VOLC_CENTER_R_F
	var coast_r: float = float(s) * VOLC_COAST_R_F
	var lake_r: float = float(s) * VOLC_LAKE_R_F
	# A level pad at the plain's height under each totem (2026-12-12): the totems
	# stand just outside the plain, on its bank.
	var pads: Array[Vector2] = []
	for a in anchors:
		pads.append(volcano_totem_site(td, a) / TerrainData.CELL_SIZE)
	var lakes: Array[Vector2] = []
	for a in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
		lakes.append(c + Vector2(cos(a), sin(a)) * float(s) * VOLC_LAKE_D_F)
	for vz in range(td.verts):
		for vx in range(td.verts):
			var p: Vector2 = Vector2(float(vx), float(vz))
			var land: float = LAND + 1.0 + hills.get_noise_2d(p.x, p.y) * 3.5 \
				+ detail.get_noise_2d(p.x, p.y) * 0.8
			# Flattened build areas around the anchors.
			for a in anchors:
				var ad: float = p.distance_to(Vector2(a))
				if ad < VOLC_FLAT_R + 8.0:
					var ft: float = 1.0 - smoothstep(VOLC_FLAT_R, VOLC_FLAT_R + 8.0, ad)
					land = lerpf(land, LAND + 0.5 + detail.get_noise_2d(p.x, p.y) * 0.4, ft)
			# The ash plain in the middle: dead flat, with a soft bank around it.
			var cd: float = p.distance_to(c)
			if cd < center_r + 10.0:
				land = lerpf(land, VOLC_CENTER_HEIGHT,
					1.0 - smoothstep(center_r, center_r + 10.0, cd))
			for pad in pads:
				var pd: float = p.distance_to(pad)
				if pd < VOLC_TOTEM_PAD_R + 6.0:
					land = lerpf(land, VOLC_CENTER_HEIGHT,
						1.0 - smoothstep(VOLC_TOTEM_PAD_R, VOLC_TOTEM_PAD_R + 6.0, pd))
			# Lakes on the diagonals.
			for lake in lakes:
				var ld: float = p.distance_to(lake)
				if ld < lake_r:
					var lt: float = 1.0 - smoothstep(0.0, lake_r, ld)
					land = lerpf(land, SEA - LAKE_DEPTH * 0.5, minf(1.0, lt * 1.6))
			# The coast: shelf and beach like the island maps, wobbling a little.
			var f: float = coast_r * (1.0 + coast.get_noise_2d(p.x, p.y) * ARCH_COAST_WOBBLE) - cd
			var h: float = ARCH_SEABED
			if f > 0.0:
				if f < ARCH_SHELF:
					h = lerpf(ARCH_SEABED, SEA, f / ARCH_SHELF)
				else:
					h = lerpf(SEA, land, smoothstep(ARCH_SHELF, ARCH_SHELF + ARCH_BEACH, f))
			td.heights[vz * td.verts + vx] = h
