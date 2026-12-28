class_name MapFlora extends RefCounted

## What grows on the skirmish maps besides the trees, and WHERE (user request 2026-12-22:
## "karten können unterschiedliche Abschnitte haben", "nicht auf jeder Karte passen alle
## Props", few mushrooms): ferns (TreeResource.FERN) and thickets of thorn bushes
## (TreeResource.THORN) as real trees of the simulation, mushrooms as ground decor.
##
## Every map has its own plan (PLANS: how much) and its own zones (share(): how likely a
## cell carries it, 0..1) that follow its geography:
##   Insel          ferns in one part of the interior, a few mushrooms; no thorns, the bases
##                  stand too close together
##   Plateau        dry lowland: thorn thickets between the plateaus, away from the ramps
##   Seenland       lush shore: ferns around the lake, mushrooms on two of its sides
##   Große Insel    fern forest in the west with mushrooms, thorn country in the east
##   Flusstal       ferns along the river, thorns on the dry outskirts, mushrooms in the north-east
##   Kontinent      ferns and mushrooms in the west, thorns in the east, both off the ridges
##   Inselreich     ferns on every island; the neutral one in the middle has mushrooms and
##                  a thicket
##   Vier Rampen    ferns in the rock of the four platforms; no thorns on the narrow ways
##   Vulkanwelt     thorns around the ash plain between the totems, ferns only at the lakes
##
## Placed once at the start of a skirmish or survival match (plant), after the bases, by
## hashes of the match seed: the same on every start, and the trees' own dice
## (TreeManager._rng) are not touched. The save game stores them as trees.

const FERN: StringName = &"fern"
const THORN: StringName = &"thorn"
const MUSHROOM: StringName = &"mushroom"

## Per map: ferns to plant, thorn thickets, mushroom sites per cell (GroundDecor).
const PLANS: Dictionary = {
	"island": {"ferns": 40, "thickets": 0, "mushrooms": 0.060},
	"plateau": {"ferns": 0, "thickets": 4, "mushrooms": 0.0},
	"seenland": {"ferns": 150, "thickets": 0, "mushrooms": 0.012},
	"island_large": {"ferns": 130, "thickets": 7, "mushrooms": 0.012},
	"flusstal": {"ferns": 140, "thickets": 6, "mushrooms": 0.007},
	"kontinent": {"ferns": 180, "thickets": 9, "mushrooms": 0.005},
	"inselreich": {"ferns": 180, "thickets": 1, "mushrooms": 0.008},
	"rampen": {"ferns": 120, "thickets": 0, "mushrooms": 0.0},
	"vulkanwelt": {"ferns": 50, "thickets": 8, "mushrooms": 0.0},
}

## Start ferns stand in groups of two to five within this many cells of the first.
const FERN_GROUP_MIN: int = 2
const FERN_GROUP_MAX: int = 5
const FERN_GROUP_RADIUS: int = 3
## Cells around a base kept free: of ferns (the first houses go up there) and of thorns
## (armies form up and leave there); on maps up to the standard size the smaller number.
const FERN_BASE_CLEAR: int = 12
const THORN_BASE_CLEAR: int = 32
const THORN_BASE_CLEAR_SMALL: int = 20
## A thicket is two to five bushes, two cells apart. Every cell within THICKET_OPEN of its
## middle must be open ground, so that it never closes a pass, a ford or a ramp, and
## thickets keep THICKET_APART cells from each other.
const THICKET_MIN: int = 2
const THICKET_MAX: int = 5
const THICKET_OPEN: int = 8
const THICKET_APART: int = 24


static func plan(map_id: String) -> Dictionary:
	return PLANS.get(map_id, {"ferns": 0, "thickets": 0, "mushrooms": 0.0})


## Plants the map's ferns and thorns. `anchors`: the bases of this match. Returns
## [ferns, bushes] planted.
static func plant(map_id: String, trees: TreeManager, anchors: Array[Vector2i],
		p_seed: int) -> Vector2i:
	var what: Dictionary = plan(map_id)
	# Thorns first: they need the open ground, the ferns fit in anywhere.
	var bushes: int = _plant_thickets(map_id, trees, anchors, int(what["thickets"]), p_seed)
	return Vector2i(_plant_ferns(map_id, trees, anchors, int(what["ferns"]), p_seed), bushes)


## Where ferns come up without a parent (TreeManager.fern_ground, user spec 2026-12-28): the
## same sections they are planted in. An empty Callable on a map without ferns.
static func fern_ground(map_id: String, td: TerrainData, p_seed: int) -> Callable:
	if int(plan(map_id)["ferns"]) <= 0:
		return Callable()
	return func(cell: Vector2i) -> float: return share(map_id, FERN, td, cell, p_seed)


# --- Zones --------------------------------------------------------------------------

