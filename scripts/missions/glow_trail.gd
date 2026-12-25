class_name GlowTrail extends MultiMeshInstance3D

## A glowing trail on the ground along a route (campaign I.6, the deer's magic trail): soft
## lights every STEP metres, a wave of brightness running on ahead. Only the stretch set by
## show_between() is lit. Look only; hashed, no dice.

const SHADER: Shader = preload("res://shaders/glow_trail.gdshader")
const STEP: float = 0.55
const SIDE: float = 0.28       ## how far the lights lie beside the line
const LIFT: float = 0.07
const EASE_RATE: float = 6.0   ## how fast the lit stretch follows (1/s)

var _from: float = 0.0
var _to: float = 0.0
var _material: ShaderMaterial = null


static func create(route: PackedVector3Array, td: TerrainData) -> GlowTrail:
	var length: float = 0.0
	for i in range(1, route.size()):
		length += MissionDirector.flat_distance(route[i - 1], route[i])
	var look: GlowTrail = GlowTrail.new()
	look.name = "GlowTrail"
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE
	mm.mesh = plane
	mm.instance_count = int(length / STEP) + 1
	var leg: int = 1
	var before: float = 0.0
	for i in range(mm.instance_count):
		var d: float = float(i) * STEP
		while leg < route.size() - 1 and before + MissionDirector.flat_distance(route[leg - 1], route[leg]) < d:
			before += MissionDirector.flat_distance(route[leg - 1], route[leg])
			leg += 1
		var a: Vector3 = route[leg - 1]
		var b: Vector3 = route[leg]
		var dir: Vector3 = ((b - a) * Vector3(1, 0, 1)).normalized()
		var p: Vector3 = a + dir * (d - before)
		# Left, right like hoof prints, and a little out of step.
		p += dir.cross(Vector3.UP) * SIDE * (1.0 if i % 2 == 0 else -1.0) * (0.5 + _hash(i, 1.0))
		p.y = td.get_height(p.x, p.z) + LIFT
		var dx: float = td.get_height(p.x + 0.4, p.z) - td.get_height(p.x - 0.4, p.z)
		var dz: float = td.get_height(p.x, p.z + 0.4) - td.get_height(p.x, p.z - 0.4)
		var up: Vector3 = Vector3(-dx, 0.8, -dz).normalized()
		var side: Vector3 = up.cross(Vector3.BACK).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(side, up, side.cross(up)), p))
		mm.set_instance_custom_data(i, Color(d, _hash(i, 2.0), _hash(i, 3.0), 0.0))
	look.multimesh = mm
	look._material = ShaderMaterial.new()
	look._material.shader = SHADER
	look.material_override = look._material
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return look


## Lights the stretch from `from` to `to` metres; with `delta` it glides there.
func show_between(from: float, to: float, delta: float = -1.0) -> void:
	var share: float = 1.0 if delta < 0.0 else 1.0 - exp(-EASE_RATE * delta)
	_from = lerpf(_from, from, share)
	_to = lerpf(_to, to, share)
	_material.set_shader_parameter("lit_from", _from)
	_material.set_shader_parameter("lit_to", _to)


## Other colours than the deer's.
func tint(near: Color, far: Color) -> void:
	_material.set_shader_parameter("color_near", near)
	_material.set_shader_parameter("color_far", far)


static func _hash(i: int, salt: float) -> float:
	return fposmod(sin(float(i) * 12.9898 + salt * 78.233) * 43758.5453, 1.0)
