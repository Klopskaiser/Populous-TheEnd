class_name FlameJet extends MultiMeshInstance3D

## The visible flames of a flame burst (FlameBurst): a chain of upright 2D fire billboards.
## One MultiMesh = one draw call, alpha-scissored so it stays in the opaque pass; it shares
## its material with every other flame in the game (StatusFxRenderer.flame_material), each
## quad has its own flicker seed. Shared by the fire ram's beam (place_beam) and the dragon
## maid's breath (place_breath, user spec 2026-12-22). Purely visual: the area that burns
## is FlameBurst's.

## The breath: tongues along the jet, fanning out with the cone.
const BREATH_QUADS: int = 20
## Smallest (at the mouth) and largest (at the far end) tongue of the breath, metres.
const BREATH_QUAD_MIN: float = 0.35
const BREATH_QUAD_MAX: float = 1.75
## The jet falls from the mouth and reaches the ground at this share of its length; behind it
## the fire runs along the ground.
const BREATH_GROUND_SHARE: float = 0.6
## Seconds the fire takes from the mouth to the far end, and the last tongues to die down.
const BREATH_RISE_TIME: float = 0.18
const BREATH_FADE_TIME: float = 0.2

var _mm: MultiMesh = null
var _count: int = 0


## A hidden jet of `quads` tongues as a child of `owner_unit`, placed in world space.
static func create(owner_unit: Node3D, quads: int) -> FlameJet:
	var jet: FlameJet = FlameJet.new()
	jet.name = "FlameJet"
	jet._count = quads
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	# Anchor at the bottom edge so the flame rises out of the ground.
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	quad.material = StatusFxRenderer.flame_material()
	jet._mm = MultiMesh.new()
	jet._mm.transform_format = MultiMesh.TRANSFORM_3D
	jet._mm.use_custom_data = true
	jet._mm.mesh = quad
	jet._mm.instance_count = quads
	var seed_value: float = StatusFxRenderer.flame_seed(owner_unit)
	for i in range(quads):
		jet._mm.set_instance_custom_data(i,
			Color(fposmod(seed_value + 0.29 * float(i), 1.0), 0, 0, 0))
	jet.multimesh = jet._mm
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Placed in world space each visual tick so the beam follows the ground.
	jet.top_level = true
	jet.visible = false
	owner_unit.add_child(jet)
	return jet


## One tongue: `size` metres high, its foot at `at`.
func _set_tongue(i: int, at: Vector3, size: float) -> void:
	_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), at))


## The fire ram's beam: from `start` metres in front of `origin` over `length` metres, `lift`
## above the ground, growing from `small` to `large`, the whole chain flickering.
func place_beam(origin: Vector3, forward: Vector3, terrain: TerrainData, start: float,
		length: float, lift: float, small: float, large: float) -> void:
	var s: float = 0.85 + 0.3 * absf(sin(float(Time.get_ticks_msec()) * 0.02))
	for i in range(_count):
		var d: float = start + length * (float(i) + 0.5) / float(_count)
		var x: float = origin.x + forward.x * d
		var z: float = origin.z + forward.z * d
		_set_tongue(i, Vector3(x, terrain.get_height(x, z) + lift, z),
			lerpf(small, large, float(i) / float(_count - 1)) * s)


## Where the middle of the breath is above the ground, `share` (0..1) of the way along it.
static func breath_height(share: float, mouth_height: float) -> float:
	var t: float = clampf(share / BREATH_GROUND_SHARE, 0.0, 1.0)
	return mouth_height * (1.0 - t * t)


## Sideways place of tongue `i` at `d` metres, `share` (0..1) of the way along the breath: a
## fixed fan that opens with the burning cone and stays inside its edge.
static func breath_across(i: int, d: float, share: float) -> float:
	return (fposmod(float(i) * 0.618, 1.0) * 2.0 - 1.0) * FlameBurst.half_width(d) * 0.75 * share


## The dragon maid's breath: from her mouth down to the ground and along it to the end of the
## burning cone, as wide as the cone (FlameBurst.half_width). `elapsed` / `left`: seconds since
## its start and to its end — the fire shoots out of the mouth and dies down at the end.
func place_breath(origin: Vector3, forward: Vector3, terrain: TerrainData, mouth_height: float,
		mouth_forward: float, elapsed: float, left: float) -> void:
	# Heights in the air go along the camera's up like on the sprite (a billboard): only then
	# the jet leaves her mouth from every camera pitch.
	var up: Vector3 = Vector3.UP
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		up = cam.global_transform.basis.y
	var right: Vector3 = Vector3(-forward.z, 0.0, forward.x)
	var reach: float = clampf(elapsed / BREATH_RISE_TIME, 0.15, 1.0)
	var fade: float = clampf(left / BREATH_FADE_TIME, 0.0, 1.0)
	var now: float = float(Time.get_ticks_msec()) * 0.001
	var length: float = FlameBurst.RANGE - mouth_forward
	for i in range(_count):
		# The tongues run outward along the jet, so the fire streams instead of standing.
		var share: float = fposmod((float(i) + 0.5) / float(_count) + now * 1.6, 1.0)
		var size: float = lerpf(BREATH_QUAD_MIN, BREATH_QUAD_MAX, pow(share, 0.8))
		size *= 0.85 + 0.3 * absf(sin(now * 20.0 + float(i) * 1.7))
		# Tongues that have not left the mouth yet or are dying down shrink to nothing.
		size *= fade if share <= reach else 0.0
		var d: float = mouth_forward + length * share
		var across: float = breath_across(i, d, share)
		var x: float = origin.x + forward.x * d + right.x * across
		var z: float = origin.z + forward.z * d + right.z * across
		var y: float = origin.y
		if terrain != null:
			y = terrain.get_height(x, z)
		# In the air the tongue is centred on the jet, on the ground it stands on it.
		var h: float = breath_height(share, mouth_height)
		_set_tongue(i, Vector3(x, y + 0.05, z) + up * maxf(h - size * 0.5, 0.0), maxf(size, 0.001))
