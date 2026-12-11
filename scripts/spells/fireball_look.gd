class_name FireballLook extends Node3D

## The look of a thrown fireball (user spec 2026-12-10: "ein verbessertes
## Projektil, vielleicht mit Shadern, aber nicht zu teuer — er kommt durch die
## Feuerkrieger oft vor"): a comet from shaders/fireball.gdshader — white-hot head,
## licking flame tail — instead of the flat orange sphere.
##
## Cost, per ball: one six-vertex strip, no light, no particles. Mesh and material
## are shared by ALL balls (static), so the renderer batches them; only the flicker
## seed is per instance. The owner calls step() once per simulation tick; between
## two ticks this node glides from the last position to the new one (the
## simulation runs at 30 Hz, and a 12-m/s ball visibly hopped 40 cm per tick).
##
## A child of the projectile, but `top_level`: it places itself. Other meshes may
## ride along as children (the firestorm's catapult stone, see FireballBolt).

## Tail length in head radii (the strip's far end; the flame fades before it).
const TAIL: float = 4.6

static var _mesh: ArrayMesh = null
static var _material: ShaderMaterial = null

var _comet: MeshInstance3D = null
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _placed: bool = false


## A look with a head of `radius` metres. Add it as a child of the projectile.
static func create(radius: float) -> FireballLook:
	var look: FireballLook = FireballLook.new()
	look.top_level = true
	var comet: MeshInstance3D = MeshInstance3D.new()
	comet.mesh = _comet_mesh()
	comet.material_override = _comet_material()
	# No real shadow (phase 8 rule): fire casts none.
	comet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	comet.scale = Vector3.ONE * radius
	# The flicker seed from the instance id — no draw on the global RNG (the
	# render path must not disturb the simulation's random stream).
	comet.set_instance_shader_parameter(&"seed",
		float(look.get_instance_id() % 4096) / 4096.0)
	look.add_child(comet)
	look._comet = comet
	return look


## The projectile moved to `now` (world position) in this simulation tick.
func step(now: Vector3) -> void:
	if not _placed:
		_placed = true
		_from = now
		_to = now
		if is_inside_tree():
			global_position = now
		return
	_from = _to
	_to = now
	var dir: Vector3 = _to - _from
	if dir.length_squared() > 0.000001:
		# Local +Z points down the tail, i.e. against the flight direction.
		var back: Vector3 = -dir.normalized()
		var side: Vector3 = Vector3.UP.cross(back)
		if side.length_squared() < 0.0001:
			side = Vector3.RIGHT   # flying straight up or down
		side = side.normalized()
		global_basis = Basis(side, back.cross(side), back)


func _ready() -> void:
	var parent: Node3D = get_parent() as Node3D
	if parent != null and not _placed:
		step(parent.global_position)


func _process(_delta: float) -> void:
	global_position = _from.lerp(_to, Engine.get_physics_interpolation_fraction())


static func _comet_material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/fireball.gdshader")
	return _material


## Two quads in a row: the head square (z -1..0) and the tail (z 0..TAIL), x -1..1.
## UV.x repeats x, UV.y runs -1 (front) .. 0 (centre) .. 1 (tail end). The shader
## turns it to the camera, so the positions here only carry those two coordinates.
static func _comet_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	for row in [[-1.0, -1.0], [0.0, 0.0], [TAIL, 1.0]]:
		for x in [-1.0, 1.0]:
			verts.append(Vector3(x, 0.0, row[0]))
			uvs.append(Vector2(x, row[1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 1, 3, 2, 2, 3, 4, 3, 5, 4])
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# The shader moves every vertex: the bounds must cover the comet at any turn
	# (in head radii; the node's scale is applied on top).
	_mesh.custom_aabb = AABB(Vector3(-TAIL, -TAIL, -TAIL), Vector3.ONE * TAIL * 2.0)
	return _mesh
