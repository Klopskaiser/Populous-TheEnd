class_name GroundDecor extends Node3D

## Purely visual ground decoration (user request 2026-12-11): patches of real grass
## tufts in the grass band and scattered field stones. Nothing here touches the
## simulation — no collision, no navigation, no save game. The sand dunes of the
## same request live in the terrain shader (shaders/terrain_triplanar.gdshader,
## "dunes"), they are shading only.
##
## Everything is placed by HASHES of the cell and the map seed, never by randf():
## the decoration is the same on every start of a map and it leaves the global RNG
## stream of the tests alone (CLAUDE.md, "Determinismus").
##
## Grass: one MultiMesh per decor chunk (CHUNK x CHUNK cells) so the renderer can
## cull what the camera does not see. A chunk is rebuilt when the ground under it
## moves (Events.terrain_deformed), a few chunks per frame. Burnt ground and
## building footprints are handled in the shader (shaders/ground_grass.gdshader).
##
## Stones: three meshes from assets/models/decor/stones.glb (tools/gebaeude,
## `steine`), one map-wide MultiMesh each. The stone list is fixed at setup; when
## the ground moves or a building appears, the stones are only set down again
## (new height, hidden under water and under footprints).
##
## Ferns (user request 2026-12-21, more vegetation): three meshes from
## assets/models/decor/ferns.glb (tools/gebaeude/modelle/wildnis.py), placed like the
## stones but in patches of the grass band, and only on maps whose WorldLook asks for
## them (`fern_density`, the Dornwildnis). Props of the missions (DecorProp) keep
## stones and ferns away from themselves (clear_around).

const CHUNK: int = 32

## Grass grows in patches: a cell carries tufts where the patch noise exceeds the
## threshold, more of them towards the middle of a patch.
const GRASS_PATCH_WAVELENGTH: float = 20.0
const GRASS_DETAIL_WAVELENGTH: float = 7.0
const GRASS_PATCH_THRESHOLD: float = 0.54
const GRASS_PATCH_FULL: float = 0.70
const GRASS_MAX_PER_CELL: int = 4
## The terrain shader blends sand into grass over the lower half of the grass band:
## no tufts while the ground still reads as sand, thinning in above that.
const GRASS_MIN_HEIGHT: float = TerrainData.GRASS_MIN \
	+ 0.3 * (TerrainData.GRASS_MAX - TerrainData.GRASS_MIN)
const GRASS_HEIGHT_FADE: float = 1.0
## Chunks rebuilt per frame (the first build of a map runs through the same queue).
const BUILD_PER_FRAME: int = 3
## A deformation settles this long before its chunks are rebuilt: an earthquake or
## a lava flow reports the same cells many times in a row.
const REBUILD_DELAY: float = 0.35
## Seconds between two looks at the building list (footprint map).
const BLOCK_POLL_INTERVAL: float = 0.5

## Stone sites per cell of map area; a site carries one to three stones.
const STONE_SITE_DENSITY: float = 0.016
## Share of the sites accepted on each ground: plenty on rock and on slopes too
## steep to walk, few in the meadow and on the beach.
const STONE_ACCEPT_ROCK: float = 1.0
const STONE_ACCEPT_STEEP: float = 1.0
const STONE_ACCEPT_GRASS: float = 0.22
const STONE_ACCEPT_SAND: float = 0.30
const STONE_SCALE_MIN: float = 0.45
const STONE_SCALE_MAX: float = 1.35
const STONE_MODEL: String = "models/decor/stones.glb"

## Ferns grow where the patch noise exceeds the threshold (a third of the grass band
## or so), a site carries one to four of them close together.
const FERN_PATCH_WAVELENGTH: float = 16.0
const FERN_PATCH_THRESHOLD: float = 0.50
const FERN_SCALE_MIN: float = 0.75
const FERN_SCALE_MAX: float = 1.25
const FERN_MODEL: String = "models/decor/ferns.glb"

