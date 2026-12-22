class_name ImpactBurst extends MeshInstance3D

## The strike of a siege projectile (user request 2026-12-22, "etwas mehr Wums"): the
## stone shatters into tumbling chunks, sparks fly, dust rolls outwards, a short flash.
## Used by the catapult's stone and the volcano's bombs, the firestorm's stones and the
## steam tank's iron ball (SiegeShot, FireballBolt), next to whatever else the impact does.
##
## Look only: spawned with a screen alone, never on the UnitManager's projectile list, no
## draw on the global RNG. Cost per impact: one draw call of about 160 triangles and one
## float per frame; mesh and material are shared by all bursts and everything moves in the
## shader (shaders/impact_burst.gdshader). No light, no particle node. MAX_ALIVE caps the
## number at once: the oldest makes room.

enum Style {STONE, IRON, WATER}

## Seconds until the last chunk is gone (LIFE in the shader).
const LIFE: float = 1.5
const MAX_ALIVE: int = 40
const DUST: int = 7
const CHUNKS: int = 9
const SPARKS: int = 26
## How far apart the ground is sampled for its slope (metres to each side).
const SLOPE_STEP: float = 0.8

static var _mesh: ArrayMesh = null
static var _material: ShaderMaterial = null
static var _alive: Array[ImpactBurst] = []

var _age: float = 0.0


## Lets a burst off at `at` (world) beside `host` in the scene tree. `above_ground`: how
## far the struck point lies over the ground (a wall, an airship); the pieces fall that
## far. Under water the burst becomes a splash on the surface. Returns null without a
## screen, outside the tree or off the disc.
static func spawn(host: Node, at: Vector3, style: Style, power: float,
		terrain: TerrainData, above_ground: float = 0.0) -> ImpactBurst:
	if host == null or not host.is_inside_tree() or host.get_parent() == null \
			or DisplayServer.get_name() == "headless":
		return null
	return create(host.get_parent(), at, style, power, terrain, above_ground)


## Builds the burst under `parent` (spawn without its guards, for diagnosis and tests).
static func create(parent: Node, at: Vector3, style: Style, power: float,
		terrain: TerrainData, above_ground: float = 0.0) -> ImpactBurst:
	var slope: Vector2 = Vector2.ZERO
	var pos: Vector3 = at
	if terrain != null:
		if not terrain.has_ground(at.x, at.z):
			return null
		if at.y - above_ground < TerrainData.SEA_LEVEL - 0.05:
			style = Style.WATER
			pos.y = TerrainData.SEA_LEVEL + 0.05
			above_ground = 0.0
		elif above_ground < 0.5:
			slope = ground_slope(terrain, at)
	while _alive.size() >= MAX_ALIVE:
		var oldest: ImpactBurst = _alive.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var burst: ImpactBurst = ImpactBurst.new()
	burst.mesh = _burst_mesh()
	burst.material_override = _burst_material()
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.top_level = true
	burst.position = pos
	burst.scale = Vector3.ONE * power
	burst.extra_cull_margin = above_ground
	burst.set_instance_shader_parameter(&"age", 0.0)
	# From the place, not from randf(): the look must not disturb the simulation's dice.
	burst.set_instance_shader_parameter(&"seed",
		GroundDecor.hash01(int(at.x * 16.0), int(at.z * 16.0), 2212))
	burst.set_instance_shader_parameter(&"style", float(style))
	burst.set_instance_shader_parameter(&"drop", above_ground / maxf(power, 0.01))
	burst.set_instance_shader_parameter(&"slope", slope)
	# Fog of war: shows only in the player's sight, like every projectile.
	burst.add_to_group(FogOfWar.FX_GROUP)
	_alive.append(burst)
	parent.add_child(burst)
	return burst


