class_name SpringFall extends Node3D

## The animated waterfall of a mountain spring (user request 2026-12-23, campaign I.4): the
## brook comes out of the rock, drops over a ledge and then into the pool the river starts
## from. Look only, like the props: no collision, nothing in the save game, no tick (all
## movement is in the shaders).
##
## Parts: the WATER (one ribbon along a profile, spring_water.gdshader), FOAM where it
## strikes (spring_foam), SPRAY over both places (spring_mist, one MultiMesh) and BOULDERS
## (the ground decor's stones, larger) that break the water's straight edges.
##
## The profile and the rock behind it belong to the world (WorldFurtwacht.WATER_PROFILE):
## Vector3(metres along the way of the water, height, half width).

const WATER_SHADER: Shader = preload("res://shaders/spring_water.gdshader")
const FOAM_SHADER: Shader = preload("res://shaders/spring_foam.gdshader")
const MIST_SHADER: Shader = preload("res://shaders/spring_mist.gdshader")
const STONE_MODEL: String = "models/decor/stones.glb"

## The ribbon is cut this fine along the water and across it (metres / pieces).
const STEP: float = 0.3
const ACROSS: int = 10
## The middle of the fall stands out this far before its sides (metres).
const BELLY: float = 0.35
const MIST: int = 22
const DROPS: int = 40

## Kept for the tests: the points of the smoothed profile.
var profile: PackedVector3Array = PackedVector3Array()

var _origin: Vector3 = Vector3.ZERO   # the lip on the map, height 0
var _along: Vector3 = Vector3.FORWARD
var _side: Vector3 = Vector3.RIGHT


## `lip`: where the profile's 0 lies on the map; `dir`: the way the water falls; `steps`: the
## feet of the two drops as [metres along, height, radius of the foam, mist share].
static func create(points: Array[Vector3], lip: Vector2, dir: Vector2, steps: Array,
		boulders: Array[Vector4], look: WorldLook) -> SpringFall:
	var fall: SpringFall = SpringFall.new()
	fall.name = "SpringFall"
	fall._origin = Vector3(lip.x, 0.0, lip.y)
	fall._along = Vector3(dir.x, 0.0, dir.y).normalized()
	var across: Vector2 = dir.orthogonal().normalized()
	fall._side = Vector3(across.x, 0.0, across.y)
	fall.profile = smooth_profile(points)
	fall._add_water(steps, look)
	for entry in steps:
		fall._add_foam(entry)
	fall._add_spray(steps)
	fall._add_boulders(boulders)
	return fall


## The profile as a curve through its points, cut every STEP metres of water.
static func smooth_profile(points: Array[Vector3]) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for i in range(points.size() - 1):
		var a: Vector3 = points[maxi(i - 1, 0)]
		var b: Vector3 = points[i]
		var c: Vector3 = points[i + 1]
		var e: Vector3 = points[mini(i + 2, points.size() - 1)]
		var n: int = maxi(1, int(ceil(Vector2(c.x - b.x, c.y - b.y).length() / STEP)))
		for k in range(n):
			var t: float = float(k) / float(n)
			var p: Vector3 = b.cubic_interpolate(c, a, e, t)
			p.y = clampf(p.y, c.y, b.y)   # never uphill
			out.append(p)
	out.append(points[-1])
	return out


func _at(along: float, height: float, side: float) -> Vector3:
	return _origin + _along * along + _side * side + Vector3.UP * height


func _add_water(steps: Array, look: WorldLook) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run: float = 0.0
	for i in range(profile.size()):
		var p: Vector3 = profile[i]
		var before: Vector3 = profile[maxi(i - 1, 0)]
		var after: Vector3 = profile[mini(i + 1, profile.size() - 1)]
		run += Vector2(p.x - before.x, p.y - before.y).length()
		var way: Vector2 = Vector2(after.x - before.x, after.y - before.y).normalized()
		var steep: float = smoothstep(0.25, 0.85, -way.y)
		var foam: float = 0.0
		for entry in steps:
			var gap: float = Vector2(p.x - float(entry[0]), p.y - float(entry[1])).length()
			foam = maxf(foam, 1.0 - smoothstep(0.4, 2.2, gap))
		var normal: Vector3 = (_along * -way.y + Vector3.UP * way.x).normalized()
		for k in range(ACROSS + 1):
			var u: float = float(k) / float(ACROSS) * 2.0 - 1.0
			var out: float = BELLY * steep * (1.0 - u * u)
			st.set_normal(normal)
			st.set_uv(Vector2(u, run))
			st.set_color(Color(steep, foam, 0.0))
			st.add_vertex(_at(p.x + out, p.y, u * p.z))
	for i in range(profile.size() - 1):
		for k in range(ACROSS):
			var a: int = i * (ACROSS + 1) + k
			var b: int = a + ACROSS + 1
			for index in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(index)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = WATER_SHADER
	if look != null:
		mat.set_shader_parameter("deep", look.water_deep)
		mat.set_shader_parameter("crest", look.water_crest)
	_add_part("Water", st.commit(), mat)


