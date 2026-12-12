class_name SwarmLook extends Node3D

## What a SwarmCloud looks like (user spec 2026-12-11: "keine reine Debugansicht mehr",
## replaces the seven dark spheres): a buzzing cloud of insects around a dark core, with
## a flickering shadow on the ground that marks the sting radius.
##
## Three draw calls per swarm, nothing ticked per frame but the glide:
##   haze    - a MultiMesh of a few large faint puffs, the mass of the swarm from afar
##   insects - a MultiMesh of small flapping insects on Lissajous loops
##   shadow  - a flat soft patch on the ground, the size of the sting radius
## All motion lives in shaders/swarm_*.gdshader. Meshes are shared by every swarm;
## only the materials are per swarm (opacity for the fade, trail for the streaming).
##
## A child of the cloud, but `top_level`: like FireballLook it glides between two
## simulation ticks (30 Hz) instead of hopping. No randf() anywhere: the layout is
## hashed, so the seeded test RNG stream is untouched (TornadoVisual rule).

const INSECT_SHADER: Shader = preload("res://shaders/swarm_insects.gdshader")
const HAZE_SHADER: Shader = preload("res://shaders/swarm_haze.gdshader")
const SHADOW_SHADER: Shader = preload("res://shaders/swarm_shadow.gdshader")

const INSECT_COUNT: int = 220
const HAZE_COUNT: int = 14
## Horizontal reach of the insects against the sting radius: most of them fly inside
## it, the loops' outer swings reach just past it.
const CLOUD_SHARE: float = 0.72
## Vertical reach of the cloud around its hover height (m).
const CLOUD_HEIGHT: float = 0.9
## The shadow lies this far above the ground under the cloud (m).
const SHADOW_LIFT: float = 0.12
## Seconds to build up after the cast and to dissolve before the end.
const FADE_IN: float = 0.5
const FADE_OUT: float = 0.8

static var _insect_mm: MultiMesh = null
static var _haze_mm: MultiMesh = null
static var _shadow_mesh: PlaneMesh = null

var _materials: Array[ShaderMaterial] = []
var _shadow: MeshInstance3D = null
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
## The swarm's velocity at the last two ticks: the insects' trail glides between
## them like the position (a hop in `trail` shifts the whole cloud at once).
var _trail_from: Vector3 = Vector3.ZERO
var _trail_to: Vector3 = Vector3.ZERO
var _placed: bool = false
var _hover: float = 1.4


## A look for a swarm of sting radius `radius`, hovering `hover` metres above the
## ground. Add it as a child of the cloud.
static func create(radius: float, hover: float, seed_id: int) -> SwarmLook:
	var look: SwarmLook = SwarmLook.new()
	look.top_level = true
	look._hover = hover
	var phase: float = float(seed_id % 4096) / 4096.0 * TAU
	var cloud_r: float = radius * CLOUD_SHARE
	var bounds: AABB = AABB(Vector3(-radius - 2.0, -hover - 0.5, -radius - 2.0),
		Vector3(radius * 2.0 + 4.0, hover + CLOUD_HEIGHT + 2.0, radius * 2.0 + 4.0))
	# The shadow first: drawn under the cloud.
	var shadow_mat: ShaderMaterial = look._material(SHADOW_SHADER, phase, 0)
	var shadow: MeshInstance3D = MeshInstance3D.new()
	shadow.mesh = _plane()
	shadow.material_override = shadow_mat
	shadow.scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	shadow.position = Vector3(0.0, -hover + SHADOW_LIFT, 0.0)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	look.add_child(shadow)
	look._shadow = shadow
	for layer in [[_haze(), HAZE_SHADER, 1], [_insects(), INSECT_SHADER, 2]]:
		var mat: ShaderMaterial = look._material(layer[1], phase, layer[2])
		mat.set_shader_parameter("radius", cloud_r)
		mat.set_shader_parameter("height", CLOUD_HEIGHT)
		var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
		inst.multimesh = layer[0]
		inst.material_override = mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The flight is computed in the shader: the instances all sit at the origin.
		inst.custom_aabb = bounds
		look.add_child(inst)
	look.set_opacity(0.0)
	return look


func _material(shader: Shader, phase: float, priority: int) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = priority
	mat.set_shader_parameter("phase", phase)
	_materials.append(mat)
	return mat


## The cloud moved to `now` (world position) in this simulation tick, with
## `velocity` (m/s) and `age` / `life_left` (s) for the fade.
func step(now: Vector3, velocity: Vector3, age: float, life_left: float) -> void:
	if not _placed:
		_placed = true
		_from = now
		_to = now
		_trail_from = velocity
		_trail_to = velocity
	else:
		_from = _to
		_to = now
		_trail_from = _trail_to
		_trail_to = velocity
	set_opacity(clampf(age / FADE_IN, 0.0, 1.0) * clampf(life_left / FADE_OUT, 0.0, 1.0))
	_set_trail(_trail_to)


func _set_trail(velocity: Vector3) -> void:
	for mat in _materials:
		mat.set_shader_parameter("trail", velocity)


func set_opacity(value: float) -> void:
	for mat in _materials:
		mat.set_shader_parameter("opacity", value)


func _ready() -> void:
	var parent: Node3D = get_parent() as Node3D
	if parent != null and not _placed:
		_placed = true
		_from = parent.global_position
		_to = _from
	global_position = _from


func _process(_delta: float) -> void:
	var f: float = Engine.get_physics_interpolation_fraction()
	global_position = _from.lerp(_to, f)
	_set_trail(_trail_from.lerp(_trail_to, f))


static func _plane() -> PlaneMesh:
	if _shadow_mesh == null:
		_shadow_mesh = PlaneMesh.new()
		_shadow_mesh.size = Vector2.ONE
	return _shadow_mesh


static func _insects() -> MultiMesh:
	if _insect_mm == null:
		_insect_mm = _quads(INSECT_COUNT, 0.0)
	return _insect_mm


static func _haze() -> MultiMesh:
	if _haze_mm == null:
		_haze_mm = _quads(HAZE_COUNT, 5.0)
	return _haze_mm


static func _quads(count: int, salt: float) -> MultiMesh:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE
	mm.mesh = quad
	mm.instance_count = count
	for i in range(count):
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(_hash(i, salt + 1.0), _hash(i, salt + 2.0),
			_hash(i, salt + 3.0), _hash(i, salt + 4.0)))
	return mm


## Stateless 0..1 hash (no randf(), see class doc).
static func _hash(i: int, salt: float) -> float:
	return fposmod(sin(float(i) * 12.9898 + salt * 78.233) * 43758.5453, 1.0)
