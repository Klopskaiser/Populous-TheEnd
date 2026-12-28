class_name BuildingSkeleton extends Node3D

## Inner skeleton of a building model (user spec 2026-12-07): beams that follow the
## building's shape inside its shell. Replaces scaffold, damage chunks and stage
## textures for every kind that ships assets/models/buildings/<kind>_skelett.json
## (written by tools/gebaeude/gebaeude_bauen.py). Build and destruction share the stages:
##   destruction 0       finished building, nothing changes
##   destruction 1 / 2   some / more shell tiles gone, the skeleton shows, still whole
##   destruction 3       the whole shell gone, the top third of the beams gone
##   build 1 .. 4        the other way round: reduced skeleton, full skeleton without
##                       shell, then like destruction 2 and 1
## The shell is cut by shaders/building_decay.gdshaderinc (instance parameter "decay");
## this node holds the beams and throws the shards (BuildingShards) when a stage is lost.
## A stone circle (ritual chamber) has no beams and a shell that stays whole: its
## stones ("steine", each its own model node) go one by one instead, by rank.

## Score threshold per destruction stage (see the shader): tiles scoring below it are
## gone. Measured on the workshop 2026-12-07: stage 1 about a quarter of the roof and a
## few wall tiles, stage 2 about half the roof and a third of the walls.
const DECAY_BY_STAGE: Array[float] = [0.0, 0.25, 0.45, 1.01]
const DECAY_GONE: float = 1.01
## How much higher tiles go first (0 = pure chance); same as in the shader.
const HEIGHT_WEIGHT: float = 0.25
## Edge of a shell triangle (metres); must match decay_tile of the shell materials.
const TILE: float = 1.0
## Same as DECAY_JITTER, DECAY_HALVED and DECAY_LAYER in the shader: shift of a lattice
## point (edges, per 2D axis), share of halved triangles (of 65536), depth layer (edges).
## With these the largest piece has at most four times the area of the smallest
## (user spec 2026-12-21; test_building_visuals measures it).
const TILE_JITTER: float = 0.06
const TILE_HALVED: int = 29491
const TILE_LAYER: float = 1.5
## Same offset as DECAY_OFFSET in the shader.
const DECAY_OFFSET: Vector3 = Vector3(0.37, 0.11, 0.73)
const BEAM_TEX_METRES: float = 0.6
## Model materials the beams borrow their texture from (the wooden temple has its own light wood).
const BEAM_MATERIALS: Array[String] = ["balken", "tempel_holz"]
const BEAM_COLOR: Color = Color(0.42, 0.29, 0.17)
## Cap per stage loss: enough to read as "bits fly off", few enough to stay cheap.
const MAX_TILE_SHARDS: int = 26
const MAX_BEAM_SHARDS: int = 18
## A flying piece is a bit smaller than the hole it leaves.
const SHARD_TILE_SCALE: float = 0.85
const SHELL_SHADER: Shader = preload("res://shaders/building_shell.gdshader")
const MASK32: int = 0xFFFFFFFF

static var _data_cache: Dictionary = {}    # kind -> parsed JSON ({} = no skeleton)
static var _shell_cache: Dictionary = {}   # source material -> ShaderMaterial
static var _tile_cache: Dictionary = {}    # kind -> Array[Dictionary] shell tiles

var kind: StringName = &""
var thickness: float = 0.15
## {a: Vector3, b: Vector3, upper: bool} in model space; `upper` = falls in stage 3.
var beams: Array[Dictionary] = []
var shell_height: float = 3.0

var _hull: Array[MeshInstance3D] = []
## Per hull mesh, per surface: the material while whole (null = the glTF material, or
## the tribe emblem override) and the decay-shader material.
var _whole_mats: Array[Array] = []
var _decay_mats: Array[Array] = []
var _fixed: MeshInstance3D = null
var _upper: MeshInstance3D = null
var _beam_mat: Material = null
var _decay: float = -1.0
## false: the shell never decays (stone circle); only beams and stones change.
var hull_decays: bool = true
## Besides a stone circle also a part that stays whole while the shell around it decays and
## then goes at once (platform of the verstärkter Wachturm, "steine" next to "balken";
## "staerke" = thickness of its shards).
## {node: Node3D, mesh: MeshInstance3D, rank: int, a: Vector3, b: Vector3, thick: float}
## in model space; the stone with rank r is gone once more than r stones are lost.
var stones: Array[Dictionary] = []
## Stones lost per destruction stage 0..3 / per build stage 1..4.
var stones_lost_by_stage: Array[int] = [0, 0, 0, 0]
var stones_lost_by_build: Array[int] = [0, 0, 0, 0]
var _stones_lost: int = 0