## Mushrooms (2026-12-21, user request): three groups from assets/models/decor/
## mushrooms.glb (brown boletes, fly agarics, a honey fungus cluster), placed like the
## ferns but in their own, smaller patches. Only where a world asks for them
## (WorldLook.mushroom_density).
const MUSHROOM_PATCH_WAVELENGTH: float = 11.0
const MUSHROOM_PATCH_THRESHOLD: float = 0.58
const MUSHROOM_SCALE_MIN: float = 0.85
const MUSHROOM_SCALE_MAX: float = 1.3
const MUSHROOM_MODEL: String = "models/decor/mushrooms.glb"

var data: TerrainData = null
var terrain: Terrain = null
var building_manager: BuildingManager = null

var _seed: int = 0
var _grass_mesh: ArrayMesh = null
var _grass_material: ShaderMaterial = null
var _chunks: Dictionary[Vector2i, MultiMeshInstance3D] = {}
## Chunk -> seconds until it is rebuilt (0 = as soon as its turn comes).
var _dirty: Dictionary[Vector2i, float] = {}

## One entry per stone: [variant, x, z, scale, yaw, tilt_x, tilt_z].
var _stones: Array[Array] = []
var _stone_nodes: Array[MultiMeshInstance3D] = []
var _stones_dirty_in: float = -1.0

## Fern sites per cell of map area (WorldLook.fern_density; 0 = no ferns). Set before setup.
var fern_density: float = 0.0
## One entry per fern, laid out like the stones: [variant, x, z, scale, yaw, tilt_x, tilt_z].
var _ferns: Array[Array] = []
var _fern_nodes: Array[MultiMeshInstance3D] = []
## Mushroom sites per cell of map area (WorldLook.mushroom_density; 0 = none).
var mushroom_density: float = 0.0
## Skirmish map whose MapFlora zones they keep to (WorldLook.mushroom_zones; "" = anywhere).
var mushroom_zones: String = ""
var _mushrooms: Array[Array] = []
var _mushroom_nodes: Array[MultiMeshInstance3D] = []
## The world's ground colour and its strength (WorldLook.ground_tint): the tufts follow it
## and grow sparser. Set before setup.
var ground_tint: Color = Color.WHITE
var ground_tint_strength: float = 0.0
## Discs kept free of stones and ferns (props): [x, z, radius].
var _clear: Array[Array] = []

## Cells under a building footprint (1 = blocked), index `z * size + x`; the grass
## shader reads it as a texture, the stones ask it directly.
var _blocked: PackedByteArray = PackedByteArray()
var _block_texture: ImageTexture = null
var _block_signature: int = 0
var _block_timer: float = 0.0
var _scorch_seen: ImageTexture = null


func setup(p_data: TerrainData, p_terrain: Terrain, p_building_manager: BuildingManager,
		p_seed: int) -> void:
	data = p_data
	terrain = p_terrain
	building_manager = p_building_manager
	_seed = p_seed
	_blocked.resize(data.size * data.size)
	_block_texture = ImageTexture.create_from_image(Image.create_from_data(
		data.size, data.size, false, Image.FORMAT_R8, _blocked))
	_grass_mesh = build_tuft_mesh()
	_grass_material = _make_grass_material()
	@warning_ignore("integer_division")
	var chunk_count: int = (data.size + CHUNK - 1) / CHUNK
	for cz in range(chunk_count):
		for cx in range(chunk_count):
			_dirty[Vector2i(cx, cz)] = 0.0
	add_to_group(&"ground_decor")
	_stones = stone_list(data, _seed)
	_stone_nodes = _create_mesh_nodes(STONE_MODEL, "stone", "Stones")
	_ferns = fern_list(data, _seed, fern_density)
	if not _ferns.is_empty():
		_fern_nodes = _create_mesh_nodes(FERN_MODEL, "fern", "Ferns")
	_mushrooms = mushroom_list(data, _seed, mushroom_density, mushroom_zones)
	if not _mushrooms.is_empty():
		_mushroom_nodes = _create_mesh_nodes(MUSHROOM_MODEL, "mushroom", "Mushrooms")
	_place_stones()
	# Guarded: the Events autoload is absent in headless tests, and a node outside
	# the tree may not ask for absolute paths at all.
	var bus: Node = get_node_or_null("/root/Events") if is_inside_tree() else null
	if bus != null and not bus.terrain_deformed.is_connected(_on_terrain_deformed):
		bus.terrain_deformed.connect(_on_terrain_deformed)


