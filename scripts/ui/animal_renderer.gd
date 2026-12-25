class_name AnimalRenderer extends Node3D

## Draws the neutral animals (AnimalManager, user spec 2026-12-21) as billboard sprites,
## one MultiMesh per sprite kind. Not part of UnitRenderer: its atlas has ONE cell size for
## every kind (smaller frames are scaled up) and one quad of 0.96 x 1.44 m, but the deer
## sheets are 96 x 96 px and the monkey's 64 x 64 px. Same pixel size on screen as the
## units (UnitRenderer.SPRITE_WORLD_W / 64 m per px), same camera-facing billboard and
## depth trick, blob shadows, no tribe colour.
##
## Sheets: assets/animals/<kind>/<anim>.png, 8 rows (PlaceholderSprites.VIEWS order) or
## 1 row for every view, columns = frames; manifest.json gives frame_width/_height, the
## foot point above the cell's lower edge (foot_px) and the fps per animation. EVERY
## animation the manifest lists is loaded (not just eat and walk), so later states (fly,
## roll, die, drown; Animal.State) need only their sheet and Animal.anim_name(). The flat
## ones would be listed in ROLLED_ANIMS and are turned by 90 degrees on screen.
##
## Fog of war: an animal outside the player's sight is not drawn.
## Young animals (reproduction) are drawn smaller (INSTANCE_CUSTOM.w = Animal.size_scale(),
## around the foot point); a young stag uses the hind's sheets until it is grown and then
## moves to the stag's MultiMesh. A corpse has no blob shadow; once it has sunk it frees its
## slot (AnimalManager.animal_removed).

## Metres per sprite pixel, as for the units.
const PX: float = UnitRenderer.SPRITE_WORLD_W / 64.0
## Where the units' sheets put the foot point (px above the cell's lower edge); an animal
## sheet with a higher foot point is shifted down by the difference, so feet stand alike.
const UNIT_FOOT_PX: float = 7.0
## Animations drawn turned by 90 degrees (lying). None: the animals' fly, roll and dead
## sheets are rendered lying already (tools/einheiten/tiere_clips.py).
const ROLLED_ANIMS: Array[StringName] = []
const MAX_ATLAS_WIDTH: int = 4096
## Plague animals (spell Stampede, 2026-12-22) are the same sprites with a sick reddish tint.
const TINT_WILD: Color = Color(1.0, 1.0, 1.0)
const TINT_PLAGUE: Color = Color(1.0, 0.62, 0.55)
## Instances per sprite kind at the start; doubled when more animals need drawing.
const START_SLOTS: int = 64
## Blob shadow diameter per sprite kind (metres).
const BLOB_SIZE: Dictionary = {&"deer": 0.9, &"stag": 1.0, &"monkey": 0.55}
## Spread of the animation phase between animals (ms), so a herd does not chew in step.
const PHASE_SPREAD_MS: int = 4000
## A guide (Animal.guide) stands in this frame of "walk": legs under it, head up.
const GUIDE_STAND_FRAME: int = 3

const SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D atlas : source_color, filter_nearest;
uniform vec2 frame_uv;
uniform float depth_bias;
// Height of the quad's centre above the instance origin (pivot of the roll).
uniform float centre_y;
global uniform vec3 weather_tint;

varying vec2 uv_offset;
varying vec3 tint;