## How likely `cell` of the map carries `kind`: 0 = never, 1 = wherever a site falls.
static func share(map_id: String, kind: StringName, td: TerrainData, cell: Vector2i,
		p_seed: int) -> float:
	var s: float = float(td.size)
	var p: Vector2 = Vector2(cell) + Vector2(0.5, 0.5)
	var c: Vector2 = Vector2(s, s) * 0.5
	var rel: Vector2 = (p - c) / s   # -0.5..0.5, x to the east, y to the south
	# Sections that differ from match seed to match seed, a few per map.
	var section: float = GroundDecor.value_noise(p.x / (s * 0.22), p.y / (s * 0.22), p_seed + 800)
	match map_id:
		"island":
			# One side of the interior is overgrown.
			return smoothstep(0.42, 0.62, section)
		"plateau":
			# Between two neighbouring plateaus, not at the ramps' feet in the middle.
			return 1.0 if maxf(absf(rel.x), absf(rel.y)) > 0.22 \
				and minf(absf(rel.x), absf(rel.y)) < 0.12 else 0.0
		"seenland":
			var shore: float = p.distance_to(c) - s * MapGenerator.LAKE_RADIUS_F
			var ring: float = smoothstep(-22.0, -8.0, shore) * (1.0 - smoothstep(10.0, 34.0, shore))
			if kind == MUSHROOM:
				return ring * smoothstep(0.05, 0.16, absf(rel.x))   # west and east shore
			return ring * smoothstep(0.25, 0.50, section)
		"island_large":
			if kind == THORN:
				return smoothstep(0.03, 0.12, rel.x)
			return smoothstep(0.02, -0.10, rel.x) * smoothstep(0.25, 0.5, section)
		"flusstal":
			var river: float = absf(p.y - MapGenerator._river_z(td.size, p.x))
			if kind == THORN:
				return smoothstep(42.0, 58.0, river)
			if kind == MUSHROOM:
				return 1.0 if rel.x > 0.05 and rel.y < -0.10 else 0.0
			return smoothstep(7.0, 10.0, river) * (1.0 - smoothstep(18.0, 34.0, river)) \
				* smoothstep(0.2, 0.45, section)
		"kontinent":
			for a: float in MapGenerator.CONT_RIDGE_ANGLES:
				if MapGenerator._ray_dist(p, c, a).x < MapGenerator.CONT_RIDGE_HALF + 12.0:
					return 0.0
			if kind == THORN:
				return smoothstep(0.04, 0.14, rel.x)
			return smoothstep(0.02, -0.08, rel.x) * smoothstep(0.3, 0.5, section)
		"inselreich":
			var middle: float = p.distance_to(c)
			# Smaller sections, so that every island gets some of each.
			section = GroundDecor.value_noise(p.x / (s * 0.07), p.y / (s * 0.07), p_seed + 801)
			var on_middle: bool = middle < s * MapGenerator.ARCH_CENTER_R_F
			if kind == THORN:
				return 1.0 if middle < 5.0 else 0.0
			if kind == MUSHROOM:
				return 1.0 if on_middle else 0.35 * smoothstep(0.5, 0.65, section)
			return 0.6 if on_middle else smoothstep(0.35, 0.55, section)
		"rampen":
			# Small patches in the rock of the platforms, every one gets some.
			var rim: float = maxf(absf(rel.x), absf(rel.y)) * s \
				- s * (MapGenerator.RAMP_PLAT_D_F - MapGenerator.RAMP_PLAT_R_F)
			if kind != FERN or rim < 0.0:
				return 0.0
			section = GroundDecor.value_noise(p.x / (s * 0.05), p.y / (s * 0.05), p_seed + 801)
			return smoothstep(0.45, 0.62, section)
		"vulkanwelt":
			var out: float = p.distance_to(c) - s * MapGenerator.VOLC_CENTER_R_F
			if kind == THORN:
				# Not on the ways from the bases to their totems (the axes).
				if minf(absf(p.x - c.x), absf(p.y - c.y)) < 16.0:
					return 0.0
				return smoothstep(9.0, 14.0, out) * (1.0 - smoothstep(26.0, 40.0, out))
			for a: float in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
				var lake: Vector2 = c + Vector2(cos(a), sin(a)) * s * MapGenerator.VOLC_LAKE_D_F
				if p.distance_to(lake) < s * MapGenerator.VOLC_LAKE_R_F + 10.0:
					return 1.0
	return 0.0


# --- Planting -----------------------------------------------------------------------

## The `i`-th hashed cell of a drawing series.
static func _site(td: TerrainData, i: int, salt: int) -> Vector2i:
	return Vector2i(int(GroundDecor.hash01(i, 1, salt) * float(td.size)),
		int(GroundDecor.hash01(i, 2, salt) * float(td.size)))


static func _near_any(cell: Vector2i, spots: Array[Vector2i], radius: int) -> bool:
	for spot in spots:
		if Vector2(cell - spot).length() < float(radius):
			return true
	return false


