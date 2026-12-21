class_name BuildingWorkFx extends Node3D

## Work effects of a building model (user spec 2026-12-11): smoke from the chimney,
## sparks at the anvil, flames in the fire bowls ... while the building is WORKING
## and manned (Building.is_working(): a hut bringing forth braves, a camp with a
## trainee inside, a forester growing trees, a workshop building a vehicle).
##
## Where the effects sit comes with the model: assets/models/buildings/
## <kind>_effekte.json, written by tools/gebaeude/gebaeude_bauen.py (effekt() next
## to the chimney, bowl or seedbed it belongs to). A kind without that file — and
## every placeholder building — has no effects.
##
## Drawing: one MultiMesh of billboard quads per effect kind (and colour), moved
## entirely by shaders/building_work_fx.gdshaderinc from TIME. Nothing ticks per
## frame; this node only opens and closes the shader's `gate` when the work starts
## or stops, over one particle life, so a smoke column grows out of the chimney
## and drifts away instead of popping. No randf() (render paths keep the test RNG
## stream untouched): phases and seeds are hashed from the building's `salt`.

## Seconds the effects keep running after the work stopped — bridges the gap
## between two trainees or two plants, which would otherwise flicker.
const LINGER: float = 2.0
## Shift of a particle by the end of its life, per unit of the kind's "wind"
## (world space, metres): all smoke of the map leans the same way.
const WIND: Vector3 = Vector3(0.55, 0.0, -0.25)

const MIX_SHADER: Shader = preload("res://shaders/building_work_fx_mix.gdshader")
const ADD_SHADER: Shader = preload("res://shaders/building_work_fx_add.gdshader")

## Look of every effect kind ("art" in the JSON). count = quads per emitter; the
## other keys are the shader uniforms of the same name (wind = factor on WIND).
## Sizes are tuned for the default zoom, where a building is 100-150 px wide: a
## puff has to reach about a metre to read as smoke there.
const KINDS: Dictionary = {
	"rauch": {
		"add": false, "shape": 0, "count": 12, "life": 5.0, "rise": 3.2, "ease": 0.85,
		"size_a": 0.38, "size_b": 1.3, "spread": 0.04, "drift": 0.3, "wind": 1.0,
		"color_a": Color(0.23, 0.22, 0.21, 0.9), "color_b": Color(0.62, 0.61, 0.6, 0.55),
	},
	"staub": {
		"add": false, "shape": 0, "count": 6, "life": 1.7, "rise": 0.55, "ease": 0.6,
		"fall": 0.15, "size_a": 0.25, "size_b": 0.9, "spread": 0.22, "drift": 0.55,
		"wind": 0.25, "bursts": 2.0,
		"color_a": Color(0.7, 0.6, 0.42, 0.8), "color_b": Color(0.8, 0.73, 0.58, 0.4),
	},
	"blatt": {
		"add": false, "shape": 3, "count": 7, "life": 3.4, "rise": 1.3, "ease": 0.8,
		"fall": 0.35, "size_a": 0.2, "size_b": 0.16, "spread": 0.32, "drift": 0.6,
		"wind": 0.9, "spin": 1.5,
		"color_a": Color(0.3, 0.55, 0.16, 1.0), "color_b": Color(0.56, 0.62, 0.22, 0.8),
	},
	"funken": {
		"add": true, "shape": 1, "count": 7, "life": 1.0, "rise": 1.25, "ease": 0.55,
		"fall": 0.55, "size_a": 0.1, "size_b": 0.04, "spread": 0.05, "drift": 0.55,
		"wind": 0.15, "bursts": 2.0,
		"color_a": Color(1.0, 0.8, 0.38, 1.0), "color_b": Color(1.0, 0.3, 0.05, 0.0),
	},
	"flamme": {
		"add": true, "shape": 2, "count": 5, "life": 0.75, "rise": 0.5, "ease": 0.8,
		"size_a": 0.55, "size_b": 0.2, "spread": 0.07, "drift": 0.06, "wind": 0.1,
		"color_a": Color(1.0, 0.7, 0.22, 0.85), "color_b": Color(1.0, 0.24, 0.04, 0.0),
	},
	"licht": {
		"add": true, "shape": 4, "count": 8, "life": 3.6, "rise": 1.5, "ease": 0.9,
		"size_a": 0.36, "size_b": 0.14, "spread": 0.2, "drift": 0.45, "wind": 0.3,
		"color_a": Color(1.0, 0.85, 0.45, 1.0), "color_b": Color(1.0, 0.85, 0.45, 0.0),
	},
	# Coloured light falling out of a church window (temple, user spec 2026-12-20
	# evening): big soft glows that drift a little outwards and sink, slowly, in the
	# colour of the glass ("farbe" in the JSON) — calm, not rising like embers.
	"glanz": {
		"add": true, "shape": 4, "count": 5, "life": 4.5, "rise": 0.12, "ease": 1.0,
		"fall": 0.45, "size_a": 0.6, "size_b": 0.3, "spread": 0.05, "drift": 0.4, "wind": 0.0,
		"color_a": Color(1.0, 0.9, 0.6, 0.75), "color_b": Color(1.0, 0.9, 0.6, 0.0),
	},
}