static func has_skeleton(p_kind: StringName) -> bool:
	return not _data(p_kind).is_empty()


static func _data(p_kind: StringName) -> Dictionary:
	if p_kind == &"":
		return {}
	if not _data_cache.has(p_kind):
		var d: Dictionary = AssetLibrary.json("models/buildings/%s_skelett.json" % p_kind)
		_data_cache[p_kind] = d if d.get("balken") is Array or d.get("steine") is Array else {}
	return _data_cache[p_kind]


## Builds the skeleton into `model` (a loaded building model) and switches its shell
## to the decay shader; null when the kind has no skeleton file.
static func create(p_kind: StringName, model: Node3D) -> BuildingSkeleton:
	var data: Dictionary = _data(p_kind)
	if data.is_empty():
		return null
	var s: BuildingSkeleton = BuildingSkeleton.new()
	s.name = "Skeleton"
	s.kind = p_kind
	s.thickness = float(data.get("staerke", 0.15))
	s.hull_decays = bool(data.get("huelle_zerfaellt", true))
	for e in data.get("balken", []):
		s.beams.append({"a": _vec(e["a"]), "b": _vec(e["b"]), "upper": bool(e.get("oben", false))})
	s._collect_stones(model, data.get("steine", []))
	s.stones_lost_by_stage = _ints(data.get("weg_je_stufe", []), 4)
	s.stones_lost_by_build = _ints(data.get("weg_beim_bau", []), 4)
	var skip: Array[Node] = []
	for st in s.stones:
		skip.append(st.node)
	s._collect_hull(model, skip)
	s.shell_height = s._measure_height()
	if s.hull_decays:
		s._convert_hull()
	s._beam_mat = s._find_beam_material()
	if not s.beams.is_empty():
		s._fixed = s._build_beams(false)
		s._upper = s._build_beams(true)
	model.add_child(s)
	s.show_destruction_stage(0)
	return s


static func _vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func _ints(a: Array, n: int) -> Array[int]:
	var out: Array[int] = []
	for i in range(n):
		out.append(int(a[i]) if i < a.size() else 0)
	return out


## The stone nodes named in the JSON, with their axis (bottom to top centre of the
## mesh box) in model space; names the model lacks are skipped.
func _collect_stones(model: Node3D, list: Array) -> void:
	for e in list:
		var node: Node3D = model.find_child(String(e.get("knoten", "")), true, false) as Node3D
		if node == null:
			continue
		var xf: Transform3D = _relative(node, model)
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi == null:
			for child in node.find_children("*", "MeshInstance3D", true, false):
				mi = child as MeshInstance3D
				xf = xf * _relative(mi, node)
				break
		var box: AABB = mi.get_aabb() if mi != null and mi.mesh != null else AABB()
		var c: Vector3 = box.get_center()
		var scale_xz: float = (xf.basis.x.length() + xf.basis.z.length()) * 0.5
		stones.append({"node": node, "mesh": mi, "rank": int(e.get("rang", stones.size())),
			"a": xf * Vector3(c.x, box.position.y, c.z), "b": xf * Vector3(c.x, box.end.y, c.z),
			"thick": float(e.get("staerke", minf(box.size.x, box.size.z) * 0.75 * scale_xz))})


## Transform of `node` relative to its ancestor `root`.
static func _relative(node: Node, root: Node) -> Transform3D:
	var xf: Transform3D = Transform3D()
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


# --- Stages -----------------------------------------------------------------------------

func show_destruction_stage(stage: int) -> void:
	stage = clampi(stage, 0, 3)
	_set_stones(stones_lost_by_stage[stage])
	_set_view(DECAY_BY_STAGE[stage], stage > 0, stage == 1 or stage == 2)