static func _plant_ferns(map_id: String, trees: TreeManager, anchors: Array[Vector2i],
		count: int, p_seed: int) -> int:
	var td: TerrainData = trees.terrain_data
	var salt: int = p_seed + 820
	var planted: int = 0
	var i: int = 0
	while planted < count and i < count * 200:
		i += 1
		var site: Vector2i = _site(td, i, salt)
		if GroundDecor.hash01(i, 3, salt) >= share(map_id, FERN, td, site, p_seed):
			continue
		if _near_any(site, anchors, FERN_BASE_CLEAR):
			continue
		var group: int = FERN_GROUP_MIN \
			+ int(GroundDecor.hash01(i, 4, salt) * float(FERN_GROUP_MAX - FERN_GROUP_MIN + 1))
		for k in range(group):
			var cell: Vector2i = site
			if k > 0:
				var a: float = GroundDecor.hash01(i, 10 + k, salt) * TAU
				var d: float = lerpf(1.6, float(FERN_GROUP_RADIUS), GroundDecor.hash01(i, 30 + k, salt))
				cell += Vector2i(roundi(cos(a) * d), roundi(sin(a) * d))
			if planted >= count or not trees.has_room_for(TreeResource.TreeType.FERN):
				return planted
			# Meadow or rock, anything but sand (user request 2026-12-22: on rock too).
			if not trees.is_home_ground(TreeResource.TreeType.FERN, cell) or not trees.nav_grid.is_cell_free_ground(cell) \
					or trees._too_close(cell, 1, true):
				continue
			var fern: TreeResource = trees.spawn_tree(cell, 0, TreeResource.TreeType.FERN)
			# All sizes from the first day, more grown ones than sprouts.
			fern.set_growth(lerpf(1.0, 4.6, GroundDecor.hash01(i, 50 + k, salt)))
			planted += 1
	return planted


static func _plant_thickets(map_id: String, trees: TreeManager, anchors: Array[Vector2i],
		count: int, p_seed: int) -> int:
	var td: TerrainData = trees.terrain_data
	var salt: int = p_seed + 860
	var clear: int = THORN_BASE_CLEAR if td.size > MapGenerator.STANDARD_SIZE \
		else THORN_BASE_CLEAR_SMALL
	var middles: Array[Vector2i] = []
	var bushes: int = 0
	var i: int = 0
	while middles.size() < count and i < 4000:
		i += 1
		var site: Vector2i = _site(td, i, salt)
		if GroundDecor.hash01(i, 3, salt) >= share(map_id, THORN, td, site, p_seed):
			continue
		if _near_any(site, anchors, clear) or _near_any(site, middles, THICKET_APART):
			continue
		if not _is_meadow(td, site) or not _open_around(trees, site):
			continue
		var size: int = THICKET_MIN \
			+ int(GroundDecor.hash01(i, 4, salt) * float(THICKET_MAX - THICKET_MIN + 1))
		var got: int = _plant_thicket(trees, site, size, salt + i)
		if got > 0:
			middles.append(site)
			bushes += got
	return bushes


## Grass that also looks like it (the lower part of the band still reads as sand).
static func _is_meadow(td: TerrainData, cell: Vector2i) -> bool:
	return td.is_grass(cell) and td.cell_height(cell) >= GroundDecor.GRASS_MIN_HEIGHT


## All ground within THICKET_OPEN cells walkable and unbuilt?
static func _open_around(trees: TreeManager, site: Vector2i) -> bool:
	for z in range(site.y - THICKET_OPEN, site.y + THICKET_OPEN + 1):
		for x in range(site.x - THICKET_OPEN, site.x + THICKET_OPEN + 1):
			if not trees.nav_grid.is_cell_free_ground(Vector2i(x, z)):
				return false
	return true


## `count` full-grown bushes two cells apart, so that their closed cells join up. A tree in
## the way gives way.
static func _plant_thicket(trees: TreeManager, site: Vector2i, count: int, salt: int) -> int:
	var around: Array[Vector2i] = [Vector2i(2, 0), Vector2i(1, 2), Vector2i(-1, 2),
		Vector2i(-2, 0), Vector2i(-1, -2), Vector2i(1, -2)]
	var spots: Array[Vector2i] = [Vector2i.ZERO]
	# A ragged clump: the bushes around the middle one in a hashed order, some left out.
	while spots.size() < mini(count, around.size() + 1):
		spots.append(around.pop_at(
			int(GroundDecor.hash01(spots.size(), 1, salt) * 0.999 * float(around.size()))))
	var placed: int = 0
	for spot in spots:
		var cell: Vector2i = site + spot
		trees.destroy_in_radius(trees.nav_grid.cell_to_world(cell), 1.5)
		trees.spawn_tree(cell, 2, TreeResource.TreeType.THORN)
		placed += 1
	return placed
