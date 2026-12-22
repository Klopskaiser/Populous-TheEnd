class_name CagedFigure extends MeshInstance3D

## One figure of a unit's sprite sheets that is NOT a unit (2026-12-22): the prisoners in
## a PrisonCage, the werewolf in the cage wagon. Look only, no simulation. Same quad,
## shader and height as the units of UnitRenderer, so bars in front of it cover it
## and bars behind it do not; always the front view.

## kind + anim -> {"frames": Array[Texture2D], "masks": Array[Texture2D], "fps": float}
static var _cache: Dictionary = {}
static var _shader: Shader = null

var kind: StringName = &"brave"
var tint: Color = Color.WHITE
var _anim: Dictionary = {}
var _time: float = 0.0
var _shown: int = -1
var _material: ShaderMaterial = null


## `size`: drawing size next to a unit's (Unit.sprite_scale; the shaman
## Balance.SHAMAN_SPRITE_SCALE). `phase` shifts the animation, so a group does not move in step.
static func create(p_kind: StringName, anim: StringName, p_tint: Color, size: float = 1.0,
		phase: float = 0.0) -> CagedFigure:
	var f: CagedFigure = CagedFigure.new()
	f.name = "Figure_%s" % p_kind
	f.kind = p_kind
	f.tint = p_tint
	f._time = phase
	f._build(size)
	f.play(anim)
	return f


func _build(size: float) -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var w: float = UnitRenderer.SPRITE_WORLD_W * size
	var h: float = UnitRenderer.SPRITE_WORLD_H * size
	# The shader takes the tribe colour from the vertex colour.
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
		st.set_color(tint)
		st.set_uv(Vector2(corner.x, 1.0 - corner.y))
		st.add_vertex(Vector3((corner.x - 0.5) * w, corner.y * h, 0.0))
	mesh = st.commit()
	custom_aabb = AABB(Vector3(-h, -h, -h), Vector3(h, h, h) * 2.0)
	if _shader == null:
		_shader = Shader.new()
		_shader.code = UnitRenderer.SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = _shader
	_material.set_shader_parameter("frame_uv", Vector2.ONE)
	_material.set_shader_parameter("depth_bias", UnitRenderer.DEPTH_BIAS)
	_material.set_shader_parameter("elevation_gain", UnitRenderer.ELEVATION_GAIN)
	_material.set_shader_parameter("lie_geom", Vector3(h * 0.5, w * 0.5, 0.0))
	material_override = _material


func play(anim: StringName) -> void:
	_anim = _frames_of(kind, anim)
	_shown = -1
	_show_frame()


func _process(delta: float) -> void:
	_time += delta
	_show_frame()


func _show_frame() -> void:
	var frames: Array = _anim.get("frames", [])
	if frames.is_empty() or _material == null:
		return
	var i: int = int(_time * float(_anim["fps"])) % frames.size()
	if i == _shown:
		return
	_shown = i
	_material.set_shader_parameter("atlas", frames[i])
	_material.set_shader_parameter("tint_mask", (_anim["masks"] as Array)[i])


static func _frames_of(p_kind: StringName, anim: StringName) -> Dictionary:
	var key: String = "%s/%s" % [p_kind, anim]
	if _cache.has(key):
		return _cache[key]
	var manifest: Dictionary = AssetLibrary.json("units/%s/manifest.json" % p_kind)
	var sheet: Dictionary = UnitSpriteLibrary._slice_sheet(p_kind, anim, manifest)
	var images: Array[Image] = UnitSpriteLibrary._portrait_slot(sheet,
		UnitSpriteLibrary.base_kind(p_kind), anim)
	var mask_images: Array = (sheet["masks"] as Dictionary).get(0, []) if not sheet.is_empty() else []
	var frames: Array[Texture2D] = []
	var masks: Array[Texture2D] = []
	for i in range(images.size()):
		frames.append(ImageTexture.create_from_image(images[i]))
		masks.append(ImageTexture.create_from_image(mask_images[i]) if i < mask_images.size()
			else UnitSpriteLibrary.white_mask_texture())
	var out: Dictionary = {"frames": frames, "masks": masks,
		"fps": float(sheet["fps"]) if not sheet.is_empty() else PlaceholderSprites._anim_fps(anim)}
	_cache[key] = out
	return out