func _process(delta: float) -> void:
	if data == null:
		return
	_poll_blocked(delta)
	_follow_scorch()
	if _stones_dirty_in >= 0.0:
		_stones_dirty_in -= delta
		if _stones_dirty_in < 0.0:
			_place_stones()
	if _dirty.is_empty():
		return
	var built: int = 0
	for chunk: Vector2i in _dirty.keys():
		var wait: float = _dirty[chunk] - delta
		if wait > 0.0:
			_dirty[chunk] = wait
			continue
		if built >= BUILD_PER_FRAME:
			_dirty[chunk] = 0.0
			continue
		_dirty.erase(chunk)
		_build_chunk(chunk)
		built += 1


## Builds every pending chunk at once (diagnosis stills, tests).
func build_all_now() -> void:
	for chunk: Vector2i in _dirty.keys():
		_build_chunk(chunk)
	_dirty.clear()
	if _stones_dirty_in >= 0.0:
		_stones_dirty_in = -1.0
		_place_stones()


func _on_terrain_deformed(rect: Rect2i) -> void:
	if data == null or rect.size.x <= 0 or rect.size.y <= 0:
		return
	# One cell of margin: a tuft's height comes from the four corners of its cell.
	var grown: Rect2i = rect.grow(1)
	@warning_ignore("integer_division")
	var c0: Vector2i = Vector2i(maxi(grown.position.x, 0) / CHUNK, maxi(grown.position.y, 0) / CHUNK)
	@warning_ignore("integer_division")
	var c1: Vector2i = Vector2i(mini(grown.end.x, data.size - 1) / CHUNK,
		mini(grown.end.y, data.size - 1) / CHUNK)
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			_dirty[Vector2i(cx, cz)] = REBUILD_DELAY
	_stones_dirty_in = REBUILD_DELAY


# --- Hashes -----------------------------------------------------------------------

## Deterministic 0..1 value for an integer cell and a salt (32-bit mixing).
static func hash01(x: int, z: int, salt: int) -> float:
	var h: int = ((x * 73856093) ^ (z * 19349663) ^ (salt * 83492791)) & 0xFFFFFFFF
	h = ((h ^ (h >> 15)) * 0x2C1B3C6D) & 0xFFFFFFFF
	h = ((h ^ (h >> 12)) * 0x297A2D39) & 0xFFFFFFFF
	h = h ^ (h >> 15)
	return float(h & 0xFFFFFF) / 16777216.0


## Smoothed value noise in 0..1 over the hash lattice.
static func value_noise(px: float, pz: float, salt: int) -> float:
	var ix: int = int(floor(px))
	var iz: int = int(floor(pz))
	var fx: float = px - float(ix)
	var fz: float = pz - float(iz)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	var a: float = hash01(ix, iz, salt)
	var b: float = hash01(ix + 1, iz, salt)
	var c: float = hash01(ix, iz + 1, salt)
	var d: float = hash01(ix + 1, iz + 1, salt)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz)


# --- Grass ------------------------------------------------------------------------

