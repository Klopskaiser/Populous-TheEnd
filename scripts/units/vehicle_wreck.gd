class_name VehicleWreck extends RefCounted

## Breaks a vehicle model into flying pieces when it is destroyed on land (user spec
## 2026-12-07): the fire ram is blown apart, the catapult only splinters and falls
## apart. Every mesh of the model is cut into spatial chunks (a wheel or the flag stays
## one piece), each chunk flies as its own MeshInstance3D with the model's materials
## and is ticked by BuildingShards (tumble, land, lie, sink). Pure visual: nothing
## here touches the simulation or the RNG stream.

## How the model breaks.
const SPLINTER: int = 0   # catapult: few big pieces, they just fall apart
const BLAST: int = 1      # fire ram: many small pieces, blown high and wide
## Edge of a chunk cell (metres, model space) per style.
const CELL: Array[float] = [0.55, 0.3]
## Safety cap per wreck.
const MAX_PIECES: int = 80

## "<mesh id>:<cell>" -> Array of {mesh, surfaces, centre, half_y} (mesh space).
static var _chunk_cache: Dictionary = {}
## Source material -> double-sided copy (a chunk is an open shell).
static var _two_sided_cache: Dictionary = {}


## Pieces of every visible mesh under `model`, already placed in world space; null
## when the model gives none (no mesh data: imported models headless). `cell` > 0
## overrides the chunk size of the style (a very coarse model needs bigger chunks, or
## every piece is a lone triangle). `speed` scales the launch velocities (the
## exploding giant golem, Golem.explode_overdrive), `max_pieces` the cap, and
## `bake_pose` cuts a skinned mesh in its current pose instead of its rest pose
## (such a baked mesh is cut once, not cached).
static func shatter(model: Node3D, style: int, terrain_data: TerrainData,
		seed: int = 0, cell: float = -1.0, speed: float = 1.0,
		max_pieces: int = MAX_PIECES, bake_pose: bool = false) -> BuildingShards:
	if model == null:
		return null
	style = clampi(style, SPLINTER, BLAST)
	var centre: Vector3 = _world(model).origin
	var shards: BuildingShards = BuildingShards.new()
	shards.terrain_data = terrain_data
	var n: int = 0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null or mi.name == "BlobShadow" or not _shown(mi, model):
			continue
		var g: Transform3D = _world(mi)
		var scale_y: float = g.basis.get_scale().y
		var mesh: Mesh = mi.mesh
		var baked: bool = false
		if bake_pose and mi.skin != null and mi.is_inside_tree() \
				and mi.has_method("bake_mesh_from_current_skeleton_pose"):
			var posed: ArrayMesh = mi.bake_mesh_from_current_skeleton_pose()
			if posed != null and posed.get_surface_count() > 0:
				mesh = posed
				baked = true
		for c in _chunks(mesh, cell if cell > 0.0 else CELL[style], not baked):
			if n >= max_pieces:
				break
			var piece: MeshInstance3D = MeshInstance3D.new()
			piece.mesh = c.mesh
			var surfaces: PackedInt32Array = c.surfaces
			for k in range(surfaces.size()):
				piece.set_surface_override_material(k, _two_sided(mi, surfaces[k]))
			piece.transform = g * Transform3D(Basis(), c.centre)
			_launch(shards, piece, style, centre, seed, n, float(c.half_y) * scale_y, speed)
			n += 1
	if n == 0:
		shards.free()
		return null
	return shards


## World transform; outside the tree the chain of parent transforms.
static func _world(node: Node3D) -> Transform3D:
	if node.is_inside_tree():
		return node.global_transform
	var xf: Transform3D = Transform3D()
	var n: Node = node
	while n != null:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


## Visible up to (not including) the model root: the root may already be hidden.
static func _shown(node: Node, root: Node) -> bool:
	var n: Node = node
	while n != null and n != root:
		if n is Node3D and not (n as Node3D).visible:
			return false
		n = n.get_parent()
	return true


static func _launch(shards: BuildingShards, piece: MeshInstance3D, style: int,
		centre: Vector3, seed: int, i: int, half_y: float, speed: float = 1.0) -> void:
	var out: Vector3 = piece.transform.origin - centre
	out.y = 0.0
	if out.length_squared() < 0.0004:
		out = Vector3.RIGHT.rotated(Vector3.UP, TAU * jitter(seed, i, 0))
	# A little scatter around the straight outward line.
	out = out.normalized().rotated(Vector3.UP, (jitter(seed, i, 1) - 0.5) * 0.9)
	var tumble: Vector3 = Vector3(jitter(seed, i, 2) - 0.5, jitter(seed, i, 3) - 0.5,
		jitter(seed, i, 4) - 0.5)
	var vel: Vector3
	var spin: Vector3
	if style == BLAST:
		vel = out * (2.2 + 3.6 * jitter(seed, i, 5)) + Vector3.UP * (3.5 + 4.5 * jitter(seed, i, 6))
		spin = tumble * 16.0
	else:
		vel = out * (0.7 + 1.3 * jitter(seed, i, 5)) + Vector3.UP * (0.8 + 1.4 * jitter(seed, i, 6))
		spin = tumble * 7.0
	shards.add_piece(piece, vel * speed, spin, BuildingShards.LIE_KEEP, maxf(half_y * 0.6, 0.03))


