extends Node3D

## Trailer: eine Scheibenwelt, die gross wirkt: gemalte Kuesten, Gebirge und Wolkenwirbel statt der kleinen
## Haeuser und Baeume aus dem Kampagnenmenue (DiscPlanet). Radius 6 wie dort. Karten: welten_malen.py.

const RADIUS: float = 6.0
const RINGE: int = 150
const TEILE: int = 384
const LUFT: Dictionary = {
	"furtwacht": Color(0.36, 0.62, 1.0), "perlgrund": Color(0.40, 0.88, 1.0), "glutpfad": Color(1.0, 0.36, 0.14),
	"stillwinkel": Color(0.95, 0.66, 0.92), "kahle_hoehe": Color(0.70, 0.80, 1.0), "spiegelmoor": Color(0.68, 0.38, 1.0),
	"hochhorst": Color(0.98, 0.88, 0.60), "nebeltal": Color(0.62, 0.78, 0.95),
}

var schein: MeshInstance3D = null
var _dreh: Node3D = Node3D.new()
var _stoffe: Array[ShaderMaterial] = []


static func bild(pfad: String) -> ImageTexture:
	var i: Image = Image.load_from_file(pfad)
	i.generate_mipmaps()
	return ImageTexture.create_from_image(i)


func bauen(name: String, karten: String, licht: Vector3, mit_schein: bool = true) -> void:
	add_child(_dreh)
	var luft: Color = LUFT[name]
	var glut: float = 1.0 if name == "glutpfad" else 0.0
	var farbe: ImageTexture = bild("%s/%s_farbe.png" % [karten, name])
	var form: ImageTexture = bild("%s/%s_form.png" % [karten, name])
	var wolken: ImageTexture = bild("%s/%s_wolken.png" % [karten, name])
	var allen: Dictionary = {"licht": licht, "luft": luft, "glut": glut}
	_setzen(_scheibe(), _stoff("welt_boden", allen.merged({"farbe": farbe, "form": form, "wolken": wolken})), 0.0, 0)
	_setzen(_unten(hash(name)), _stoff("welt_fels", allen.merged({"fels": Color(0.34, 0.28, 0.24).lerp(luft, 0.12) if glut == 0.0 else Color(0.22, 0.11, 0.08)})), 0.0, 0)
	_setzen(_fall(farbe.get_image()), _stoff("welt_fall", {"glut": glut, "wasser": Color(0.72, 0.87, 1.0).lerp(luft, 0.25) if glut == 0.0 else Color(1.0, 0.36, 0.06)}), 0.0, 1)
	var platte: ArrayMesh = _scheibe(40)
	var ton: Color = Color.WHITE.lerp(luft, 0.10) if glut == 0.0 else Color(0.62, 0.50, 0.46)
	for i in range(6):
		var stufe: float = i / 4.0 if i < 5 else 2.0
		_setzen(platte, _stoff("welt_wolken", {"wolken": wolken, "ton": ton, "licht": licht, "stufe": stufe}), 0.17 + 0.026 * i + (0.08 if i == 5 else 0.0), 2 + i)
	var kuppel: SphereMesh = SphereMesh.new()
	kuppel.radius = RADIUS * 1.012
	kuppel.height = RADIUS * 1.012
	kuppel.is_hemisphere = true
	kuppel.radial_segments = 128
	kuppel.rings = 48
	var huelle: MeshInstance3D = _setzen(kuppel, _stoff("welt_luft", {"luft": luft, "licht": licht, "kraft": 0.55}), 0.0, 9)
	huelle.scale = Vector3(1.0, 0.16, 1.0)
	if not mit_schein: return
	var planet: GDScript = load("res://scripts/ui/campaign/disc_planet.gd")
	schein = MeshInstance3D.new()
	schein.mesh = planet.glow_quad(RADIUS * 3.3)
	var hauch: ShaderMaterial = planet.glow_material(luft, 0.10, 1.8)
	hauch.set_shader_parameter("push", RADIUS * 1.6)
	hauch.render_priority = -2
	schein.material_override = hauch
	schein.sorting_offset = -5.0
	add_child(schein)


func drehen(winkel: float, zeit: float) -> void:
	_dreh.rotation.y = winkel
	for s in _stoffe:
		s.set_shader_parameter("ziehen", zeit * 0.0006)


func _stoff(name: String, werte: Dictionary) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(get_script().resource_path.get_base_dir().path_join(name + ".gdshader"))
	for k in werte:
		mat.set_shader_parameter(k, werte[k])
	_stoffe.append(mat)
	return mat


func _setzen(mesh: Mesh, mat: ShaderMaterial, hoch: float, rang: int) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position.y = hoch
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.extra_cull_margin = 1.0
	inst.sorting_offset = rang * 0.001
	mat.render_priority = rang
	_dreh.add_child(inst)
	return inst


