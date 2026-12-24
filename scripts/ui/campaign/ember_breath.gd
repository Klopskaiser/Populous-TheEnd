class_name EmberBreath extends BoneAttachment3D

## The small flame the dragon maid coughs up in the campaign menu (user spec 2026-12-24), with the
## smoke after it. Hangs on her head and follows the time of her clip, so it needs no state: every
## puff has a fixed moment of birth. The fire is one quad with ember_jet.gdshader.

const CLIP: String = "ember"
## Fire leaves the mouth in this part of the clip (GLUT in tools/einheiten/drache_menue.py).
const FIRE_FROM: float = 1.75
const FIRE_TO: float = 2.70
const FLAME_REACH: float = 0.42
const FLAME_WIDTH: float = 0.24
const PUFFS: int = 14
const PUFF_FROM: float = 1.95
const PUFF_TO: float = 3.05
const PUFF_LIFE: float = 1.5
const PUFF_SIZE: Vector2 = Vector2(0.05, 0.22)
## Seen from the head bone: the opening of the mouth and where it points.
const MOUTH: Vector3 = Vector3(0.0, -0.045, 0.145)
const AIM: Vector3 = Vector3(0.0, -0.12, 1.0)

var player: AnimationPlayer = null
var _fire: MeshInstance3D = null
var _smoke: MultiMesh = null
var _light: OmniLight3D = null


func _init() -> void:
	bone_name = "head"
	_fire = _jet()
	_smoke = _cloud(_smoke_material(), PUFFS)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.18)
	_light.omni_range = 1.1
	_light.position = MOUTH + Vector3(0.0, 0.0, 0.14)
	_light.visible = false
	add_child(_light)


func _process(_delta: float) -> void:
	var at: float = -1.0
	if player != null and player.assigned_animation == CLIP:
		at = player.current_animation_position
	show_at(at)


## The picture `at` seconds into the clip; negative = nothing.
func show_at(at: float) -> void:
	var dir: Vector3 = AIM.normalized()
	# Up in the world, in the turned frame of the head: fire and smoke rise.
	var up: Vector3 = Vector3.UP
	if is_inside_tree():
		up = (global_basis.inverse() * Vector3.UP).normalized()
	var fire: ShaderMaterial = (_fire.mesh as QuadMesh).material
	_fire.visible = at > FIRE_FROM and at < FIRE_TO
	fire.set_shader_parameter(&"age", at - FIRE_FROM)
	fire.set_shader_parameter(&"front", smoothstep(FIRE_FROM - 0.05, FIRE_FROM + 0.22, at))
	fire.set_shader_parameter(&"back", 1.3 * smoothstep(FIRE_TO - 0.22, FIRE_TO, at))
	var heat: float = smoothstep(FIRE_FROM, FIRE_FROM + 0.12, at) * (1.0 - smoothstep(FIRE_TO - 0.2, FIRE_TO, at))
	_light.visible = heat > 0.0
	_light.light_energy = heat * (1.5 + 0.35 * sin(at * 41.0))
	var n: int = 0
	for i in range(PUFFS):
		var born: float = lerpf(PUFF_FROM, PUFF_TO, float(i) / (PUFFS - 1))
		var age: float = (at - born) / PUFF_LIFE
		if at < 0.0 or age <= 0.0 or age >= 1.0:
			continue
		var seed: float = fposmod(i * 0.618034 + 0.3, 1.0)
		# While she breathes fire the smoke leaves its tip, afterwards the mouth.
		var from: float = FLAME_REACH * 0.7 * (1.0 - smoothstep(FIRE_TO - 0.3, FIRE_TO, born))
		var pos: Vector3 = MOUTH + dir * (from + 0.12 * sqrt(age)) + up * (0.40 * age) + Vector3(sin(seed * TAU + age * 3.0) * 0.06 * age, 0.0, 0.0)
		_smoke.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * lerpf(PUFF_SIZE.x, PUFF_SIZE.y, age)), pos))
		var fade: float = smoothstep(0.0, 0.15, age) * (1.0 - smoothstep(0.35, 1.0, age))
		_smoke.set_instance_color(n, Color(0.36, 0.37, 0.42, 0.42 * fade))
		n += 1
	_smoke.visible_instance_count = n


## One tongue of fire from the mouth along AIM; the shader turns it to the camera.
func _jet() -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.center_offset = Vector3(0.5, 0.0, 0.0)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://shaders/ember_jet.gdshader") as Shader
	quad.material = mat
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = quad
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var along: Vector3 = AIM.normalized()
	var side: Vector3 = Vector3.UP.cross(along).normalized()
	inst.transform = Transform3D(Basis(along * FLAME_REACH, along.cross(side) * FLAME_WIDTH, side * FLAME_WIDTH), MOUTH)
	inst.visible = false
	add_child(inst)
	return inst


func _cloud(material: Material, count: int) -> MultiMesh:
	var quad: QuadMesh = QuadMesh.new()
	quad.material = material
	var cloud: MultiMesh = MultiMesh.new()
	cloud.transform_format = MultiMesh.TRANSFORM_3D
	cloud.use_colors = true
	cloud.mesh = quad
	cloud.instance_count = count
	cloud.visible_instance_count = 0
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.multimesh = cloud
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The puffs move, the box of the empty cloud does not.
	inst.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	add_child(inst)
	return cloud


static func _smoke_material() -> StandardMaterial3D:
	var fall: Gradient = Gradient.new()
	fall.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	fall.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var dot: GradientTexture2D = GradientTexture2D.new()
	dot.gradient = fall
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = dot
	return mat