## How many tufts the cell carries (0 = none): only walkable grass-band cells
## inside a grass patch, thinning out towards the sand.
static func grass_count(td: TerrainData, cell: Vector2i, p_seed: int) -> int:
	if not td.is_grass(cell) or not td.is_walkable(cell):
		return 0
	var h: float = td.cell_height(cell)
	if h < GRASS_MIN_HEIGHT:
		return 0
	var n: float = 0.65 * value_noise(float(cell.x) / GRASS_PATCH_WAVELENGTH,
			float(cell.y) / GRASS_PATCH_WAVELENGTH, p_seed) \
		+ 0.35 * value_noise(float(cell.x) / GRASS_DETAIL_WAVELENGTH,
			float(cell.y) / GRASS_DETAIL_WAVELENGTH, p_seed + 1)
	if n < GRASS_PATCH_THRESHOLD:
		return 0
	var strength: float = clampf((n - GRASS_PATCH_THRESHOLD)
		/ (GRASS_PATCH_FULL - GRASS_PATCH_THRESHOLD), 0.0, 1.0)
	strength *= clampf((h - GRASS_MIN_HEIGHT) / GRASS_HEIGHT_FADE, 0.25, 1.0)
	return clampi(1 + int(strength * float(GRASS_MAX_PER_CELL)), 1, GRASS_MAX_PER_CELL)


## MultiMesh buffer of one chunk's tufts: 16 floats per tuft (3x4 transform in row
## order, then the tint). Static and headless-safe, the tests read it.
static func grass_buffer(td: TerrainData, chunk: Vector2i, p_seed: int) -> PackedFloat32Array:
	var buf: PackedFloat32Array = PackedFloat32Array()
	var x0: int = chunk.x * CHUNK
	var z0: int = chunk.y * CHUNK
	for z in range(z0, mini(z0 + CHUNK, td.size)):
		for x in range(x0, mini(x0 + CHUNK, td.size)):
			var count: int = grass_count(td, Vector2i(x, z), p_seed)
			for i in range(count):
				var salt: int = p_seed + 16 + i * 8
				var wx: float = (float(x) + hash01(x, z, salt)) * TerrainData.CELL_SIZE
				var wz: float = (float(z) + hash01(x, z, salt + 1)) * TerrainData.CELL_SIZE
				var yaw: float = hash01(x, z, salt + 2) * TAU
				var size: float = lerpf(0.8, 1.3, hash01(x, z, salt + 3))
				var wide: float = size * lerpf(0.9, 1.25, hash01(x, z, salt + 4))
				var shade: float = lerpf(0.82, 1.12, hash01(x, z, salt + 5))
				# Every eighth tuft or so is dry: a little yellow in the green.
				var dry: float = 1.0 if hash01(x, z, salt + 6) < 0.13 else 0.0
				var cs: float = cos(yaw)
				var sn: float = sin(yaw)
				buf.append_array(PackedFloat32Array([
					cs * wide, 0.0, sn * wide, wx,
					0.0, size, 0.0, td.get_height(wx, wz) - 0.02,
					-sn * wide, 0.0, cs * wide, wz,
					shade * lerpf(1.0, 1.22, dry), shade * lerpf(1.0, 1.05, dry),
					shade * lerpf(1.0, 0.62, dry), 1.0]))
	return buf


## One grass tuft: seven single-triangle blades leaning outwards, roots at the
## origin. UV.y runs 0 (root) to 1 (tip), UV.x is a per-blade phase for the wind.
## The blades are far wider than real ones: at the game's camera distance a real
## blade is thinner than a pixel and would only shimmer.
static func build_tuft_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	const BLADES: int = 7
	for i in range(BLADES):
		var a: float = TAU * (float(i) + 0.37 * hash01(i, 3, 901)) / float(BLADES)
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x)
		var root: Vector3 = dir * lerpf(0.02, 0.10, hash01(i, 5, 902))
		var height: float = lerpf(0.24, 0.40, hash01(i, 7, 903))
		var lean: float = lerpf(0.06, 0.20, hash01(i, 9, 904))
		var half: float = lerpf(0.045, 0.065, hash01(i, 11, 905))
		var phase: float = hash01(i, 13, 906)
		verts.append(root - side * half)
		verts.append(root + side * half)
		verts.append(root + dir * lean + Vector3(0.0, height, 0.0))
		for k in range(3):
			normals.append(Vector3.UP)
		uvs.append(Vector2(phase, 0.0))
		uvs.append(Vector2(phase, 0.0))
		uvs.append(Vector2(phase, 1.0))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Colours from the map's own grass texture (its mean), so the tufts sit in the