void vertex() {
	tint = COLOR.rgb;
	uv_offset = INSTANCE_CUSTOM.xy;
	// INSTANCE_CUSTOM.z: 0 = upright, +1 / -1 = turned 90 degrees (lying poses, later).
	float roll = INSTANCE_CUSTOM.z;
	float keep = 1.0 - abs(roll);
	// INSTANCE_CUSTOM.w: size (young animals), around the foot point; 0 = full size.
	float grow = INSTANCE_CUSTOM.w > 0.0 ? INSTANCE_CUSTOM.w : 1.0;
	vec2 p = vec2(VERTEX.x, VERTEX.y - centre_y);
	vec3 v = vec3(keep * p.x - roll * p.y, roll * p.x + keep * p.y + centre_y, VERTEX.z) * grow;
	mat4 mv = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	vec4 vp = mv * vec4(v, 1.0);
	vec4 clip = PROJECTION_MATRIX * vp;
	// Depth as if the sprite stood upright in the world (see UnitRenderer).
	vec3 up_view = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec4 vp_depth = vp;
	vp_depth.z += up_view.z * max(v.y, 0.0) + depth_bias;
	vec4 clip_depth = PROJECTION_MATRIX * vp_depth;
	POSITION = clip;
	POSITION.z = clip_depth.z / clip_depth.w * clip.w;
}

