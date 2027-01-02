class_name UnitRenderer extends MultiMeshInstance3D

## Renders ALL units through one MultiMesh (one draw call) instead of one
## AnimatedSprite3D node per unit — 4000 sprites were 4000 draw calls plus
## 4000 per-frame node updates. Billboarding happens in the vertex shader;
## the animation frame is selected via per-instance custom data (atlas UV
## offset) and the tribe colour via the per-instance colour.
##
## Per frame: the camera is fetched ONCE; frame/view updates run in
## VISUAL_SLICES staggered slices; transforms are only rewritten for units
## whose position actually changed (standing units cost one comparison).

## Sized for the phase-8 target: 4 tribes x 1500 hard cap, plus corpses that
## linger a few seconds before expiring.
const MAX_UNITS: int = 8192
const VISUAL_SLICES: int = 3
## Animations a unit HOLDS on a single frame between occasional playbacks (see
## idle_frame). A list, not an `== &"idle"`, so adding the standing carry pose
## later is a constant and not a refactor.
const RESTING_ANIMS: Array[StringName] = [&"idle"]
## Spread of the resting interval, as a fraction of it (Balance).
const IDLE_ANIM_JITTER: float = Balance.UNIT_IDLE_ANIM_JITTER
## On-screen quad size in metres — constant regardless of the frame resolution
## in the atlas (16x24 placeholders at the historical 0.06 m/px, or real art).
const SPRITE_WORLD_W: float = 0.96
const SPRITE_WORLD_H: float = 1.44
## Diameter of the hardcoded circular blob shadow under every unit and its
## lift above the ground (z-fighting guard). Real shadow casting is OFF for
## units (phase 8 shadow rework): thousands of billboarded alpha-discard quads
## went through all shadow cascades before.
const BLOB_SIZE: float = 0.7
const BLOB_Y: float = 0.04
const BLOB_COLOR: Color = Color(0.0, 0.0, 0.0, 0.4)
## Kinds baked into the atlas.
const KINDS: Array[StringName] = [&"brave", &"warrior", &"firewarrior", &"preacher",
	&"shaman", &"technician", &"stag_warrior",
	# Looks of the four shamans (phase 10n), after their base "shaman": what a
	# look brings no sheet for is drawn as the classic shaman (UnitSpriteLibrary).
	&"shaman_werewolf", &"shaman_harpy", &"shaman_fox_mage",
	&"shaman_lamia",
	# Selectable since 2026-12-19, still without boons; both have their own
	# sheets since 2026-12-19.
	&"shaman_dragon_maid", &"shaman_fairy_queen"]
## Looks whose idle never rests (user spec 2026-12-19): the fairy queen hovers above
## the ground, her wings beat all the time, so her idle loops like before the idle
## pause. Keyed by the LOOK, not decided in Unit._idle_anim_interval(): the renderer
## reads the interval once at registration, and for a shaman that is before
## Tribe.add_unit sets the tribe her look depends on (see register_unit).
const LOOPING_IDLE_KINDS: Array[StringName] = [&"shaman_fairy_queen"]
## Sprite Y offset while airborne selects the arms-up jump frame.
const HOP_FRAME_THRESHOLD: float = 0.12
## Flatten hop (Brave.hop_visual): peak height in metres and phase speed in rad/ms.
## One hop takes PI / HOP_RATE ms: 0.008 = 393 ms (was 0.012 = 262 ms until
## 2026-12-11, the user wanted the hopping a bit slower).
const HOP_HEIGHT: float = 0.35
const HOP_RATE: float = 0.008
## Small extra depth nudge toward the camera (metres) so a sprite standing on
## a step/next to a foundation lip is not z-fought / buried by the ground.
const DEPTH_BIAS: float = 0.35
## Multiplier on each row's true world elevation when computing depth. 1.0 =
## physically correct (head sits at its real depth): a unit in front of a
## building is fully visible, a unit behind it is occluded, with no overshoot.
## Values >1 pull heads further toward the camera but make them poke through
## roofs/walls when the unit is actually behind — so keep this at 1.0.
const ELEVATION_GAIN: float = 1.0
## How far the body axis of the LYING poses (PlaceholderSprites.FLAT_ANIMS) is
## dropped below the unit's ground point, in metres along screen up. Without it
## the axis would float at half the quad width (0.48 m) above the ground. The
## only tuning knob of the roll — also read by the SelectionManager so the pick
## rectangle stays on the body. Keep below ~0.45 m: deeper and the corpse reads
## as having slid toward the camera, and its contact edge approaches the depth
## threshold where the ground in front of it takes over.
const LIE_DROP_M: float = 0.3
## Screen roll of the flat poses, in the encoding the shader expects: -1 =
## clockwise (head to the RIGHT), +1 = counter-clockwise. ONE direction, not a
## per-view table: every flat pose is viewless, and which side of the body you
## SEE is carried by the artwork (the corpse has two variants,
## PlaceholderSprites.VIEWLESS_POSES), not by the direction of the rotation.
## Both signs are proper rotations (determinant +1), never a mirror — the eight
## views of the upright poses tell left from right (shield vs. sword side).
const LIE_ROLL: float = -1.0
## Status icons (stars, panic, flame) sit at head height of a STANDING figure;
## over a unit that lies flat they would float about a metre above it. This
## factor pulls them down onto the body.
const LIE_HEIGHT_FRAC: float = 0.4

const SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D atlas : source_color, filter_nearest;
// L8 mask gating the tribe-colour multiply per pixel (white = full tint).
uniform sampler2D tint_mask : filter_nearest;
uniform vec2 frame_uv;
uniform float depth_bias;
uniform float elevation_gain;
// Geometry of the 90-degree screen roll for the lying poses (dead, airborne):
// x = quad half height (the pivot on the body axis), y = quad half width,
// z = drop of the body axis below the unit's ground point. A uniform instead
// of literals so the numbers live in ONE place (SPRITE_WORLD_H/W, LIE_DROP_M).
uniform vec3 lie_geom;
// Cloudy weather darkens the unshaded sprites with the world (WeatherView).
global uniform vec3 weather_tint;

varying vec4 tint;
varying vec2 uv_offset;

void vertex() {
	tint = COLOR;
	uv_offset = INSTANCE_CUSTOM.xy;
	// The lying poses (dead, airborne) sit UPRIGHT in the portrait-shaped atlas
	// cell — head at the top, or a lying picture turned 90 degrees
	// counter-clockwise (assets/README.md) — and are rolled 90 degrees here, so
	// the long cell axis (1.44 m) becomes the body's LENGTH instead of its
	// 0.96 m width — a corpse painted lying down was only 0.96 m long and read
	// as a toy.
	// INSTANCE_CUSTOM.z: 0 = upright, +1 = counter-clockwise (head left),
	// -1 = clockwise (head right). Both are proper rotations (determinant +1),
	// never a MIRROR: the eight views tell left from right (shield vs. sword
	// side), so a flip would swap the unit's handedness.
	float roll = INSTANCE_CUSTOM.z;
	float keep = 1.0 - abs(roll);                        // = cos(roll * 90 deg)
	vec2 pivot = vec2(VERTEX.x, VERTEX.y - lie_geom.x);  // pivot on the body axis
	vec3 v = vec3(
		keep * pivot.x - roll * pivot.y,
		roll * pivot.x + keep * pivot.y
			+ mix(lie_geom.x, lie_geom.y - lie_geom.z, abs(roll)),
		VERTEX.z);
	// INSTANCE_CUSTOM.w: per-unit drawing size (Unit.sprite_scale, e.g. the
	// shaman). Scales around the feet, so the lying poses' drop scales along.
	// 0 (never written) reads as 1.
	float s = INSTANCE_CUSTOM.w > 0.0 ? INSTANCE_CUSTOM.w : 1.0;
	v.xy *= s;
	// Camera-facing (spherical) billboard: the quad axes follow the camera so
	// the sprite never foreshortens. This is used for the on-screen SHAPE.
	mat4 mv = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	vec4 vp = mv * vec4(v, 1.0);
	vec4 clip = PROJECTION_MATRIX * vp;

	// A spherical billboard puts the whole quad at ONE depth (the unit's ground
	// point), so the head is drawn too far back and nearby elevated geometry
	// (building roofs, flattened-terrain lips) wrongly occludes it. Instead
	// derive the DEPTH as if the sprite stood vertically in the world: raise
	// each row by its true world height (v.y along world up) plus a small bias
	// toward the camera. Only the depth changes; x/y keep the spherical
	// projection, so there is no shear or screen shift.
	// max(): a ROLLED pose hangs lie_geom.z BELOW the ground point, and a
	// negative height would push those rows AWAY from the camera — the flat
	// ground in front of the corpse would then bury its contact edge (at the
	// 55 degree camera pitch, everything below -0.23 m). A lying body is at
	// ground level anyway, so clamping is also the physically right answer.
	// No-op for upright sprites: their VERTEX.y is never negative.
	vec3 up_view = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec4 vp_depth = vp;
	vp_depth.z += up_view.z * max(v.y, 0.0) * elevation_gain + depth_bias;
	vec4 clip_depth = PROJECTION_MATRIX * vp_depth;

	POSITION = clip;
	POSITION.z = clip_depth.z / clip_depth.w * clip.w;
}