## meadow instead of on it: roots a bit darker than the ground, tips lighter.
func _make_grass_material() -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = preload("res://shaders/ground_grass.gdshader")
	var ground: Color = Terrain.COLOR_GRASS
	var tex: Texture2D = AssetLibrary.texture("textures/terrain/grass.png")
	var img: Image = tex.get_image() if tex != null else null
	if img != null:
		if img.is_compressed():
			img.decompress()
		img.resize(1, 1, Image.INTERPOLATE_LANCZOS)
		ground = img.get_pixel(0, 0)
		# The terrain shader mixes its height tint over the texture.
		ground = ground * Color.WHITE.lerp(Terrain.COLOR_GRASS, 0.35)
	var root: Color = ground * 0.78
	var tip: Color = ground.lerp(Color(0.62, 0.78, 0.30), 0.42) * 1.18
	if ground_tint_strength > 0.0:
		root = root.lerp(ground_tint * 0.62, ground_tint_strength)
		tip = tip.lerp(ground_tint * 1.05, ground_tint_strength)
	mat.set_shader_parameter("root_color", root)
	mat.set_shader_parameter("tip_color", tip)
	mat.set_shader_parameter("map_size", float(data.size) * TerrainData.CELL_SIZE)
	mat.set_shader_parameter("block_map", _block_texture)
	return mat


func _build_chunk(chunk: Vector2i) -> void:
	var buf: PackedFloat32Array = grass_buffer(data, chunk, _seed)
	var node: MultiMeshInstance3D = _chunks.get(chunk, null)
	if buf.is_empty():
		if node != null:
			node.queue_free()
			_chunks.erase(chunk)
		return
	if node == null:
		node = MultiMeshInstance3D.new()
		node.name = "Grass_%d_%d" % [chunk.x, chunk.y]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.material_override = _grass_material
		var mm_new: MultiMesh = MultiMesh.new()
		mm_new.transform_format = MultiMesh.TRANSFORM_3D
		mm_new.use_colors = true
		mm_new.mesh = _grass_mesh
		node.multimesh = mm_new
		add_child(node)
		_chunks[chunk] = node
	var mm: MultiMesh = node.multimesh
	@warning_ignore("integer_division")
	mm.instance_count = buf.size() / 16
	mm.buffer = buf


## The burn map belongs to the terrain and only exists once something burnt.
func _follow_scorch() -> void:
	if terrain == null or _grass_material == null:
		return
	var tex: ImageTexture = terrain.scorch_texture()
	if tex == _scorch_seen:
		return
	_scorch_seen = tex
	_grass_material.set_shader_parameter("scorch_map", tex)
	_grass_material.set_shader_parameter("use_scorch", tex != null)


# --- Building footprints -------------------------------------------------------------

func _poll_blocked(delta: float) -> void:
	if building_manager == null:
		return
	_block_timer -= delta
	if _block_timer > 0.0:
		return
	_block_timer = BLOCK_POLL_INTERVAL
	var signature: int = 0
	for b: Building in building_manager.buildings:
		if is_instance_valid(b):
			signature = hash([signature, b.get_instance_id(), b.cell, b.footprint])
	if signature == _block_signature:
		return
	_block_signature = signature
	_blocked.fill(0)
	for b: Building in building_manager.buildings:
		if not is_instance_valid(b):
			continue
		var rect: Rect2i = b.footprint_rect()
		for z in range(maxi(rect.position.y, 0), mini(rect.end.y, data.size)):
			for x in range(maxi(rect.position.x, 0), mini(rect.end.x, data.size)):
				_blocked[z * data.size + x] = 255
	_block_texture.update(Image.create_from_data(
		data.size, data.size, false, Image.FORMAT_R8, _blocked))
	_stones_dirty_in = 0.0


# --- Stones -----------------------------------------------------------------------