## Fixed pseudo-random 0..1 (no randf: render paths stay off the test RNG stream).
static func jitter(seed: int, i: int, k: int) -> float:
	return float(hash([seed, i, k]) & 0xFFFF) / 65535.0


static func _two_sided(mi: MeshInstance3D, surface: int) -> Material:
	var src: Material = mi.get_active_material(surface)
	var base: BaseMaterial3D = src as BaseMaterial3D
	if base == null or base.cull_mode == BaseMaterial3D.CULL_DISABLED:
		return src
	# Only the model's own materials are shared and cached; an override (the tribe
	# colour of the flag) is copied for this wreck alone.
	var shared: bool = src == mi.mesh.surface_get_material(surface)
	if shared and _two_sided_cache.has(src):
		return _two_sided_cache[src]
	var copy: BaseMaterial3D = base.duplicate() as BaseMaterial3D
	copy.cull_mode = BaseMaterial3D.CULL_DISABLED
	if shared:
		_two_sided_cache[src] = copy
	return copy


## The mesh cut into chunks of `cell` metres (by triangle centroid); a mesh hardly
## bigger than a cell stays whole. Built once per mesh and cell size (`cache` false:
## a one-off mesh, e.g. a baked pose, whose id may be reused once it is freed).
static func _chunks(mesh: Mesh, cell: float, cache: bool = true) -> Array:
	var key: String = "%d:%.3f" % [mesh.get_instance_id(), cell]
	if cache and _chunk_cache.has(key):
		return _chunk_cache[key]
	var whole: bool = mesh.get_aabb().get_longest_axis_size() <= cell * 1.5
	# cell key -> surface -> {v, n, uv, col}
	var groups: Dictionary = {}
	for s in range(mesh.get_surface_count()):
		var arr: Array = mesh.surface_get_arrays(s)
		if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
			continue
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null \
			else PackedVector3Array()
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null \
			else PackedVector2Array()
		var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null \
			else PackedColorArray()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null \
			else PackedInt32Array()
		var count: int = idx.size() if idx.size() > 0 else verts.size()
		for t in range(0, count - 2, 3):
			var tri: Array[int] = [t, t + 1, t + 2]
			if idx.size() > 0:
				tri = [idx[t], idx[t + 1], idx[t + 2]]
			var cell_key: Vector3i = Vector3i.ZERO
			if not whole:
				var c: Vector3 = (verts[tri[0]] + verts[tri[1]] + verts[tri[2]]) / 3.0
				cell_key = Vector3i((c / cell).floor())
			if not groups.has(cell_key):
				groups[cell_key] = {}
			var by_surface: Dictionary = groups[cell_key]
			if not by_surface.has(s):
				# Plain Arrays: they are shared by reference, packed arrays are copied.
				by_surface[s] = {"v": [], "n": [], "uv": [], "col": []}
			var g: Dictionary = by_surface[s]
			var gv: Array = g.v
			var gn: Array = g.n
			var guv: Array = g.uv
			var gcol: Array = g.col
			for vi in tri:
				gv.append(verts[vi])
				if normals.size() > vi:
					gn.append(normals[vi])
				if uvs.size() > vi:
					guv.append(uvs[vi])
				if cols.size() > vi:
					gcol.append(cols[vi])
	var out: Array = []
	var keys: Array = groups.keys()
	keys.sort()
	for cell_key in keys:
		var by_surface: Dictionary = groups[cell_key]
		var box: AABB = AABB()
		var first: bool = true
		for g in by_surface.values():
			for p in (g.v as Array):
				if first:
					box = AABB(p, Vector3.ZERO)
					first = false
				else:
					box = box.expand(p)
		var centre: Vector3 = box.get_center()
		var chunk: ArrayMesh = ArrayMesh.new()
		var surfaces: PackedInt32Array = PackedInt32Array()
		var surface_ids: Array = by_surface.keys()
		surface_ids.sort()
		for s in surface_ids:
			var g: Dictionary = by_surface[s]
			var v: PackedVector3Array = PackedVector3Array(g.v)
			for i in range(v.size()):
				v[i] -= centre
			var arrays: Array = []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = v
			if (g.n as Array).size() == v.size():
				arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(g.n)
			if (g.uv as Array).size() == v.size():
				arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(g.uv)
			if (g.col as Array).size() == v.size():
				arrays[Mesh.ARRAY_COLOR] = PackedColorArray(g.col)
			chunk.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			surfaces.append(int(s))
		out.append({"mesh": chunk, "surfaces": surfaces, "centre": centre,
			"half_y": box.size.y * 0.5})
	if cache:
		_chunk_cache[key] = out
	return out