static var _data_cache: Dictionary = {}   # kind -> Array of emitters ([] = none)
static var _mat_cache: Dictionary = {}    # "art|colour" -> ShaderMaterial
static var _quad: QuadMesh = null

## One per effect kind and colour: {inst: MultiMeshInstance3D, life: float, tween: Tween}.
var _groups: Array[Dictionary] = []
var _running: bool = false
var _linger: float = 0.0


static func has_effects(p_kind: StringName) -> bool:
	return not _data(p_kind).is_empty()


static func _data(p_kind: StringName) -> Array:
	if p_kind == &"":
		return []
	if not _data_cache.has(p_kind):
		var d: Dictionary = AssetLibrary.json("models/buildings/%s_effekte.json" % p_kind)
		var list: Array = []
		for e in d.get("effekte", []):
			if e is Dictionary and KINDS.has(e.get("art", "")) and e.get("ort") is Array \
					and (e["ort"] as Array).size() == 3:
				list.append(e)
		_data_cache[p_kind] = list
	return _data_cache[p_kind]


## The effects of a building kind; null when its model ships none. `salt` (any
## number that differs between buildings) shifts the phases, so twenty huts do not
## puff in step.
static func create(p_kind: StringName, salt: int) -> BuildingWorkFx:
	var data: Array = _data(p_kind)
	if data.is_empty():
		return null
	var fx: BuildingWorkFx = BuildingWorkFx.new()
	fx.name = "WorkFx"
	var by_key: Dictionary = {}   # material key -> Array of emitters
	for e in data:
		var key: String = _key(e)
		if not by_key.has(key):
			by_key[key] = []
		by_key[key].append(e)
	var index: int = 0
	for key in by_key:
		fx._add_group(key, by_key[key], salt + index * 977)
		index += 1
	return fx


static func _key(e: Dictionary) -> String:
	var c: Variant = e.get("farbe")
	if c is Array and (c as Array).size() == 3:
		return "%s|%.3f,%.3f,%.3f" % [e["art"], float(c[0]), float(c[1]), float(c[2])]
	return e["art"]


static func _material(key: String, e: Dictionary) -> ShaderMaterial:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var k: Dictionary = KINDS[e["art"]]
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = ADD_SHADER if k["add"] else MIX_SHADER
	mat.render_priority = 1
	for param in ["life", "rise", "ease", "fall", "size_a", "size_b", "spread", "drift",
			"shape", "bursts", "spin", "color_a", "color_b"]:
		if k.has(param):
			mat.set_shader_parameter(param, k[param])
	mat.set_shader_parameter("wind", WIND * float(k.get("wind", 0.0)))
	var c: Variant = e.get("farbe")
	if c is Array and (c as Array).size() == 3:
		var col: Color = Color(float(c[0]), float(c[1]), float(c[2]))
		mat.set_shader_parameter("color_a", Color(col, (k["color_a"] as Color).a))
		mat.set_shader_parameter("color_b", Color(col, (k["color_b"] as Color).a))
	_mat_cache[key] = mat
	return mat