## The map's stones, fixed for the match: [variant, x, z, scale, yaw, tilt_x, tilt_z].
## Sites are drawn by hash over the whole grid and kept by ground type; a site
## carries a larger stone and up to two small ones beside it.
static func stone_list(td: TerrainData, p_seed: int) -> Array[Array]:
	var out: Array[Array] = []
	var sites: int = int(float(td.size * td.size) * STONE_SITE_DENSITY)
	for i in range(sites):
		var x: int = int(hash01(i, 1, p_seed + 300) * float(td.size))
		var z: int = int(hash01(i, 2, p_seed + 301) * float(td.size))
		var cell: Vector2i = Vector2i(x, z)
		if not td.in_disc(cell):
			continue
		var h: float = td.cell_height(cell)
		if h <= TerrainData.SEA_LEVEL + 0.1:
			continue
		var accept: float = STONE_ACCEPT_GRASS
		if not td.is_walkable(cell):
			accept = STONE_ACCEPT_STEEP
		elif h >= TerrainData.GRASS_MAX - 1.0:
			accept = STONE_ACCEPT_ROCK
		elif h < TerrainData.GRASS_MIN:
			accept = STONE_ACCEPT_SAND
		if hash01(i, 3, p_seed + 302) > accept:
			continue
		var count: int = 1 + int(hash01(i, 4, p_seed + 303) * 2.99)
		var cx: float = (float(x) + hash01(i, 5, p_seed + 304)) * TerrainData.CELL_SIZE
		var cz: float = (float(z) + hash01(i, 6, p_seed + 305)) * TerrainData.CELL_SIZE
		for k in range(count):
			var salt: int = p_seed + 320 + k * 16
			var sx: float = cx
			var sz: float = cz
			var size: float = lerpf(STONE_SCALE_MIN, STONE_SCALE_MAX,
				pow(hash01(i, 7, salt), 1.6))
			if k > 0:
				# The companions are small and lie right beside the first stone.
				var a: float = hash01(i, 8, salt) * TAU
				var d: float = lerpf(0.35, 0.75, hash01(i, 9, salt))
				sx += cos(a) * d
				sz += sin(a) * d
				size = lerpf(STONE_SCALE_MIN * 0.7, STONE_SCALE_MIN * 1.3, hash01(i, 10, salt))
			out.append([int(hash01(i, 11, salt) * 2.99), sx, sz, size,
				hash01(i, 12, salt) * TAU,
				(hash01(i, 13, salt) - 0.5) * 0.3, (hash01(i, 14, salt) - 0.5) * 0.3])
	return out


## Three MultiMeshes from the meshes `<prefix>_1` .. `<prefix>_3` of `model`; none when
## the model is not imported (the map then simply has none of them).
func _create_mesh_nodes(model: String, prefix: String, node_name: String) -> Array[MultiMeshInstance3D]:
	var out: Array[MultiMeshInstance3D] = []
	var scene: Node3D = AssetLibrary.instantiate_model(model)
	if scene == null:
		return out
	var meshes: Array[Mesh] = []
	for i in range(3):
		var mi: MeshInstance3D = scene.find_child("%s_%d" % [prefix, i + 1], true, false) as MeshInstance3D
		if mi != null and mi.mesh != null:
			meshes.append(mi.mesh)
	scene.free()
	if meshes.size() < 3:
		return out
	for i in range(3):
		var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
		node.name = "%s_%d" % [node_name, i + 1]
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[i]
		node.multimesh = mm
		add_child(node)
		out.append(node)
	return out


## Sets every stone down on the ground as it is now. Stones under water or under
## a building are left out.
func _place_stones() -> void:
	_place_set(_stones, _stone_nodes)
	_place_set(_ferns, _fern_nodes)
	_place_set(_mushrooms, _mushroom_nodes)