func _add_foam(entry: Array) -> void:
	var r: float = float(entry[2])
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1),
			Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		st.set_normal(Vector3.UP)
		st.set_uv(corner)
		st.add_vertex(_at(float(entry[0]) + corner.y * r, float(entry[1]) + 0.12, corner.x * r))
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = FOAM_SHADER
	mat.render_priority = 1
	_add_part("Foam", st.commit(), mat)


func _add_spray(steps: Array) -> void:
	var quad: QuadMesh = QuadMesh.new()
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = MIST_SHADER
	mat.render_priority = 2
	quad.material = mat
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = (MIST + DROPS) * steps.size()
	var n: int = 0
	for s in range(steps.size()):
		var entry: Array = steps[s]
		for i in range(MIST + DROPS):
			var drop: bool = i >= MIST
			var width: float = float(entry[2]) * 0.55
			var side: float = (GroundDecor.hash01(i, 1, 60 + s) * 2.0 - 1.0) * width
			var ahead: float = (GroundDecor.hash01(i, 2, 60 + s) - 0.3) * 1.6
			mm.set_instance_transform(n, Transform3D(Basis(),
				_at(float(entry[0]) + ahead, float(entry[1]) + 0.25, side)))
			var life: float = lerpf(0.6, 1.1, GroundDecor.hash01(i, 3, 60 + s)) if drop \
				else lerpf(2.6, 4.6, GroundDecor.hash01(i, 3, 60 + s))
			# A step with less mist leaves some of its puffs out (life 0: never seen).
			var shown: bool = GroundDecor.hash01(i, 5, 60 + s) < float(entry[3])
			mm.set_instance_custom_data(n, Color(GroundDecor.hash01(i, 4, 60 + s), life,
				1.0 if drop else 0.0, GroundDecor.hash01(i, 6, 60 + s)))
			if not shown:
				mm.set_instance_transform(n, Transform3D(Basis(), _origin - Vector3.UP * 50.0))
			n += 1
	# The puffs leave their places in the shader: a box around all of it keeps them drawn.
	mm.custom_aabb = AABB(_origin + Vector3(-22.0, -4.0, -22.0), Vector3(44.0, 34.0, 44.0))
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = "Spray"
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)


## Boulders: Vector4(metres along, height of the middle, metres to the side, size).
func _add_boulders(list: Array[Vector4]) -> void:
	var model: Node3D = AssetLibrary.instantiate_model(STONE_MODEL)
	if model == null:
		return
	var kinds: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	for i in range(list.size()):
		var b: Vector4 = list[i]
		var inst: MeshInstance3D = MeshInstance3D.new()
		inst.name = "Boulder%d" % i
		inst.mesh = (kinds[i % kinds.size()] as MeshInstance3D).mesh
		var turn: Basis = Basis(Vector3.UP, GroundDecor.hash01(i, 1, 77) * TAU) \
			* Basis(Vector3.RIGHT, (GroundDecor.hash01(i, 2, 77) - 0.5) * 0.7)
		var box: AABB = inst.mesh.get_aabb()
		var size: float = b.w / maxf(box.get_longest_axis_size(), 0.01)
		inst.transform = Transform3D(turn.scaled(Vector3.ONE * size), _at(b.x, b.y, b.z))
		inst.transform.origin -= inst.transform.basis * box.get_center()
		add_child(inst)
	model.free()


func _add_part(title: String, mesh: Mesh, mat: Material) -> void:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = title
	inst.mesh = mesh
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