func _add_group(key: String, emitters: Array, salt: int) -> void:
	var k: Dictionary = KINDS[emitters[0]["art"]]
	var per: int = int(k["count"])
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _quad
	mm.instance_count = per * emitters.size()
	# How far a particle can get from its emitter (per unit of strength).
	var reach_up: float = float(k["rise"]) + float(k["size_b"])
	var reach_side: float = float(k["spread"]) + float(k["drift"]) * 1.4 \
		+ WIND.length() * float(k.get("wind", 0.0)) + maxf(float(k["size_a"]), float(k["size_b"]))
	var box: AABB = AABB()
	for ei in range(emitters.size()):
		var e: Dictionary = emitters[ei]
		var pos: Vector3 = Vector3(float(e["ort"][0]), float(e["ort"][1]), float(e["ort"][2]))
		var strength: float = maxf(float(e.get("staerke", 1.0)), 0.05)
		var xf: Transform3D = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * strength), pos)
		var shift: float = _hash(salt + ei * 131, 0.0)
		for i in range(per):
			var n: int = ei * per + i
			mm.set_instance_transform(n, xf)
			mm.set_instance_custom_data(n, Color(
				fposmod((float(i) + 0.6 * _hash(salt + n, 1.0)) / float(per) + shift, 1.0),
				_hash(salt + n, 2.0), _hash(salt + n, 3.0), _hash(salt + n, 4.0)))
		var e_box: AABB = AABB(
			pos - Vector3(reach_side, float(k.get("fall", 0.0)) + reach_side, reach_side) * strength,
			Vector3(reach_side * 2.0, reach_up + float(k.get("fall", 0.0)) + reach_side,
				reach_side * 2.0) * strength)
		box = e_box if ei == 0 else box.merge(e_box)
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = "Fx_" + String(emitters[0]["art"])
	inst.multimesh = mm
	inst.material_override = _material(key, emitters[0])
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The motion happens in the shader; the instances all sit on their emitters.
	inst.custom_aabb = box
	inst.visible = false
	add_child(inst)
	_groups.append({"inst": inst, "life": float(k["life"]), "tween": null})


## Called every building tick: `working` starts the effects at once; they stop
## LINGER seconds after the last working tick.
func set_working(working: bool, delta: float) -> void:
	if working:
		_linger = LINGER
		if not _running:
			_start()
	elif _running:
		_linger -= delta
		if _linger <= 0.0:
			_stop()


func is_running() -> bool:
	return _running


func _start() -> void:
	if not is_inside_tree():
		return
	_running = true
	for g in _groups:
		var inst: MultiMeshInstance3D = g["inst"]
		_kill_tween(g)
		inst.visible = true
		# Only particles born from now on: the column grows out of its emitter.
		var tw: Tween = create_tween()
		tw.tween_method(_set_gate.bind(inst), 0.0, 1.06, float(g["life"]) * 1.06)
		tw.tween_callback(_set_gate.bind(2.0, inst))
		g["tween"] = tw


func _stop() -> void:
	_running = false
	if not is_inside_tree():
		for g in _groups:
			(g["inst"] as MultiMeshInstance3D).visible = false
		return
	for g in _groups:
		var inst: MultiMeshInstance3D = g["inst"]
		_kill_tween(g)
		# Nothing new is born; what is in the air rises on and fades.
		var tw: Tween = create_tween()
		tw.tween_method(_set_gate.bind(inst), -0.001, -1.06, float(g["life"]) * 1.06)
		tw.tween_callback(inst.set_visible.bind(false))
		g["tween"] = tw


func _kill_tween(g: Dictionary) -> void:
	var tw: Tween = g["tween"]
	if tw != null and tw.is_valid():
		tw.kill()
	g["tween"] = null


func _set_gate(value: float, inst: MultiMeshInstance3D) -> void:
	inst.set_instance_shader_parameter(&"gate", value)


## Stateless 0..1 hash (no randf(), see class doc).
static func _hash(i: int, salt: float) -> float:
	return fposmod(sin(float(i % 100003) * 12.9898 + salt * 78.233) * 43758.5453, 1.0)