func _place_set(list: Array[Array], nodes: Array[MultiMeshInstance3D]) -> void:
	if nodes.is_empty():
		return
	var per_variant: Array[Array] = [[], [], []]
	for s: Array in list:
		if _is_cleared(float(s[1]), float(s[2])):
			continue
		var transform: Variant = stone_transform(data, s, _blocked)
		if transform != null:
			per_variant[int(s[0])].append(transform)
	for i in range(3):
		var mm: MultiMesh = nodes[i].multimesh
		var items: Array = per_variant[i]
		mm.instance_count = items.size()
		for k in range(items.size()):
			mm.set_instance_transform(k, items[k])


## Keeps stones and ferns out of the disc of `radius` metres around `pos` (a prop
## stands there). Called by DecorProp through the group "ground_decor".
func clear_around(pos: Vector3, radius: float) -> void:
	_clear.append([pos.x, pos.z, radius])
	_stones_dirty_in = 0.0


func _is_cleared(x: float, z: float) -> bool:
	for c: Array in _clear:
		var dx: float = x - float(c[0])
		var dz: float = z - float(c[1])
		if dx * dx + dz * dz < float(c[2]) * float(c[2]):
			return true
	return false


# --- Ferns ------------------------------------------------------------------------

## The map's ferns, fixed for the match, in the stone layout. Sites are drawn by hash;
## a site is kept in the grass band (not on sand, not on bare rock) where the patch
## noise is high, and carries one to four ferns around it. `density` = sites per cell.
static func fern_list(td: TerrainData, p_seed: int, density: float) -> Array[Array]:
	var out: Array[Array] = []
	if density <= 0.0:
		return out
	var sites: int = int(float(td.size * td.size) * density)
	for i in range(sites):
		var x: int = int(hash01(i, 1, p_seed + 500) * float(td.size))
		var z: int = int(hash01(i, 2, p_seed + 501) * float(td.size))
		var cell: Vector2i = Vector2i(x, z)
		if not td.in_disc(cell):
			continue
		var h: float = td.cell_height(cell)
		if h < GRASS_MIN_HEIGHT or h >= TerrainData.GRASS_MAX - 1.0:
			continue
		var patch: float = value_noise(float(x) / FERN_PATCH_WAVELENGTH,
			float(z) / FERN_PATCH_WAVELENGTH, p_seed + 502)
		if patch < FERN_PATCH_THRESHOLD:
			continue
		var count: int = 1 + int(hash01(i, 4, p_seed + 503) * 3.99)
		var cx: float = (float(x) + hash01(i, 5, p_seed + 504)) * TerrainData.CELL_SIZE
		var cz: float = (float(z) + hash01(i, 6, p_seed + 505)) * TerrainData.CELL_SIZE
		for k in range(count):
			var salt: int = p_seed + 520 + k * 16
			var fx: float = cx
			var fz: float = cz
			if k > 0:
				var a: float = hash01(i, 8, salt) * TAU
				var dist: float = lerpf(0.5, 1.2, hash01(i, 9, salt))
				fx += cos(a) * dist
				fz += sin(a) * dist
			# Mostly the middle fern, a few small and large ones.
			var v: float = hash01(i, 11, salt)
			var variant: int = 0 if v < 0.3 else (1 if v < 0.75 else 2)
			out.append([variant, fx, fz,
				lerpf(FERN_SCALE_MIN, FERN_SCALE_MAX, hash01(i, 7, salt)),
				hash01(i, 12, salt) * TAU,
				(hash01(i, 13, salt) - 0.5) * 0.16, (hash01(i, 14, salt) - 0.5) * 0.16])
	return out


# --- Mushrooms --------------------------------------------------------------------

