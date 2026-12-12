class_name GrowthZoneLook extends Node3D

## Green motes over a growth zone of the spell "Baumwachstum" (user spec
## 2026-12-12: small green specks that appear, float up and burn out inside the
## circle). Drawn as one MultiMesh per zone with shaders/growth_motes.gdshader:
## each instance sits on the ground at a hashed spot in the circle (terrain height
## sampled once when the look is built), the rise and the fade run in the shader.
## No randf() anywhere: the layout is hashed, so the seeded RNG stream of the
## simulation is untouched (TornadoVisual rule). The TreeManager builds the looks
## with the zone ring and sets the opacity for the fade in and out.

const SHADER: Shader = preload("res://shaders/growth_motes.gdshader")

## Motes per zone (the 4-m circle: about one per 1.4 m²).
const MOTE_COUNT: int = 36
## Share of the zone radius the motes start in (they drift a little beyond).
const SPREAD: float = 0.92
## Start height above the ground (m).
const LIFT: float = 0.15
## Seconds to build up after the cast and to dissolve before the end.
const FADE_IN: float = 1.0
const FADE_OUT: float = 2.0

var _material: ShaderMaterial = null


## A look for a zone at `centre` (world x/z) with `radius`, its motes on `td`.
static func create(centre: Vector2, radius: float, td: TerrainData) -> GrowthZoneLook:
	var look: GrowthZoneLook = GrowthZoneLook.new()
	look.name = "GrowthZoneLook"
	var base_y: float = td.get_height(centre.x, centre.y) if td != null else 0.0
	look.position = Vector3(centre.x, base_y, centre.y)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	mm.mesh = quad
	mm.instance_count = MOTE_COUNT
	var salt: float = fposmod(centre.x * 0.37 + centre.y * 0.61, 97.0)
	var top: float = 0.0
	var bottom: float = 0.0
	for i in range(MOTE_COUNT):
		# Even spread over the disc: radius from the square root of a hash.
		var r: float = radius * SPREAD * sqrt(_hash(i, salt + 1.0))
		var ang: float = TAU * _hash(i, salt + 2.0)
		var x: float = cos(ang) * r
		var z: float = sin(ang) * r
		var y: float = (td.get_height(centre.x + x, centre.y + z) if td != null else base_y) \
			- base_y + LIFT
		top = maxf(top, y)
		bottom = minf(bottom, y)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x, y, z)))
		mm.set_instance_custom_data(i, Color(_hash(i, salt + 3.0), _hash(i, salt + 4.0),
			_hash(i, salt + 5.0), _hash(i, salt + 6.0)))
	look._material = ShaderMaterial.new()
	look._material.shader = SHADER
	look._material.set_shader_parameter("phase", salt)
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = look._material
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The rise happens in the shader: the bounds cover the whole column.
	var reach: float = radius + 1.0
	inst.custom_aabb = AABB(Vector3(-reach, bottom - 0.5, -reach),
		Vector3(reach * 2.0, top - bottom + 3.5, reach * 2.0))
	look.add_child(inst)
	return look


## Opacity for a zone `age` seconds old with `time_left` seconds to go.
static func fade(age: float, time_left: float) -> float:
	return clampf(age / FADE_IN, 0.0, 1.0) * clampf(time_left / FADE_OUT, 0.0, 1.0)


func set_opacity(value: float) -> void:
	if _material != null:
		_material.set_shader_parameter("opacity", value)


## Stateless 0..1 hash (no randf(), see class doc).
static func _hash(i: int, salt: float) -> float:
	return fposmod(sin(float(i) * 12.9898 + salt * 78.233) * 43758.5453, 1.0)
