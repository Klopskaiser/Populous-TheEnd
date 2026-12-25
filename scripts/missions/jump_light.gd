class_name JumpLight extends Node3D

## The light in which the werewolf jumps (campaign I.6): a column that grows with the power she
## has gathered at the totem. Look only.

const SHADER: Shader = preload("res://shaders/jump_light.gdshader")
const HEIGHT: float = 22.0
const RADIUS: float = 1.7
const COLOR: Color = Color(0.45, 0.78, 1.0)

## 0 = out, 1 = ready for the long jump.
var power: float = 0.0:
	set(value):
		power = clampf(value, 0.0, 1.0)
		visible = power > 0.0
## The light flickers and tears (the stones pull at it).
var torn: bool = false

var _columns: Array[MeshInstance3D] = []
var _light: OmniLight3D = null
var _clock: float = 0.0


static func create(at: Vector3) -> JumpLight:
	var out: JumpLight = JumpLight.new()
	out.name = "JumpLight"
	out.position = at
	for i in range(2):
		var mesh: CylinderMesh = CylinderMesh.new()
		mesh.top_radius = RADIUS * (1.0 - 0.6 * float(i))
		mesh.bottom_radius = mesh.top_radius
		mesh.height = 1.0
		mesh.radial_segments = 20
		mesh.cap_top = false
		mesh.cap_bottom = false
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("color", COLOR)
		var node: MeshInstance3D = MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.add_child(node)
		out._columns.append(node)
	out._light = OmniLight3D.new()
	out._light.light_color = COLOR
	out._light.position = Vector3(0.0, 2.0, 0.0)
	out._light.omni_range = 14.0
	out.add_child(out._light)
	out.power = 0.0
	return out


func _process(delta: float) -> void:
	_clock += delta
	var beat: float = 0.88 + 0.12 * sin(_clock * 3.1)
	if torn:
		beat = maxf(0.0, sin(_clock * 23.0) * sin(_clock * 7.7 + 1.0))
	for i in range(_columns.size()):
		var tall: float = HEIGHT * lerpf(0.12, 1.0, power)
		_columns[i].scale = Vector3(1.0, tall, 1.0)
		_columns[i].position.y = tall * 0.5
		(_columns[i].material_override as ShaderMaterial).set_shader_parameter("strength",
			lerpf(0.35, 0.8, power) * beat * (1.0 + 0.6 * float(i)))
	_light.light_energy = lerpf(0.6, 3.2, power) * beat