void fragment() {
	vec4 tex = texture(atlas, uv_offset + UV * frame_uv);
	if (tex.a < 0.5) {
		discard;
	}
	ALBEDO = tex.rgb * tint * weather_tint;
}
"""

var manager: AnimalManager = null
## sprite kind -> {"mm": MultiMesh, "blobs": MultiMesh, "uvs": PackedVector2Array,
## "table": {anim -> Array (per view) of [start, count, fps]}, "slots": Array[Animal]}
var _kinds: Dictionary = {}


func setup(p_manager: AnimalManager) -> void:
	manager = p_manager
	if manager != null:
		manager.animal_removed.connect(_unregister)
	for kind in Animal.SPRITE_KINDS:
		var built: Dictionary = _build_kind(kind)
		if not built.is_empty():
			_kinds[kind] = built


## True when the sheets of `kind` were found and loaded (tests, diagnosis).
func has_kind(kind: StringName) -> bool:
	return _kinds.has(kind)


func animations_of(kind: StringName) -> Array:
	return (_kinds[kind].table as Dictionary).keys() if _kinds.has(kind) else []


func _build_kind(kind: StringName) -> Dictionary:
	var manifest: Dictionary = AssetLibrary.json("animals/%s/manifest.json" % kind)
	var fw: int = int(manifest.get("frame_width", 0))
	var fh: int = int(manifest.get("frame_height", 0))
	if fw <= 0 or fh <= 0:
		push_warning("AnimalRenderer: animals/%s/manifest.json fehlt oder hat keine Framegroesse — Tierart wird nicht gezeichnet." % kind)
		return {}
	var foot_px: float = float(manifest.get("foot_px", UNIT_FOOT_PX))
	var anims_meta: Dictionary = manifest.get("anims", {})
	var names: Array = anims_meta.keys()
	names.sort()
	var images: Array[Image] = []
	var table: Dictionary = {}
	for anim_name in names:
		var img: Image = AssetLibrary.image("animals/%s/%s.png" % [kind, anim_name])
		if img == null:
			continue
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		if img.get_width() % fw != 0 or img.get_height() % fh != 0:
			push_warning("AnimalRenderer: animals/%s/%s.png passt nicht zur Framegroesse %dx%d." % [kind, anim_name, fw, fh])
			continue
		var count: int = img.get_width() / fw
		var rows: int = img.get_height() / fh
		if rows != 1 and rows != PlaceholderSprites.VIEWS.size():
			push_warning("AnimalRenderer: animals/%s/%s.png hat %d Zeilen (erlaubt 1 oder 8)." % [kind, anim_name, rows])
			continue
		var fps: float = float((anims_meta[anim_name] as Dictionary).get("fps", 6.0))
		var per_view: Array = []
		for view in range(PlaceholderSprites.VIEWS.size()):
			var row: int = view if rows > 1 else 0
			if rows == 1 and view > 0:
				per_view.append((per_view[0] as Array).duplicate())
				continue
			per_view.append([images.size(), count, fps])
			images.append_array(UnitSpriteLibrary._cut_row(img, row, fw, fh, count))
		table[StringName(anim_name)] = per_view
	if not table.has(Animal.ANIM_EAT):
		push_warning("AnimalRenderer: animals/%s hat kein eat-Sheet — Tierart wird nicht gezeichnet." % kind)
		return {}

	var cols: int = clampi(MAX_ATLAS_WIDTH / fw, 1, images.size())
	var rows_n: int = int(ceil(float(images.size()) / float(cols)))
	var atlas: Image = Image.create(cols * fw, rows_n * fh, false, Image.FORMAT_RGBA8)
	var size: Vector2 = Vector2(float(cols * fw), float(rows_n * fh))
	var uvs: PackedVector2Array = PackedVector2Array()
	for i in range(images.size()):
		var at: Vector2i = Vector2i((i % cols) * fw, (i / cols) * fh)
		atlas.blit_rect(images[i], Rect2i(0, 0, fw, fh), at)
		uvs.append(Vector2(at) / size)

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(float(fw) * PX, float(fh) * PX)
	var centre_y: float = quad.size.y * 0.5 - (foot_px - UNIT_FOOT_PX) * PX
	quad.center_offset = Vector3(0.0, centre_y, 0.0)
	var shader: Shader = Shader.new()
	shader.code = SHADER_CODE
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("atlas", ImageTexture.create_from_image(atlas))
	material.set_shader_parameter("frame_uv", Vector2(float(fw), float(fh)) / size)
	material.set_shader_parameter("depth_bias", UnitRenderer.DEPTH_BIAS)
	material.set_shader_parameter("centre_y", centre_y)
	quad.material = material

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = START_SLOTS
	mm.visible_instance_count = 0
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.name = "Animals_%s" % kind
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

	var blobs: MultiMesh = MultiMesh.new()
	blobs.transform_format = MultiMesh.TRANSFORM_3D
	var b: float = float(BLOB_SIZE.get(kind, 0.8))
	blobs.mesh = UnitRenderer.make_blob_mesh(Vector2(b, b))
	blobs.instance_count = START_SLOTS
	blobs.visible_instance_count = 0
	var blob_node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	blob_node.name = "AnimalBlobs_%s" % kind
	blob_node.multimesh = blobs
	blob_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(blob_node)
	return {"mm": mm, "blobs": blobs, "uvs": uvs, "table": table, "slots": [] as Array[Animal]}


func _register(a: Animal) -> void:
	var k: Dictionary = _kinds[a.sprite_kind()]
	var slots: Array[Animal] = k.slots
	if slots.size() >= (k.mm as MultiMesh).instance_count:
		_grow(k)
	a._render_slot = slots.size()
	a._render_kind = a.sprite_kind()
	slots.append(a)
	a._render_pos = Vector3.INF
	a._render_frame = -1
	a._render_hidden = false
	(k.mm as MultiMesh).visible_instance_count = slots.size()
	(k.blobs as MultiMesh).visible_instance_count = slots.size()


## Twice the instances for a kind. Setting the count empties the buffers: every animal of
## the kind is written again in the next _process.
func _grow(k: Dictionary) -> void:
	var count: int = (k.mm as MultiMesh).instance_count * 2
	for mesh: MultiMesh in [k.mm, k.blobs]:
		mesh.instance_count = count
	for b: Animal in k.slots:
		b._render_pos = Vector3.INF
		b._render_frame = -1
		b._render_hidden = false


## Frees `a`'s slot: the last animal of the kind moves into it.
func _unregister(a: Animal) -> void:
	if a._render_slot < 0 or not _kinds.has(a._render_kind):
		a._render_slot = -1
		return
	var k: Dictionary = _kinds[a._render_kind]
	var slots: Array[Animal] = k.slots
	var slot: int = a._render_slot
	var last: Animal = slots[slots.size() - 1]
	slots[slot] = last
	slots.remove_at(slots.size() - 1)
	if last != a:
		last._render_slot = slot
		last._render_pos = Vector3.INF   # rewrite its transform and frame into the slot
		last._render_frame = -1
		last._render_hidden = false
	a._render_slot = -1
	(k.mm as MultiMesh).visible_instance_count = slots.size()
	(k.blobs as MultiMesh).visible_instance_count = slots.size()


func _process(_delta: float) -> void:
	if manager == null or _kinds.is_empty():
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var basis: Basis = camera.global_transform.basis
	var cam_forward: Vector3 = -basis.z
	var cam_right: Vector3 = basis.x
	var now_ms: int = Time.get_ticks_msec()
	var fog: FogOfWar = FogOfWar.active
	if fog != null and not fog.enabled:
		fog = null
	for a in manager.animals:
		if not _kinds.has(a.sprite_kind()):
			continue
		if a._render_slot >= 0 and a._render_kind != a.sprite_kind():
			_unregister(a)   # a young stag grew its antlers
		if a._render_slot < 0:
			_register(a)
			if a._render_slot < 0:
				continue
		var k: Dictionary = _kinds[a.sprite_kind()]
		var mm: MultiMesh = k.mm
		var blobs: MultiMesh = k.blobs
		var slot: int = a._render_slot
		if fog != null and not fog.sees_animal(fog.player_tribe, a.position):
			if not a._render_hidden:
				a._render_hidden = true
				var zero: Transform3D = Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO)
				mm.set_instance_transform(slot, zero)
				blobs.set_instance_transform(slot, zero)
			continue
		if a._render_hidden:
			a._render_hidden = false
			a._render_pos = Vector3.INF
		var pos: Vector3 = a.position + Vector3(0.0, a.lift, 0.0)
		var size: float = snappedf(a.size_scale(), 0.02)
		var blob: float = 0.0 if a.is_corpse() else size   # a corpse lies flat: no blob
		if pos != a._render_pos or size != a._render_size or blob != a._render_blob:
			a._render_pos = pos
			a._render_blob = blob
			if size != a._render_size:
				a._render_size = size
				a._render_frame = -1   # the size rides in the custom data
			mm.set_instance_transform(slot, Transform3D(Basis.IDENTITY, pos))
			# The blob stays on the ground under a thrown animal (its shadow shows the height).
			blobs.set_instance_transform(slot, Transform3D(Basis.IDENTITY.scaled(Vector3(blob, 1.0, blob)),
				Vector3(a.position.x, a.position.y + UnitRenderer.BLOB_Y, a.position.z)))
		var table: Dictionary = k.table
		var anim: StringName = a.anim_name()
		if not table.has(anim):
			anim = Animal.ANIM_EAT
		var view: int = Unit.view_index(a.facing, cam_forward, cam_right)
		var info: Array = (table[anim] as Array)[view]
		var phase: int = (a.id * 7919) % PHASE_SPREAD_MS
		var elapsed: float = float(now_ms - a.anim_start_ms + phase) * 0.001
		var frame: int = int(elapsed * float(info[2]) * a.anim_rate()) % int(info[1])
		if a.guide and not a.is_moving():
			frame = GUIDE_STAND_FRAME
		if anim == Animal.ANIM_ATTACK:   # one blow from its start, no phase, held at the end
			frame = mini(int(float(now_ms - a.anim_start_ms) * 0.001 * float(info[2])), int(info[1]) - 1)
		var global_frame: int = int(info[0]) + frame
		if global_frame == a._render_frame:
			continue
		var fresh: bool = a._render_frame < 0   # a new slot: its colour is still unset
		a._render_frame = global_frame
		var uv: Vector2 = (k.uvs as PackedVector2Array)[global_frame]
		var roll: float = -1.0 if anim in ROLLED_ANIMS else 0.0
		if a.plague != a._render_tint or fresh:
			a._render_tint = a.plague
			mm.set_instance_color(slot, TINT_PLAGUE if a.plague else TINT_WILD)
		mm.set_instance_custom_data(slot, Color(uv.x, uv.y, roll, a._render_size))