## The map's mushrooms, laid out like the ferns: hashed sites in the grass band where
## their own patch noise is high, one to three groups per site. Brown boletes are the
## most common, then the honey fungus, fly agarics the rarest. With `zones` (a skirmish
## map) they keep to that map's sections and stand as single groups, now and then two:
## fewer is more (user request 2026-12-22).
static func mushroom_list(td: TerrainData, p_seed: int, density: float,
		zones: String = "") -> Array[Array]:
	var out: Array[Array] = []
	if density <= 0.0:
		return out
	var sites: int = int(float(td.size * td.size) * density)
	for i in range(sites):
		var x: int = int(hash01(i, 1, p_seed + 600) * float(td.size))
		var z: int = int(hash01(i, 2, p_seed + 601) * float(td.size))
		var cell: Vector2i = Vector2i(x, z)
		if not td.in_disc(cell):
			continue
		var h: float = td.cell_height(cell)
		if h < GRASS_MIN_HEIGHT or h >= TerrainData.GRASS_MAX - 1.0:
			continue
		var patch: float = value_noise(float(x) / MUSHROOM_PATCH_WAVELENGTH,
			float(z) / MUSHROOM_PATCH_WAVELENGTH, p_seed + 602)
		if patch < MUSHROOM_PATCH_THRESHOLD:
			continue
		var count: int = 1 + int(hash01(i, 4, p_seed + 603) * 2.99)
		if zones != "":
			if hash01(i, 15, p_seed + 607) >= MapFlora.share(zones, MapFlora.MUSHROOM, td, cell, p_seed):
				continue
			count = 2 if hash01(i, 4, p_seed + 603) < 0.2 else 1
		var cx: float = (float(x) + hash01(i, 5, p_seed + 604)) * TerrainData.CELL_SIZE
		var cz: float = (float(z) + hash01(i, 6, p_seed + 605)) * TerrainData.CELL_SIZE
		var v: float = hash01(i, 11, p_seed + 606)
		var variant: int = 0 if v < 0.45 else (2 if v < 0.75 else 1)
		for k in range(count):
			var salt: int = p_seed + 620 + k * 16
			var fx: float = cx
			var fz: float = cz
			if k > 0:
				var a: float = hash01(i, 8, salt) * TAU
				var dist: float = lerpf(0.4, 0.9, hash01(i, 9, salt))
				fx += cos(a) * dist
				fz += sin(a) * dist
			out.append([variant, fx, fz,
				lerpf(MUSHROOM_SCALE_MIN, MUSHROOM_SCALE_MAX, hash01(i, 7, salt)),
				hash01(i, 12, salt) * TAU,
				(hash01(i, 13, salt) - 0.5) * 0.12, (hash01(i, 14, salt) - 0.5) * 0.12])
	return out


## Where the stone lies now, or null when it is under water, off the disc or under
## a building footprint (`blocked` may be empty: nothing is blocked then).
static func stone_transform(td: TerrainData, s: Array, blocked: PackedByteArray) -> Variant:
	var x: float = float(s[1])
	var z: float = float(s[2])
	var cell: Vector2i = Vector2i(int(floor(x / TerrainData.CELL_SIZE)),
		int(floor(z / TerrainData.CELL_SIZE)))
	if not td.in_disc(cell):
		return null
	if not blocked.is_empty() and blocked[cell.y * td.size + cell.x] != 0:
		return null
	var y: float = td.get_height(x, z)
	if y <= TerrainData.SEA_LEVEL + 0.05:
		return null
	var size: float = float(s[3])
	var basis: Basis = Basis.from_euler(Vector3(float(s[5]), float(s[4]), float(s[6]))) \
		.scaled(Vector3.ONE * size)
	return Transform3D(basis, Vector3(x, y, z))


## Number of grass chunks and stones on screen right now (diagnosis).
func stats() -> Dictionary:
	var tufts: int = 0
	for node: MultiMeshInstance3D in _chunks.values():
		tufts += node.multimesh.instance_count
	var stones: int = 0
	for node: MultiMeshInstance3D in _stone_nodes:
		stones += node.multimesh.instance_count
	var ferns: int = 0
	for node: MultiMeshInstance3D in _fern_nodes:
		ferns += node.multimesh.instance_count
	var mushrooms: int = 0
	for node: MultiMeshInstance3D in _mushroom_nodes:
		mushrooms += node.multimesh.instance_count
	return {"chunks": _chunks.size(), "tufts": tufts, "stones": stones, "ferns": ferns,
		"mushrooms": mushrooms}