## Building.construction_visual_stage() 1..4 (5 = finished).
func show_build_stage(stage: int) -> void:
	if stage >= 1 and stage <= 4:
		_set_stones(stones_lost_by_build[stage - 1])
	match stage:
		1:
			_set_view(DECAY_GONE, true, false)
		2:
			_set_view(DECAY_GONE, true, true)
		3:
			_set_view(DECAY_BY_STAGE[2], true, true)
		4:
			_set_view(DECAY_BY_STAGE[1], true, true)
		_:
			show_destruction_stage(0)


## True when nothing of the model is left once everything breaks off (a stone circle
## keeps its platform, which sinks like before).
func collapses_completely() -> bool:
	return hull_decays


## Number of stones currently gone.
func stones_lost() -> int:
	return _stones_lost


func _set_stones(lost: int) -> void:
	_stones_lost = lost
	for st in stones:
		(st.node as Node3D).visible = int(st.rank) >= lost


func _set_view(p_decay: float, fixed: bool, upper: bool) -> void:
	if _fixed != null:
		_fixed.visible = fixed
		_upper.visible = upper
	if not hull_decays:
		return
	if p_decay == _decay:
		return
	# A whole shell keeps the model's own materials: then the finished building looks
	# exactly as before (the custom shader lit one roof flank ~10 % darker than
	# StandardMaterial3D, measured 2026-12-07).
	var swap: bool = (_decay > 0.0) != (p_decay > 0.0) or _decay < 0.0
	_decay = p_decay
	for h in range(_hull.size()):
		var mi: MeshInstance3D = _hull[h]
		mi.visible = p_decay < DECAY_GONE
		mi.set_instance_shader_parameter("decay", p_decay)
		if swap:
			var mats: Array = _decay_mats[h] if p_decay > 0.0 else _whole_mats[h]
			for i in range(mats.size()):
				mi.set_surface_override_material(i, mats[i])


# --- Shards -----------------------------------------------------------------------------

## Pieces for the step from destruction stage `from_stage` to `to_stage`: the shell
## tiles that vanish on the way, and the upper beams when stage 3 is reached.
## null when nothing breaks off.
func shards_for_loss(from_stage: int, to_stage: int, terrain_data: TerrainData) -> BuildingShards:
	from_stage = clampi(from_stage, 0, 3)
	to_stage = clampi(to_stage, 0, 3)
	if to_stage <= from_stage:
		return null
	var lost_beams: Array[Dictionary] = []
	if from_stage < 3 and to_stage == 3:
		lost_beams = _beams_where(true)
	return _make_shards(DECAY_BY_STAGE[from_stage], DECAY_BY_STAGE[to_stage], lost_beams,
		_stones_ranked(stones_lost_by_stage[from_stage], stones_lost_by_stage[to_stage]),
		terrain_data)


## Everything still standing breaks off (the building is destroyed).
func shards_for_collapse(terrain_data: TerrainData) -> BuildingShards:
	var lost_beams: Array[Dictionary] = []
	if _fixed != null and _fixed.visible:
		lost_beams = _beams_where(false)
	if _upper != null and _upper.visible:
		lost_beams.append_array(_beams_where(true))
	var from: float = _decay if _hull.size() > 0 and _hull[0].visible else DECAY_GONE
	var lost_stones: Array[Dictionary] = _stones_ranked(_stones_lost, stones.size())
	var shards: BuildingShards = _make_shards(from, 2.0, lost_beams, lost_stones, terrain_data)
	_set_stones(stones.size())
	return shards