func _netz(punkte: PackedVector3Array, reihen: int, normalen: PackedVector3Array, uvs: PackedVector2Array, farben: PackedColorArray) -> ArrayMesh:
	var index: PackedInt32Array = PackedInt32Array()
	var breit: int = TEILE + 1
	for r in range(reihen):
		for s in range(TEILE):
			var a: int = r * breit + s
			index.append_array([a, a + 1, a + breit, a + 1, a + breit + 1, a + breit])
	var felder: Array = []
	felder.resize(Mesh.ARRAY_MAX)
	felder[Mesh.ARRAY_VERTEX] = punkte
	felder[Mesh.ARRAY_NORMAL] = normalen
	felder[Mesh.ARRAY_TEX_UV] = uvs
	if not farben.is_empty():
		felder[Mesh.ARRAY_COLOR] = farben
	felder[Mesh.ARRAY_INDEX] = index
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, felder)
	return mesh


func _scheibe(ringe: int = RINGE) -> ArrayMesh:
	var p: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var u: PackedVector2Array = PackedVector2Array()
	for r in range(ringe + 1):
		for s in range(TEILE + 1):
			var a: float = TAU * s / TEILE
			p.append(Vector3(cos(a), 0, sin(a)) * RADIUS * r / ringe)
			n.append(Vector3.UP)
			u.append(Vector2(float(s) / TEILE, float(r) / ringe))
	return _netz(p, ringe, n, u, PackedColorArray())


func _unten(saat: int) -> ArrayMesh:
	var rau: FastNoiseLite = FastNoiseLite.new()
	rau.seed = saat & 0xffff
	rau.frequency = 0.55
	rau.fractal_octaves = 5
	const STUFEN: int = 60
	var p: PackedVector3Array = PackedVector3Array()
	var u: PackedVector2Array = PackedVector2Array()
	for l in range(STUFEN + 1):
		var t: float = float(l) / STUFEN
		for s in range(TEILE + 1):
			var a: float = TAU * (s % TEILE) / TEILE
			var d: Vector3 = Vector3(cos(a), 0, sin(a))
			var zack: float = rau.get_noise_3dv(Vector3(d.x * 5.0, t * 1.2, d.z * 5.0))
			var r: float = 0.992 * pow(1.0 - t, 0.62) * (1.0 + 0.30 * zack * sin(PI * minf(t * 1.6, 1.0)))
			var tief: float = -pow(t, 1.15) * 3.7 * (1.0 + 0.9 * zack * (1.0 - pow(t, 3.0)))
			p.append(d * r * RADIUS + Vector3(0, minf(tief, -0.02 * t), 0))
			u.append(Vector2(float(s) / TEILE, t))
	var n: PackedVector3Array = PackedVector3Array()
	var breit: int = TEILE + 1
	for l in range(STUFEN + 1):
		for s in range(breit):
			var links: Vector3 = p[l * breit + (s - 1 + TEILE) % TEILE]
			var rechts: Vector3 = p[l * breit + (s + 1) % TEILE]
			var auf: Vector3 = p[maxi(l - 1, 0) * breit + s]
			var ab: Vector3 = p[mini(l + 1, STUFEN) * breit + s]
			var q: Vector3 = (rechts - links).cross(auf - ab).normalized()
			var hier: Vector3 = p[l * breit + s]
			if q.dot(Vector3(hier.x, -1.0, hier.z)) < 0.0:
				q = -q
			n.append(q if q.length() > 0.1 else Vector3.DOWN)
	return _netz(p, STUFEN, n, u, PackedColorArray())


func _fall(farbe: Image) -> ArrayMesh:
	const STUFEN: int = 12
	var p: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var u: PackedVector2Array = PackedVector2Array()
	var c: PackedColorArray = PackedColorArray()
	var g: Vector2 = Vector2(farbe.get_size() - Vector2i.ONE)
	for l in range(STUFEN + 1):
		var t: float = float(l) / STUFEN
		for s in range(TEILE + 1):
			var a: float = TAU * s / TEILE
			var d: Vector3 = Vector3(cos(a), 0, sin(a))
			var nass: float = farbe.get_pixelv(Vector2i((Vector2(d.x, d.z) * 0.985 * 0.5 + Vector2(0.5, 0.5)) * g)).a
			p.append(d * RADIUS * (1.001 + 0.022 * sqrt(t)) + Vector3(0, -1.35 * t, 0))
			n.append(d)
			u.append(Vector2(float(s) / TEILE, t))
			c.append(Color(nass, 0, 0))
	return _netz(p, STUFEN, n, u, c)