## Rise of the ground per metre along x and z at `at`, gentle enough for the burst to lie
## on it (a cliff edge would tear it apart).
static func ground_slope(terrain: TerrainData, at: Vector3) -> Vector2:
	var dx: float = terrain.get_height(at.x + SLOPE_STEP, at.z) \
		- terrain.get_height(at.x - SLOPE_STEP, at.z)
	var dz: float = terrain.get_height(at.x, at.z + SLOPE_STEP) \
		- terrain.get_height(at.x, at.z - SLOPE_STEP)
	return (Vector2(dx, dz) / (2.0 * SLOPE_STEP)).limit_length(0.9)


## Where a shot from `from` at `target` visibly strikes a building standing on `rect`
## (cells): on the wall facing the shooter, `height` above the ground. The target point
## itself is the middle of the building, where nobody would see the burst.
static func wall_point(from: Vector3, target: Vector3, rect: Rect2i, height: float) -> Vector3:
	var lo: Vector2 = Vector2(rect.position) * TerrainData.CELL_SIZE
	var hi: Vector2 = Vector2(rect.end) * TerrainData.CELL_SIZE
	var p: Vector2 = Vector2(target.x, target.z)
	var dir: Vector2 = Vector2(from.x, from.z) - p
	if dir.length_squared() < 0.0001 or p.x <= lo.x or p.x >= hi.x or p.y <= lo.y or p.y >= hi.y:
		return target + Vector3(0.0, height, 0.0)
	dir = dir.normalized()
	var way: float = INF
	if absf(dir.x) > 0.0001:
		way = minf(way, ((hi.x if dir.x > 0.0 else lo.x) - p.x) / dir.x)
	if absf(dir.y) > 0.0001:
		way = minf(way, ((hi.y if dir.y > 0.0 else lo.y) - p.y) / dir.y)
	p += dir * way
	return Vector3(p.x, target.y + height, p.y)


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
		return
	set_instance_shader_parameter(&"age", _age)


func _exit_tree() -> void:
	_alive.erase(self)


static func alive_count() -> int:
	return _alive.size()


static func _burst_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/impact_burst.gdshader")
		_material.render_priority = 1   # over the lava puddle of the same impact
	return _material


## All pieces in one mesh, in drawing order: dust, chunks, sparks, flash.
static func _burst_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var uv2s: PackedVector2Array = PackedVector2Array()
	var quad: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1),
		Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var add_quads: Callable = func(count: int, kind: float) -> void:
		for i in range(count):
			for c: Vector2 in quad:
				verts.append(Vector3.ZERO)
				normals.append(Vector3.UP)
				uvs.append(c)
				uv2s.append(Vector2(float(i) / float(count), kind))
	add_quads.call(DUST, 0.0)
	# A chunk: a lopsided octahedron with flat faces.
	var tips: Array[Vector3] = [Vector3(1.0, 0.1, 0.0), Vector3(0.15, 0.0, 0.9),
		Vector3(-0.8, -0.1, 0.1), Vector3(-0.1, 0.1, -1.0)]
	var top: Vector3 = Vector3(0.1, 0.9, 0.05)
	var bottom: Vector3 = Vector3(-0.1, -0.75, 0.0)
	for i in range(CHUNKS):
		for k in range(4):
			var a: Vector3 = tips[k]
			var b: Vector3 = tips[(k + 1) % 4]
			for tri: Array in [[a, b, top], [b, a, bottom]]:
				var n: Vector3 = ((tri[1] - tri[0]) as Vector3).cross(tri[2] - tri[0]).normalized()
				if n.dot(tri[0] + tri[1] + tri[2]) < 0.0:
					n = -n
				for p: Vector3 in tri:
					verts.append(p)
					normals.append(n)
					uvs.append(Vector2.ZERO)
					uv2s.append(Vector2(float(i) / float(CHUNKS), 1.0))
	add_quads.call(SPARKS, 2.0)
	add_quads.call(1, 3.0)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# The shader moves every vertex; the box covers the whole flight.
	_mesh.custom_aabb = AABB(Vector3(-6.0, -2.0, -6.0), Vector3(12.0, 8.0, 12.0))
	return _mesh