func _beams_where(upper: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in beams:
		if bool(b.upper) == upper:
			out.append(b)
	return out


## Stones with rank in [from_lost, to_lost): the ones lost on the way.
func _stones_ranked(from_lost: int, to_lost: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for st in stones:
		if int(st.rank) >= from_lost and int(st.rank) < to_lost:
			out.append(st)
	return out


func _make_shards(decay_from: float, decay_to: float, lost_beams: Array[Dictionary],
		lost_stones: Array[Dictionary], terrain_data: TerrainData) -> BuildingShards:
	if not is_inside_tree():
		return null
	var tiles: Array[Dictionary] = []
	if hull_decays and decay_to > decay_from:
		for t in _tiles():
			if float(t.score) >= decay_from and float(t.score) < decay_to:
				tiles.append(t)
	tiles = _spread(tiles, MAX_TILE_SHARDS)
	lost_beams = _spread(lost_beams, MAX_BEAM_SHARDS)
	if tiles.is_empty() and lost_beams.is_empty() and lost_stones.is_empty():
		return null
	var shards: BuildingShards = BuildingShards.new()
	shards.terrain_data = terrain_data
	var centre: Vector3 = global_position
	for i in range(tiles.size()):
		_add_tile_shard(shards, tiles[i], centre, i)
	for i in range(lost_beams.size()):
		var b: Dictionary = lost_beams[i]
		_add_bar_shards(shards, b.a, b.b, thickness, _beam_mat, 2, centre, i)
	for i in range(lost_stones.size()):
		var st: Dictionary = lost_stones[i]
		var mi: MeshInstance3D = st.mesh
		var mat: Material = mi.get_active_material(0) if mi != null else _beam_mat
		_add_bar_shards(shards, st.a, st.b, float(st.thick), mat, 3, centre, 100 + i)
	return shards


## At most `cap` entries, picked evenly over the list (deterministic).
static func _spread(list: Array[Dictionary], cap: int) -> Array[Dictionary]:
	if list.size() <= cap:
		return list
	var out: Array[Dictionary] = []
	for i in range(cap):
		out.append(list[int(float(i) * float(list.size()) / float(cap))])
	return out


## Fixed pseudo-random 0..1 for shard i, channel k (no randf: render paths stay off
## the test RNG stream).
static func _jitter(i: int, k: int) -> float:
	return float(_hash(Vector3i(i, k, 7)) & 65535) / 65535.0


func _add_tile_shard(shards: BuildingShards, t: Dictionary, centre: Vector3, i: int) -> void:
	var mi: MeshInstance3D = _hull[int(t.mesh)]
	var corners: Array[Vector3] = tile_corners(t)
	var n: Vector3 = t.n
	var c: Vector3 = (corners[0] + corners[1] + corners[2]) / 3.0
	var t1: Vector3 = (corners[1] - corners[0]).normalized()
	var t2: Vector3 = n.cross(t1).normalized()
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	for q in corners:
		var r: Vector3 = (q - c) * SHARD_TILE_SCALE
		verts.append(Vector3(r.dot(t1), r.dot(t2), 0.0))
		uvs.append(_uv_at(t, c + r))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _decay_mats[int(t.mesh)][int(t.surface)])
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.mesh = mesh
	var g: Transform3D = mi.global_transform
	piece.transform = Transform3D(g.basis * Basis(t1, t2, n), g * c)
	piece.set_instance_shader_parameter("decay", -1.0)
	var out: Vector3 = g.basis * n
	out.y = 0.0
	if out.length_squared() < 0.04:
		out = piece.transform.origin - centre
		out.y = 0.0
	out = out.normalized() if out.length_squared() > 0.0001 else Vector3.RIGHT
	var vel: Vector3 = out * (1.4 + 1.6 * _jitter(i, 1)) + Vector3.UP * (1.6 + 1.8 * _jitter(i, 2))
	var spin: Vector3 = Vector3(3.2, 2.1, 2.7) * (0.5 + _jitter(i, 3))
	shards.add_piece(piece, vel, spin, BuildingShards.LIE_TILE, 0.03)


## A lost beam (or stone) breaks into `parts` pieces at jittered points along a -> e
## (model space); every piece flies off. A beam breaks in two, a stone in three.
func _add_bar_shards(shards: BuildingShards, a: Vector3, e: Vector3, thick: float,
		mat: Material, parts: int, centre: Vector3, i: int) -> void:
	var cuts: Array[float] = [0.0]
	for k in range(1, parts):
		cuts.append((float(k) + (_jitter(i, 3 + k) - 0.5) * 0.6) / float(parts))
	cuts.append(1.0)
	var g: Transform3D = global_transform
	for half in range(parts):
		var pa: Vector3 = a.lerp(e, cuts[half])
		var pb: Vector3 = a.lerp(e, cuts[half + 1])
		var length: float = pa.distance_to(pb)
		if length < 0.05:
			continue
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add_box(st, Transform3D(), Vector3(length * 0.95, thick, thick))
		var piece: MeshInstance3D = MeshInstance3D.new()
		piece.mesh = st.commit()
		piece.material_override = mat
		var mid: Vector3 = (pa + pb) * 0.5
		piece.transform = g * Transform3D(_beam_basis(pa, pb), mid)
		var out: Vector3 = piece.transform.origin - centre
		out.y = 0.0
		out = out.normalized() if out.length_squared() > 0.0001 else Vector3.FORWARD
		var k: int = i * parts + half
		var vel: Vector3 = out * (0.8 + 1.3 * _jitter(k, 5)) + Vector3.UP * (1.0 + 1.6 * _jitter(k, 6))
		var spin: Vector3 = Vector3(1.7, 2.4, 1.3) * (0.4 + _jitter(k, 7))
		shards.add_piece(piece, vel, spin, BuildingShards.LIE_BEAM, thick * 0.5)


# --- Shell tiles (CPU twin of the shader) -------------------------------------------------

static func _hash(c: Vector3i) -> int:
	var h: int = (((c.x & MASK32) * 73856093) & MASK32) \
		^ (((c.y & MASK32) * 19349663) & MASK32) \
		^ (((c.z & MASK32) * 83492791) & MASK32)
	h ^= h >> 13
	h = (h * 1540483477) & MASK32
	h ^= h >> 15
	return h


## Shifted lattice point g of the projection axis, in edges (decay_lattice() in the shader).
static func _lattice(g: Vector2i, axis: int) -> Vector2:
	var h: int = _hash(Vector3i(g.x, g.y, axis + 101))
	var j: Vector2 = Vector2(float(h & 65535), float(h >> 16)) / 65535.0 * 2.0 - Vector2.ONE
	return Vector2(float(g.x) + 0.5 * float(g.y), float(g.y) * 0.8660254) + j * TILE_JITTER


static func _edge(a: Vector2, b: Vector2, p: Vector2) -> float:
	return (b - a).cross(p - a)


## Main axis of a face normal: 0 = x, 1 = y, 2 = z (ties as in the shader).
static func _axis_of(n: Vector3) -> int:
	var an: Vector3 = n.abs()
	if an.x >= an.y and an.x >= an.z:
		return 0
	return 1 if an.y >= an.z else 2


## Point in tile units (2D on the projection plane, depth along the axis) -> metres.
static func _from_plane(axis: int, uv: Vector2, depth: float) -> Vector3:
	var q: Vector3
	match axis:
		0: q = Vector3(depth, uv.y, uv.x)
		1: q = Vector3(uv.x, depth, uv.y)
		_: q = Vector3(uv.x, uv.y, depth)
	return (q - DECAY_OFFSET) * TILE


## Shell piece under the model-space point p on a face with normal n: the same piece as
## decay_score() in the shader picks. Returns {key: Vector3i (unique per piece and
## projection), score: float, axis: int, corners: PackedVector2Array (the piece, in
## tile units on the projection plane)}.
static func tile_at(p: Vector3, n: Vector3, height: float) -> Dictionary:
	var axis: int = _axis_of(n)
	var q: Vector3 = p / TILE + DECAY_OFFSET
	var uv: Vector2
	var d: float
	var grad: Vector2
	match axis:
		0:
			uv = Vector2(q.z, q.y); d = q.x; grad = -Vector2(n.z, n.y) / n.x
		1:
			uv = Vector2(q.x, q.z); d = q.y; grad = -Vector2(n.x, n.z) / n.y
		_:
			uv = Vector2(q.x, q.y); d = q.z; grad = -Vector2(n.x, n.y) / n.z
	var st: Vector2 = Vector2(uv.x - uv.y * 0.57735027, uv.y * 1.15470054)
	var base: Vector2i = Vector2i(floori(st.x), floori(st.y))
	var pts: Array[Vector2] = []
	for k in range(16):
		pts.append(_lattice(base + Vector2i((k & 3) - 1, (k >> 2) - 1), axis))
	for dj in range(-1, 2):
		for di in range(-1, 2):
			for up in range(2):
				var k0: int = di + 1 + (dj + 1) * 4
				var a: Vector2 = pts[k0] if up == 0 else pts[k0 + 1]
				var b: Vector2 = pts[k0 + 1] if up == 0 else pts[k0 + 5]
				var c: Vector2 = pts[k0 + 4]
				if _edge(a, b, uv) < 0.0 or _edge(b, c, uv) < 0.0 or _edge(c, a, uv) < 0.0:
					continue
				var cell: Vector2i = base + Vector2i(di, dj)
				var full: Vector2 = (a + b + c) / 3.0
				var corners: PackedVector2Array = PackedVector2Array([a, b, c])
				var half: int = 0
				var hh: int = _hash(Vector3i(cell.x * 2 + up, cell.y, axis + 7))
				if (hh & 65535) < TILE_HALVED:
					var corner: int = (hh >> 16) % 3
					var v0: Vector2 = corners[corner]
					var v1: Vector2 = corners[(corner + 1) % 3]
					var v2: Vector2 = corners[(corner + 2) % 3]
					var m: Vector2 = (v1 + v2) * 0.5
					if _edge(v0, m, uv) < 0.0:
						corners = PackedVector2Array([v0, v1, m])
					else:
						corners = PackedVector2Array([v0, m, v2])
						half = 1
				var centre: Vector2 = (corners[0] + corners[1] + corners[2]) / 3.0
				var layer: int = floori((d + grad.dot(full - uv)) / TILE_LAYER)
				var y: float = d + grad.dot(centre - uv) if axis == 1 else centre.y
				var key: Vector3i = Vector3i(cell.x * 2 + up, cell.y * 2 + half, layer * 3 + axis)
				var noise: float = float(_hash(key) & 65535) / 65535.0
				var score: float = lerpf(noise,
					1.0 - clampf((y - DECAY_OFFSET.y) * TILE / height, 0.0, 1.0), HEIGHT_WEIGHT)
				return {"key": key, "score": score, "axis": axis, "corners": corners}
	return {"key": Vector3i(0x7FFFFFFF, 0, axis), "score": 1.0, "axis": axis,
		"corners": PackedVector2Array()}


## All shell pieces of this kind: one entry per (mesh, piece) with the mesh triangle
## whose plane the flying piece lies in. Sampled once per kind from the mesh data; empty without real
## mesh data (headless).
func _tiles() -> Array:
	if _tile_cache.has(kind):
		return _tile_cache[kind]
	var cells: Dictionary = {}
	for h in range(_hull.size()):
		var mesh: Mesh = _hull[h].mesh
		for s in range(mesh.get_surface_count()):
			var arr: Array = mesh.surface_get_arrays(s)
			if arr.is_empty():
				continue
			_sample_surface(arr, h, s, cells)
	var out: Array = cells.values()
	_tile_cache[kind] = out
	return out


func _sample_surface(arr: Array, h: int, s: int, cells: Dictionary) -> void:
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null \
		else PackedVector3Array()
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null \
		else PackedVector2Array()
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null \
		else PackedInt32Array()
	var count: int = idx.size() if idx.size() > 0 else verts.size()
	for t in range(0, count - 2, 3):
		var i0: int = idx[t] if idx.size() > 0 else t
		var i1: int = idx[t + 1] if idx.size() > 0 else t + 1
		var i2: int = idx[t + 2] if idx.size() > 0 else t + 2
		var p0: Vector3 = verts[i0]
		var e1: Vector3 = verts[i1] - p0
		var e2: Vector3 = verts[i2] - p0
		var cross: Vector3 = e1.cross(e2)
		var area: float = cross.length() * 0.5
		if area < 0.0004:
			continue
		var n: Vector3 = cross.normalized()
		if normals.size() > i0 and n.dot(normals[i0] + normals[i1] + normals[i2]) < 0.0:
			n = -n
		var uv0: Vector2 = uvs[i0] if uvs.size() > i0 else Vector2.ZERO
		var duv1: Vector2 = (uvs[i1] - uv0) if uvs.size() > i1 else Vector2.ZERO
		var duv2: Vector2 = (uvs[i2] - uv0) if uvs.size() > i2 else Vector2.ZERO
		var samples: int = clampi(int(ceil(area / (TILE * TILE) * 14.0)), 1, 80)
		for k in range(samples):
			# R2 low-discrepancy points folded into the triangle.
			var u: float = fposmod(0.5 + float(k) * 0.7548776662, 1.0)
			var v: float = fposmod(0.5 + float(k) * 0.5698402910, 1.0)
			if u + v > 1.0:
				u = 1.0 - u
				v = 1.0 - v
			var p: Vector3 = p0 + e1 * u + e2 * v
			var piece: Dictionary = tile_at(p, n, shell_height)
			if (piece.corners as PackedVector2Array).is_empty():
				continue
			var k3: Vector3i = piece.key
			var key: Vector4i = Vector4i(k3.x, k3.y, k3.z, h)
			if cells.has(key):
				continue
			cells[key] = {"mesh": h, "surface": s, "score": piece.score, "axis": piece.axis,
				"corners": piece.corners, "p0": p0, "e1": e1, "e2": e2, "n": n,
				"uv0": uv0, "duv1": duv1, "duv2": duv2}


## UV of point q in the plane of the tile's triangle (affine, also outside of it).
static func _uv_at(t: Dictionary, q: Vector3) -> Vector2:
	var e1: Vector3 = t.e1
	var e2: Vector3 = t.e2
	var v: Vector3 = q - (t.p0 as Vector3)
	var d00: float = e1.dot(e1)
	var d01: float = e1.dot(e2)
	var d11: float = e2.dot(e2)
	var d20: float = v.dot(e1)
	var d21: float = v.dot(e2)
	var den: float = d00 * d11 - d01 * d01
	if absf(den) < 1e-9:
		return t.uv0
	var a: float = (d11 * d20 - d01 * d21) / den
	var b: float = (d00 * d21 - d01 * d20) / den
	return (t.uv0 as Vector2) + (t.duv1 as Vector2) * a + (t.duv2 as Vector2) * b


## Corners of a shell piece (model space) in the plane of its mesh triangle.
static func tile_corners(t: Dictionary) -> Array[Vector3]:
	var axis: int = t.axis
	var n: Vector3 = t.n
	var q0: Vector3 = (t.p0 as Vector3) / TILE + DECAY_OFFSET
	var uv0: Vector2
	var d0: float
	var grad: Vector2
	match axis:
		0:
			uv0 = Vector2(q0.z, q0.y); d0 = q0.x; grad = -Vector2(n.z, n.y) / n.x
		1:
			uv0 = Vector2(q0.x, q0.z); d0 = q0.y; grad = -Vector2(n.x, n.z) / n.y
		_:
			uv0 = Vector2(q0.x, q0.y); d0 = q0.z; grad = -Vector2(n.x, n.y) / n.z
	var out: Array[Vector3] = []
	for uv in (t.corners as PackedVector2Array):
		out.append(_from_plane(axis, uv, d0 + grad.dot(uv - uv0)))
	return out


# --- Building the skeleton ------------------------------------------------------------------

func _collect_hull(node: Node, skip: Array[Node]) -> void:
	if skip.has(node):
		return
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null and node.name != "Flag":
		_hull.append(node)
	for child in node.get_children():
		_collect_hull(child, skip)


## Top of the shell in mesh space (the shader works in mesh space too).
func _measure_height() -> float:
	var top: float = 0.0
	for mi in _hull:
		top = maxf(top, mi.get_aabb().end.y)
	return maxf(top, 1.0)


func _convert_hull() -> void:
	for mi in _hull:
		var whole: Array = []
		var cut: Array = []
		for i in range(mi.mesh.get_surface_count()):
			var over: Material = mi.get_surface_override_material(i)
			whole.append(over)
			if over is ShaderMaterial:
				# Tribe emblem (per building, already tinted): its shader decays too.
				(over as ShaderMaterial).set_shader_parameter("decay_tile", TILE)
				(over as ShaderMaterial).set_shader_parameter("decay_height", shell_height)
				cut.append(over)
			else:
				cut.append(_shell_material(mi.mesh.surface_get_material(i), shell_height))
		_whole_mats.append(whole)
		_decay_mats.append(cut)


## The glTF material as a decay-shader material; shared by all buildings of a kind.
static func _shell_material(src: Material, height: float) -> ShaderMaterial:
	if src != null and _shell_cache.has(src):
		return _shell_cache[src]
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHELL_SHADER
	mat.set_shader_parameter("decay_tile", TILE)
	mat.set_shader_parameter("decay_height", height)
	var base: BaseMaterial3D = src as BaseMaterial3D
	if base != null:
		mat.set_shader_parameter("albedo_tex", base.albedo_texture)
		mat.set_shader_parameter("has_albedo_tex", base.albedo_texture != null)
		mat.set_shader_parameter("albedo_color", base.albedo_color)
		mat.set_shader_parameter("roughness_value", base.roughness)
		mat.set_shader_parameter("specular_value", base.metallic_specular)
		mat.set_shader_parameter("decay_single_sided", base.cull_mode != BaseMaterial3D.CULL_DISABLED)
		if base.emission_enabled:
			mat.set_shader_parameter("emission_energy", base.emission_energy_multiplier)
	else:
		mat.set_shader_parameter("has_albedo_tex", false)
		mat.set_shader_parameter("albedo_color", BEAM_COLOR)
	if src != null:
		_shell_cache[src] = mat
	return mat


## The model's own beam material (BEAM_MATERIALS from tools/gebaeude), else plain wood.
func _find_beam_material() -> Material:
	for mi in _hull:
		for i in range(mi.mesh.get_surface_count()):
			var src: Material = mi.mesh.surface_get_material(i)
			if src != null and src.resource_name in BEAM_MATERIALS:
				return src
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = BEAM_COLOR
	mat.roughness = 1.0
	return mat


func _build_beams(upper: bool) -> MeshInstance3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in beams:
		if bool(b.upper) != upper:
			continue
		var a: Vector3 = b.a
		var e: Vector3 = b.b
		# A little longer than the axis so the joints close.
		_add_box(st, Transform3D(_beam_basis(a, e), (a + e) * 0.5),
			Vector3(a.distance_to(e) + thickness * 0.6, thickness, thickness))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "BeamsUpper" if upper else "BeamsFixed"
	mi.mesh = st.commit()
	mi.material_override = _beam_mat
	add_child(mi)
	return mi


## Basis with X along a -> b and Y as close to up as possible.
static func _beam_basis(a: Vector3, b: Vector3) -> Basis:
	var x: Vector3 = (b - a).normalized()
	var hint: Vector3 = Vector3.UP if absf(x.y) < 0.9 else Vector3.BACK
	var y: Vector3 = (hint - x * x.dot(hint)).normalized()
	return Basis(x, y, x.cross(y))


## Box of `size` centred on xform.origin with flat normals; UVs run along X (wood grain).
static func _add_box(st: SurfaceTool, xform: Transform3D, size: Vector3) -> void:
	var h: Vector3 = size * 0.5
	# Each face: normal + its 4 corners (counter-clockwise seen from outside).
	var faces: Array = [
		[Vector3(1, 0, 0), [Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z)]],
		[Vector3(-1, 0, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, 1, 0), [Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, -1, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)]],
		[Vector3(0, 0, 1), [Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]],
		[Vector3(0, 0, -1), [Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)]],
	]
	for f in faces:
		var fn: Vector3 = f[0]
		var n: Vector3 = (xform.basis * fn).normalized()
		var corners: Array = f[1]
		var p: Array[Vector3] = []
		var uv: Array[Vector2] = []
		for v in corners:
			var c: Vector3 = v
			p.append(xform * c)
			if absf(fn.x) > 0.5:
				uv.append(Vector2(c.z, c.y) / BEAM_TEX_METRES)
			elif absf(fn.y) > 0.5:
				uv.append(Vector2(c.x, c.z) / BEAM_TEX_METRES)
			else:
				uv.append(Vector2(c.x, c.y) / BEAM_TEX_METRES)
		# Godot's front faces are clockwise: emit the quad reversed (as Scaffold does).
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_normal(n)
			st.set_uv(uv[idx])
			st.add_vertex(p[idx])