void fragment() {
	vec4 tex = texture(atlas, uv_offset + UV * frame_uv);
	if (tex.a < 0.5) {
		discard;
	}
	// Corpse fade: screen-door (ordered dither) on the instance alpha keeps the
	// opaque pipeline — real alpha blending would drag every unit sprite into
	// the transparent pass and its sorting problems.
	if (tint.a < 1.0) {
		float threshold = fract(52.9829189 *
			fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (tint.a < threshold) {
			discard;
		}
	}
	float m = texture(tint_mask, uv_offset + UV * frame_uv).r;
	ALBEDO = tex.rgb * mix(vec3(1.0), tint.rgb, m) * weather_tint;
}
"""

var _units: Array[Unit] = []
var _multimesh: MultiMesh = null
var _draw_scales: PackedFloat32Array
var _uvs: PackedVector2Array = PackedVector2Array()
var _table: Dictionary = {}
## kind -> PackedInt32Array of the resting frame per view slot (see rest_frames).
var _rest: Dictionary = {}
var _visual_phase: int = 0
## Physics frame of the last full transform pass, and the slots that hopped then (perf
## 2026-12-12): positions only change in the 30 Hz simulation step, so render frames in
## between redo only the hopping units (their hop runs on the clock). -1 forces a full
## pass (register/unregister outside the step).
var _placed_physics_frame: int = -1
var _hop_slots: PackedInt32Array = PackedInt32Array()
## Blob-shadow MultiMesh, slot-synchronous with _multimesh (same indices).
var _blob_multimesh: MultiMesh = null

## Shared radial blob texture (also used by the siege engine's blob quad).
static var _blob_texture: ImageTexture = null


## White circle with a soft radial alpha falloff; tinted via albedo_color.
static func blob_texture() -> ImageTexture:
	if _blob_texture == null:
		var s: int = 32
		var img: Image = Image.create_empty(s, s, false, Image.FORMAT_RGBA8)
		var half: float = float(s) * 0.5
		for y in range(s):
			for x in range(s):
				var d: float = Vector2(float(x) + 0.5 - half, float(y) + 0.5 - half).length() / half
				var a: float = clampf(1.0 - smoothstep(0.55, 1.0, d), 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		_blob_texture = ImageTexture.create_from_image(img)
	return _blob_texture


## Flat ground quad with the blob texture (unshaded, alpha, casts nothing).
static func make_blob_mesh(size: Vector2, color: Color = BLOB_COLOR) -> PlaneMesh:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = size
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = blob_texture()
	mat.albedo_color = color
	mat.disable_receive_shadows = true
	plane.material = mat
	return plane


## Screen roll of a pose: LIE_ROLL for the flat ones, 0 for every upright one.
## Pure function so it can be asserted headless.
static func pose_roll(base: StringName) -> float:
	return LIE_ROLL if PlaceholderSprites.anim_lies_flat(base) else 0.0


## Which of the eight entries of an animation's atlas row a unit reads. For a
## normal pose that is its VIEW; a viewless pose has no views, so the entries
## carry its VARIANTS instead (PlaceholderSprites.VIEWLESS_POSES) and the unit's
## landing picks one — the corpse on its back or on its belly. Poses with a
## single variant always read entry 0.
static func pose_slot(base: StringName, view: int, face_down: bool) -> int:
	if not PlaceholderSprites.anim_is_viewless(base):
		return view
	return 1 if face_down and PlaceholderSprites.slot_count(base) > 1 else 0


## Global atlas frame of the RESTING pose per kind, one entry per view slot —
## what a unit shows while its idle animation is not running. Derived once from
## the atlas table: a kind that delivered a stand.png gets its own drawing, every
## other kind points at frame 0 of its OWN idle (of the SAME slot — reading slot
## 0 for all of them would have every resting unit face the camera). Pure, so the
## fallback is assertable headless without a single texture.
static func rest_frames(table: Dictionary) -> Dictionary:
	var rest: Dictionary = {}
	for kind: StringName in table:
		var per_base: Dictionary = table[kind]
		var source: Array = per_base.get(PlaceholderSprites.STAND_ANIM,
			per_base[&"idle"])
		var frames: PackedInt32Array = PackedInt32Array()
		for slot in range(PlaceholderSprites.VIEWS.size()):
			frames.append(int((source[slot] as Array)[0]))
		rest[kind] = frames
	return rest


## Idle pause of a registered unit in ms: its own interval, 0 (= continuous loop,
## see idle_frame) for a look in LOOPING_IDLE_KINDS.
static func idle_interval_ms(render_kind: StringName, interval_s: float) -> int:
	if LOOPING_IDLE_KINDS.has(render_kind):
		return 0
	return int(interval_s * 1000.0)


## Which frame of a RESTING animation to draw, or -1 for "hold the stand frame".
##
## A unit standing around used to loop its idle for ever, and a few hundred of
## them made the picture restless. Instead the animation runs ONCE per cycle of
## `interval_ms`, at a per-unit offset inside that cycle, and the unit rests in
## between. The offset is HASHED from (seed, cycle) rather than drawn and stored:
##   * no state, hence no reset points — a state change, a recycled render slot
##     or a skipped VISUAL_SLICES pass simply cannot desynchronise anything;
##   * no randf(), which matters because the test suite seeds the global RNG per
##     file (TestBase.TEST_SEED) and an extra draw per unit would shift every
##     later roll in unrelated tests;
##   * re-hashed per CYCLE, so a unit's rhythm is irregular instead of metronomic.
## The gap between two runs is interval + (offset(n+1) - offset(n)), i.e. inside
## [(1-jitter)*interval, (1+jitter)*interval] with the mean exactly `interval`.
static func idle_frame(elapsed_ms: int, seed_value: int, interval_ms: int,
		count: int, fps: float) -> int:
	# Guard first, and in this order: it also rules out the division below.
	if interval_ms <= 0 or count <= 1 or fps <= 0.0:
		return _loop_frame(elapsed_ms, count, fps)
	# A unit can be handed an anim_start_ms from later in the same frame
	# (Firewarrior sets it on firing), which would otherwise floor-divide into
	# cycle -1 and put the run in the past.
	var elapsed: int = maxi(elapsed_ms, 0)
	var play_ms: int = int(ceil(float(count) / fps * 1000.0))
	if play_ms >= interval_ms:
		return _loop_frame(elapsed, count, fps)   # longer than the pause: no pause
	# Subtracting play_ms keeps the whole run inside its own cycle window, so it
	# is never cut off at the cycle boundary — and it caps the spread at exactly
	# the point where two runs could start overlapping: the smallest possible gap
	# is interval - span, so span <= interval - play_ms keeps them disjoint.
	var span: int = mini(int(float(interval_ms) * IDLE_ANIM_JITTER),
		interval_ms - play_ms)
	var cycle: int = elapsed / interval_ms
	var start: int = cycle * interval_ms + (interval_ms - play_ms - span) \
		+ _mix(seed_value, cycle) % (span + 1)
	if elapsed < start or elapsed >= start + play_ms:
		return -1
	return mini(int(float(elapsed - start) * 0.001 * fps), count - 1)


## The plain looping frame selection every other animation uses.
static func _loop_frame(elapsed_ms: int, count: int, fps: float) -> int:
	if count <= 1:
		return 0
	return int(float(maxi(elapsed_ms, 0)) * 0.001 * fps) % count


## Integer hash of two values, in [0, 2^31). Godot parses no literal >= 2^63, so
## every constant stays below 2^31 and the result is masked positive — a negative
## operand of % would produce a negative offset and pull a run into the previous
## cycle.
static func _mix(a: int, b: int) -> int:
	var h: int = (a * 0x9E3779B1 + b * 0x85EBCA77) & 0x7FFFFFFF
	h = (h ^ (h >> 15)) * 0x2545F491
	h = (h ^ (h >> 13)) & 0x7FFFFFFF
	return h


func _ready() -> void:
	var atlas: Dictionary = UnitSpriteLibrary.build_atlas(KINDS)
	_uvs = atlas.uvs
	_draw_scales = atlas.draw_scales
	_table = atlas.table
	_rest = rest_frames(_table)

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(SPRITE_WORLD_W, SPRITE_WORLD_H)
	# Feet at the instance origin.
	quad.center_offset = Vector3(0.0, SPRITE_WORLD_H * 0.5, 0.0)
	var shader: Shader = Shader.new()
	shader.code = SHADER_CODE
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("atlas", atlas.texture)
	material.set_shader_parameter("tint_mask", atlas.mask_texture)
	material.set_shader_parameter("frame_uv", atlas.frame_uv)
	material.set_shader_parameter("depth_bias", DEPTH_BIAS)
	material.set_shader_parameter("elevation_gain", ELEVATION_GAIN)
	material.set_shader_parameter("lie_geom", Vector3(
		SPRITE_WORLD_H * 0.5, SPRITE_WORLD_W * 0.5, LIE_DROP_M))
	quad.material = material

	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_colors = true
	_multimesh.use_custom_data = true
	_multimesh.mesh = quad
	_multimesh.instance_count = MAX_UNITS
	_multimesh.visible_instance_count = 0
	multimesh = _multimesh
	# Units never enter the shadow pass (phase 8): the shader's shadows_disabled
	# only stops RECEIVING — casting is this node flag, and thousands of
	# billboarded discard quads across all cascades were pure waste.
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Hardcoded circular blob shadows instead, one flat quad per unit through a
	# second MultiMesh with the SAME slot indices.
	_blob_multimesh = MultiMesh.new()
	_blob_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_blob_multimesh.mesh = make_blob_mesh(Vector2(BLOB_SIZE, BLOB_SIZE))
	_blob_multimesh.instance_count = MAX_UNITS
	_blob_multimesh.visible_instance_count = 0
	var blobs: MultiMeshInstance3D = MultiMeshInstance3D.new()
	blobs.name = "BlobShadows"
	blobs.multimesh = _blob_multimesh
	blobs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(blobs)


# --- Registration ------------------------------------------------------------------

## `owner`: the unit's tribe, when the caller knows it before Tribe.add_unit has
## set unit.tribe (UnitManager.register) — the shaman's look depends on it.
## Fog of war (2026-12-20): per render slot, 1 = an enemy out of the player's sight,
## drawn as nothing. Re-checked when the unit moves or the player's sight changes.
var _fog_hidden: PackedByteArray = PackedByteArray()
var _fog_version_seen: int = -1


func register_unit(unit: Unit, owner: Tribe = null) -> void:
	if unit._render_index >= 0:
		return
	if _units.size() >= MAX_UNITS:
		push_warning("UnitRenderer: capacity of %d units reached" % MAX_UNITS)
		return
	unit._render_index = _units.size()
	if _fog_hidden.size() < MAX_UNITS:
		_fog_hidden.resize(MAX_UNITS)
	_fog_hidden[unit._render_index] = 0
	unit._render_kind = unit.sprite_kind(owner)
	unit._render_pos = Vector3.INF
	unit._render_frame = -1
	unit._blob_hidden = false
	_placed_physics_frame = -1
	# Idle pacing, read ONCE here: _update_frame runs for a third of all units
	# every frame, and a virtual call plus get_instance_id() per unit per frame
	# would eat exactly what the VISUAL_SLICES stagger saves.
	unit._idle_interval_ms = idle_interval_ms(unit._render_kind, unit._idle_anim_interval())
	unit._idle_seed = unit.get_instance_id()
	unit._render_scale = unit.render_scale_for(owner)
	_units.append(unit)
	_multimesh.set_instance_color(unit._render_index,
		Unit.TRIBE_COLORS[unit.tribe_id % Unit.TRIBE_COLORS.size()])
	# Freshly taken slots are RECYCLED (swap-remove below) and still carry their
	# predecessor's custom data. The transform is written immediately, the frame
	# only once the slice rotation reaches this index (up to VISUAL_SLICES frames
	# later) — without this seed a new unit would flash up as the previous
	# owner's frame, and with the roll flag as a tipped-over corpse.
	var rest: PackedInt32Array = _rest.get(unit._render_kind, _rest[KINDS[0]])
	var rest_uv: Vector2 = _uvs[rest[0]]
	_multimesh.set_instance_custom_data(unit._render_index,
		Color(rest_uv.x, rest_uv.y, 0.0, unit._render_scale * _draw_scales[rest[0]]))
	_multimesh.visible_instance_count = _units.size()
	_blob_multimesh.visible_instance_count = _units.size()


## Swap-remove: the last slot's unit moves into the freed slot; its data is
## rewritten (colour now, transform/frame invalidated for the next pass).
func unregister_unit(unit: Unit) -> void:
	var index: int = unit._render_index
	if index < 0 or index >= _units.size():
		return
	var last: int = _units.size() - 1
	var moved: Unit = _units[last]
	_units[index] = moved
	_units.remove_at(last)
	unit._render_index = -1
	_placed_physics_frame = -1
	if moved != unit:
		moved._render_index = index
		_fog_hidden[index] = 0   # re-checked: _render_pos is invalidated just below
		moved._render_pos = Vector3.INF
		moved._render_frame = -1
		moved._blob_hidden = false   # re-hidden by the frame pass if DEAD
		# Carry its own frame/roll/size along: until the slice pass reaches the
		# slot (up to VISUAL_SLICES frames) it would otherwise show the removed
		# unit's data — a brave flashing up at the shaman's size.
		_multimesh.set_instance_custom_data(index, _multimesh.get_instance_custom_data(last))
		_multimesh.set_instance_color(index,
			Unit.TRIBE_COLORS[moved.tribe_id % Unit.TRIBE_COLORS.size()])
	_multimesh.visible_instance_count = _units.size()
	_blob_multimesh.visible_instance_count = _units.size()


## Re-applies the tribe colour of a unit's instance (after a preacher
## conversion switched its tribe).
func update_unit_color(unit: Unit) -> void:
	if unit._render_index < 0:
		return
	_multimesh.set_instance_color(unit._render_index,
		Unit.TRIBE_COLORS[unit.tribe_id % Unit.TRIBE_COLORS.size()])


# --- Per-frame update -------------------------------------------------------------------

func _process(_delta: float) -> void:
	if _units.is_empty():
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var basis: Basis = camera.global_transform.basis
	var cam_forward: Vector3 = -basis.z
	var cam_right: Vector3 = basis.x
	var hop_offset: float = absf(sin(float(Time.get_ticks_msec()) * HOP_RATE)) * HOP_HEIGHT
	var now_ms: int = Time.get_ticks_msec()

	# Animation frames/views, staggered over VISUAL_SLICES frames.
	for i in range(_visual_phase, _units.size(), VISUAL_SLICES):
		_update_frame(_units[i], cam_forward, cam_right, hop_offset, now_ms)
	_visual_phase = (_visual_phase + 1) % VISUAL_SLICES

	# Transforms every frame, but only for units that actually moved. The blob
	# shadow follows on the ground point (no hop offset); corpses hide theirs
	# in the frame pass.
	# Between two simulation steps nothing moved but the hop (see _placed_physics_frame).
	var physics_frame: int = Engine.get_physics_frames()
	if physics_frame == _placed_physics_frame:
		for i in _hop_slots:
			if i < _units.size():
				_place(_units[i], hop_offset)
		return
	_placed_physics_frame = physics_frame
	_hop_slots.clear()
	var fog: FogOfWar = FogOfWar.active
	if fog != null and not fog.enabled:
		fog = null
	var fog_changed: bool = fog != null and fog.version != _fog_version_seen
	if fog != null:
		_fog_version_seen = fog.version
	for i in range(_units.size()):
		var unit: Unit = _units[i]
		if fog != null and _fog_hidden_now(unit, fog, fog_changed):
			continue
		if unit.hop_visual:
			_hop_slots.append(i)
		_place(unit, hop_offset)


## Fog of war: true while the enemy `unit` is out of the player's sight (its sprite and
## blob are collapsed to nothing). Asks the fog only when the unit moved or the sight
## changed; switching back to visible forces _place to rewrite the transforms.
func _fog_hidden_now(unit: Unit, fog: FogOfWar, fog_changed: bool) -> bool:
	var i: int = unit._render_index
	var was: bool = _fog_hidden[i] != 0
	if unit.tribe_id == fog.player_tribe:
		if was:   # converted to the player while hidden
			_fog_hidden[i] = 0
			unit._render_pos = Vector3.INF
			unit._blob_hidden = false
		return false
	if not fog_changed and unit.position == unit._render_pos and not was:
		return false
	if not fog_changed and was and unit.position == _fog_hidden_pos(unit):
		return true
	var hide: bool = fog.hides_unit(unit)
	if hide:
		if not was:
			_fog_hidden[i] = 1
			var zero: Transform3D = Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO)
			_multimesh.set_instance_transform(i, zero)
			_blob_multimesh.set_instance_transform(i, zero)
		unit._render_pos = unit.position   # remembered to skip the next check while still
		return true
	if was:
		_fog_hidden[i] = 0
		unit._render_pos = Vector3.INF   # back in sight: _place writes everything again
		unit._blob_hidden = false
	return false


## The position a hidden unit was last checked at (kept in _render_pos while hidden).
static func _fog_hidden_pos(unit: Unit) -> Vector3:
	return unit._render_pos


## Writes the unit's sprite and blob transform when its drawn position changed.
func _place(unit: Unit, hop_offset: float) -> void:
	var pos: Vector3 = unit.position
	if unit.hop_visual:
		pos.y += hop_offset * unit._render_scale
	if unit.state == Unit.State.DEAD:
		pos.y -= unit.corpse_sink_depth()
	else:
		pos.y -= unit._swim_drop   # the swimming lamia, half under water
	if pos != unit._render_pos:
		unit._render_pos = pos
		_multimesh.set_instance_transform(unit._render_index,
			Transform3D(Basis.IDENTITY, pos))
		if unit.state != Unit.State.DEAD:
			# The blob drops with her: under the water plane it is hidden.
			var bs: float = unit._render_scale
			_blob_multimesh.set_instance_transform(unit._render_index,
				Transform3D(Basis.IDENTITY.scaled(Vector3(bs, 1.0, bs)), Vector3(
					unit.position.x, unit.position.y - unit._swim_drop + BLOB_Y,
					unit.position.z)))


func _update_frame(unit: Unit, cam_forward: Vector3, cam_right: Vector3,
		hop_offset: float, now_ms: int) -> void:
	# Corpses keep their full colour and sink into the ground instead of
	# fading (the transform pass applies corpse_sink_depth()); only the blob
	# shadow is dropped here.
	if unit.state == Unit.State.DEAD and not unit._blob_hidden:
		unit._blob_hidden = true   # a lying corpse casts no blob
		_blob_multimesh.set_instance_transform(unit._render_index,
			Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO))
	var view: int = Unit.view_index(unit.facing, cam_forward, cam_right)
	# ONE kind lookup for both tables: the fallback to KINDS[0] has to pick the
	# same kind in _table and _rest, or a resting unit would rest as someone else.
	var kind: StringName = unit._render_kind if _table.has(unit._render_kind) \
		else KINDS[0]
	var per_base: Dictionary = _table[kind]
	var base: StringName = unit.anim_base_name
	var views: Array = per_base.get(base, per_base[&"idle"])
	var slot: int = pose_slot(base, view, unit.lies_face_down)
	var info: Array = views[slot]   # [start, count, fps]
	var frame: int
	if unit.hop_visual and base == &"jump":
		# Frame-driven by the hop phase: arms up in the air, down on landing.
		frame = 1 if hop_offset > HOP_FRAME_THRESHOLD else 0
	elif base in RESTING_ANIMS:
		# Held on the stand frame, with the animation running once in a while.
		frame = idle_frame(now_ms - unit.anim_start_ms, unit._idle_seed,
			unit._idle_interval_ms, int(info[1]), float(info[2]))
	else:
		frame = int(float(now_ms - unit.anim_start_ms) * 0.001 * float(info[2])) % int(info[1])
	# -1 = resting. The stand frame lives in its own atlas row (or, with no
	# stand.png, IS idle's frame 0 — then the hand-over costs nothing at all).
	var global_frame: int = (_rest[kind] as PackedInt32Array)[slot] if frame < 0 \
		else int(info[0]) + frame
	if global_frame == unit._render_frame:
		return
	unit._render_frame = global_frame
	var uv: Vector2 = _uvs[global_frame]
	# The roll flag travels with the UV: every (animation, slot) owns its own
	# disjoint atlas slots, so a change of pose, facing or landing always changes
	# global_frame too — the early return above can never leave it stale.
	# Deliberately behind that return, so this runs on real frame changes only
	# and not for every unit every frame.
	_multimesh.set_instance_custom_data(
		unit._render_index, Color(uv.x, uv.y, pose_roll(base), unit._render_scale * _draw_scales[global_frame]))
