extends RefCounted

## Trailer Nr. 6: Holzwirtschaft am linken Ufer. Ein Restwald steht als dunkle Kante vor dem Berg, davor liegt der Kahlschlag mit Stuempfen,
## Staemmen, Schlagabraum und Poltern, darin Saegewerke (Modell aus dem Spiel). Waehrend des Fluges fallen vier Baeume, Techniker schlagen weiter.
## Alles haengt nur an der Bildzeit; gestreut wird mit festem Seed.

const Pflanzen: GDScript = preload("res://tools/trailer/pflanzen.gd")
const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const Werkplatz: GDScript = preload("res://tools/trailer/werkplatz.gd")
const GrosseWelt: GDScript = preload("res://tools/trailer/grosse_welt.gd")
const KARTEN: String = "D:/game/gymnastikschuh/einheiten/out/trailer/karten/"
const HOLZ: String = "D:/game/Populous-TheEnd/assets/models/buildings/sawmill_"
## Groesser als im Spiel (Wunsch des Nutzers): dort waeren es 2.3. Alle Abstaende um die Werke haengen an WUCHS.
const MUEHLE: float = 4.2
const WUCHS: float = MUEHLE / 2.3
## Saegewerke: x, z, Drehung in Grad, Ballen je Schornstein
const MUEHLEN: Array = [[-91.0, 13.0, 40.0, 10], [-105.0, -60.0, 34.0, 10], [-146.0, -22.0, 42.0, 10], [-112.0, -106.0, 28.0, 9], [107.0, -66.0, -50.0, 10]]
## Kante des Restwalds: z, x (westlich davon steht er)
const KANTE: Array[Vector2] = [Vector2(-260, -156), Vector2(-170, -131), Vector2(-150, -128), Vector2(-125, -138), Vector2(-90, -152), Vector2(-50, -164), Vector2(-10, -170), Vector2(40, -184), Vector2(140, -196)]
## Rueckewege (x, z)
const WEGE: Array = [
	[Vector2(-92, 62), Vector2(-112, 42), Vector2(-118, 16), Vector2(-121, -10), Vector2(-121, -34), Vector2(-130, -54), Vector2(-134, -78), Vector2(-135, -104), Vector2(-130, -128), Vector2(-128, -150)],
	[Vector2(-91, 34), Vector2(-104, 46)],
	[Vector2(-118, 16), Vector2(-140, 14), Vector2(-160, 20), Vector2(-190, 10)],
	[Vector2(-134, -78), Vector2(-152, -78), Vector2(-168, -84)],
	[Vector2(-108, -84), Vector2(-122, -82), Vector2(-134, -84)],
]
## Fallende Baeume: x, z, Beginn, Richtung in Grad (0 = nach +x, 90 = zur Kamera), Hoehe
const FALL: Array = [[-79.0, -8.0, 3.00, 300.0, 18.0], [-101.0, -29.0, 3.75, 196.0, 18.0], [-100.0, -126.0, 4.25, 22.0, 17.0], [80.0, -118.0, 5.90, 186.0, 15.0], [-84.0, 38.0, 2.65, 184.0, 19.0]]
const SOCKEL: float = 9.0
const FALLZEIT: float = 1.75
## Polter: x, z, Drehung in Grad, Staemme in der untersten Lage
const POLTER: Array = [
	[-108.0, 42.0, 10.0, 5], [-72.0, 34.0, -20.0, 4], [-129.0, 3.0, 25.0, 5], [-142.0, -60.0, 5.0, 5], [-84.0, -78.0, 15.0, 5], [-145.0, -96.0, 20.0, 5], [-86.0, -94.0, 0.0, 4], [-127.0, 31.0, 24.0, 5], [-153.0, 8.0, 28.0, 5], [-84.0, -24.0, -15.0, 5], [92.0, -44.0, -20.0, 5], [82.0, -54.0, -20.0, 4],
]
const DECKE: Rect2 = Rect2(-200, -190, 150, 280)

var _szene: SceneTree
var _r: RandomNumberGenerator = RandomNumberGenerator.new()
var _haufen: Dictionary = {}
var _steine: Dictionary = {}
var _baeume: Array = []
var _saegen: Array = []
var _leute: Array = []
var _staub: Array = []
var _gefaellt: Array = []     # liegende Staemme als [Anfang, Ende]; dort stehen weder Stuempfe noch Baeume
var _stuempfe: Dictionary = {}
var _rinde: StandardMaterial3D
var _matt: Shader = null
var _borke: StandardMaterial3D
var _schnitt: StandardMaterial3D
var _schnitt_oben: StandardMaterial3D     # liegt im blauen Streiflicht und braucht mehr


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	_r.seed = 611
	_rinde = _holz(KARTEN + "rinde.png", Color(1.25, 0.86, 0.66))
	_schnitt = _holz(HOLZ + "hirnholz.png", Color(1.35, 1.12, 0.92))
	_schnitt_oben = _holz(HOLZ + "hirnholz.png", Color(2.3, 1.85, 1.45))
	var roh: PackedFloat32Array = FileAccess.get_file_as_bytes(KARTEN + "glut_steine.bin").to_float32_array()
	for i in range(0, roh.size(), 6):
		var feld: Vector2i = Vector2i(floori(roh[i] / 8.0), floori(roh[i + 2] / 8.0))
		_steine.get_or_add(feld, []).append(Vector3(roh[i], roh[i + 2], roh[i + 3] * 1.5))
	for f in FALL:
		var fuss: Vector2 = Vector2(f[0], f[1])
		_gefaellt.append([fuss, fuss + Vector2.from_angle(deg_to_rad(f[3])) * f[4]])
	_boden_malen()
	_saegewerke()
	_wald()
	_schlag()
	_ausstreuen()
	_faellen()
	_techniker()


func stellen(zeit: float) -> void:
	for s in _saegen:
		# Hoechstens 2,5 s Versatz: solange die Werke zu sehen sind, setzt kein Stamm neu ein.
		_saegen_lauf(s[0], zeit * 5.6 + s[1], fposmod(zeit + fposmod(s[1] * 3.0, 2.5), 13.0))
	for i in _baeume.size():
		_baum_stellen(_baeume[i], zeit)
	for q in _staub:
		var a: float = (zeit - q["ab"]) / 2.4
		q["inst"].visible = a > 0.0 and a < 1.0
		if q["inst"].visible:
			var g: float = q["gross"] * (0.35 + 0.65 * pow(a, 0.45))
			q["inst"].position = q["ort"] + Vector3(1.5 * a, 0.36 * g + 2.2 * a, 0.6 * a)
			q["inst"].scale = Vector3(g * 1.4, g, 1.0)
			q["inst"].material_override.set_shader_parameter("kraft", 0.75 * smoothstep(0.0, 0.05, a) * pow(1.0 - a, 1.2))
	for m in _leute:
		m[0].visible = zeit < 8.5
		if zeit < 8.5:
			m[1].play("attack")
			m[1].seek(fposmod(zeit * 0.9 + m[2], m[1].current_animation_length), true)
			m[1].pause()


# --- Hilfen ---------------------------------------------------------------------------

func _holz(bild: String, ton: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = GrosseWelt.bild(bild)
	mat.albedo_color = ton
	mat.vertex_color_use_as_albedo = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.roughness = 0.9
	mat.metallic_specular = 0.2
	return mat


func _kante(z: float) -> float:
	var i: int = 0
	while i < KANTE.size() - 2 and z > KANTE[i + 1].x:
		i += 1
	return lerpf(KANTE[i].y, KANTE[i + 1].y, clampf(inverse_lerp(KANTE[i].x, KANTE[i + 1].x, z), 0.0, 1.0)) + 5.0 * sin(z * 0.11) + 3.0 * sin(z * 0.31 + 1.0)


func _zum_weg(p: Vector2) -> float:
	var best: float = 1e9
	for weg in WEGE:
		for i in weg.size() - 1:
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, weg[i], weg[i + 1])))
	return best


func _zum_stamm(p: Vector2) -> float:
	var best: float = 1e9
	for s in _gefaellt:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1])))
	return best


## Fester, flacher Grund ohne Felsen, Saegewerk und Polter.
func _frei(p: Vector2, platz: float, steil: float = 1.1) -> bool:
	var y: float = _szene._boden(p.x, p.y)
	if y < 1.15 or absf(_szene._boden(p.x + 1.5, p.y) - _szene._boden(p.x - 1.5, p.y)) > steil * 3.0 or absf(_szene._boden(p.x, p.y + 1.5) - _szene._boden(p.x, p.y - 1.5)) > steil * 3.0:
		return false
	if not _ohne_fels(p, platz):
		return false
	for m in MUEHLEN:
		if zum_werk(p, m) < 1.5 + platz:
			return false
	for m in POLTER:
		if Vector2(m[0], m[1]).distance_to(p) < 4.0 + platz:
			return false
	return true


## Abstand zur Grundflaeche eines Saegewerks, 0 = darin.
static func zum_werk(p: Vector2, m: Array) -> float:
	var l: Vector2 = ((p - Vector2(m[0], m[1])).rotated(deg_to_rad(m[2]))).abs() - Vector2.ONE * 3.45 * MUEHLE
	return l.max(Vector2.ZERO).length()


func _ohne_fels(p: Vector2, platz: float) -> bool:
	var f: Vector2i = Vector2i(floori(p.x / 8.0), floori(p.y / 8.0))
	for j in range(-1, 2):
		for i in range(-1, 2):
			for s in _steine.get(f + Vector2i(i, j), []):
				if Vector2(s.x, s.y).distance_to(p) < s.z + platz:
					return false
	return true


func _dazu(art: String, lage: Transform3D, ton: float = 1.0) -> void:
	_haufen.get_or_add(art, []).append([lage, Color(ton, ton, ton)])


## Liegendes Stueck: Achse z entlang der Hangneigung, Mitte bei p.
func _liegend(p: Vector2, gier: float, lang: float, dick: float, hoch: float, rollt: bool = true) -> Transform3D:
	var d: Vector2 = Vector2(sin(gier), cos(gier)) * lang * 0.5
	var a: Vector3 = Vector3(p.x + d.x, _szene._boden(p.x + d.x, p.y + d.y), p.y + d.y)
	var b: Vector3 = Vector3(p.x - d.x, _szene._boden(p.x - d.x, p.y - d.y), p.y - d.y)
	var z: Vector3 = (a - b).normalized()
	var x: Vector3 = Vector3.UP.cross(z).normalized()
	var mitte: Vector3 = (a + b) * 0.5
	mitte.y = maxf(mitte.y, _szene._boden(p.x, p.y)) + hoch
	return Transform3D(Basis(x, z.cross(x), z) * Basis(Vector3.BACK, _r.randf() * TAU if rollt else 0.0) * Basis.from_scale(Vector3(dick, dick, lang)), mitte)


## Rundholz: Mantel aus Rinde, helle Schnittflaechen. `ringe` = [Ort, Halbmesser], Achse beliebig.
func _rundholz(ringe: Array, achse: Vector3, ecken: int, unten: bool) -> ArrayMesh:
	var a: Vector3 = achse.cross(Vector3.RIGHT if absf(achse.x) < 0.8 else Vector3.UP).normalized()
	var b: Vector3 = achse.cross(a)
	var mantel: SurfaceTool = SurfaceTool.new()
	mantel.begin(Mesh.PRIMITIVE_TRIANGLES)
	mantel.set_color(Color.WHITE)
	for k in ringe.size() - 1:
		for s in ecken:
			for q in [[k, s], [k + 1, s], [k, s + 1], [k, s + 1], [k + 1, s], [k + 1, s + 1]]:
				var w: float = TAU * q[1] / ecken
				var n: Vector3 = a * cos(w) + b * sin(w)
				mantel.set_normal(n)
				mantel.set_uv(Vector2(1.5 * q[1] / ecken, q[0] * 1.3))
				mantel.add_vertex(ringe[q[0]][0] + n * ringe[q[0]][1])
	var mesh: ArrayMesh = mantel.commit()
	mesh.surface_set_material(0, _rinde)
	var deckel: SurfaceTool = SurfaceTool.new()
	deckel.begin(Mesh.PRIMITIVE_TRIANGLES)
	deckel.set_color(Color.WHITE)
	for ende in ([1, -1] if unten else [1]):
		var ring: Array = ringe[-1] if ende > 0 else ringe[0]
		deckel.set_normal(achse * ende)
		for s in ecken:
			for q in ([-1, s + 1, s] if ende > 0 else [-1, s, s + 1]):
				var w: float = TAU * q / ecken
				deckel.set_uv(Vector2(0.5, 0.5) if q < 0 else Vector2(0.5 + 0.42 * cos(w), 0.5 + 0.42 * sin(w)))
				deckel.add_vertex(ring[0] if q < 0 else ring[0] + (a * cos(w) + b * sin(w)) * ring[1])
	deckel.commit(mesh)
	mesh.surface_set_material(1, _schnitt if absf(achse.y) < 0.5 else _schnitt_oben)
	return mesh


# --- Boden ----------------------------------------------------------------------------

## Aufgewuehlte Erde, Rueckewege und Saegespaene als Aufkleber auf dem Gelaende.
func _boden_malen() -> void:
	const JE: float = 3.0
	var b: int = int(DECKE.size.x * JE)
	var h: int = int(DECKE.size.y * JE)
	var rauschen: FastNoiseLite = FastNoiseLite.new()
	rauschen.seed = 5
	rauschen.frequency = 0.035
	rauschen.fractal_octaves = 5
	var grob: PackedByteArray = rauschen.get_image(b, h, false, false, false).get_data()
	rauschen.frequency = 0.25
	var fein: PackedByteArray = rauschen.get_image(b, h, false, false, false).get_data()
	var spur: PackedFloat32Array = PackedFloat32Array()
	var span: PackedFloat32Array = PackedFloat32Array()
	spur.resize(b * h)
	span.resize(b * h)
	for weg in WEGE:
		for i in weg.size() - 1:
			var quer: Vector2 = (weg[i + 1] - weg[i]).normalized().orthogonal()
			for k in int(weg[i].distance_to(weg[i + 1]) * JE):
				var p: Vector2 = weg[i].move_toward(weg[i + 1], k / JE)
				p += quer * 1.2 * sin(p.x * 0.21 + p.y * 0.17)
				for q in range(-9, 10):
					var o: Vector2i = Vector2i(((p + quer * q * 0.3 - DECKE.position) * JE).floor())
					if Rect2i(0, 0, b, h).has_point(o):
						# Zwei Fahrrinnen, dazwischen der Buckel
						var x: float = absf(q * 0.3)
						spur[o.y * b + o.x] = maxf(spur[o.y * b + o.x], smoothstep(2.7, 1.7, x) * (1.0 if absf(x - 1.1) > 0.45 else 0.55))
	for m in MUEHLEN:
		var mitte: Vector2 = (Vector2(m[0], m[1]) + Vector2(0, 4) * WUCHS - DECKE.position) * JE
		for y in range(int(mitte.y) - 84, int(mitte.y) + 84):
			for x in range(int(mitte.x) - 84, int(mitte.x) + 84):
				if Rect2i(0, 0, b, h).has_point(Vector2i(x, y)):
					span[y * b + x] = smoothstep(84.0, 26.0, mitte.distance_to(Vector2(x, y)))
	var farben: PackedByteArray = PackedByteArray()
	farben.resize(b * h * 4)
	var erde: Vector3 = Vector3(0.150, 0.078, 0.042)
	var weghell: Vector3 = Vector3(0.40, 0.25, 0.15)
	var gelb: Vector3 = Vector3(0.66, 0.44, 0.22)
	for y in h:
		var z: float = DECKE.position.y + y / JE
		var rand: float = _kante(z)
		for x in b:
			var i: int = y * b + x
			var wx: float = DECKE.position.x + x / JE
			var g: float = grob[i] / 255.0
			var f: float = fein[i] / 255.0
			var auf: float = smoothstep(0.25, 0.6, g) * 0.80 * smoothstep(rand - 30.0, rand + 4.0, wx)
			var c: Vector3 = erde * (0.6 + 0.8 * f)
			var s: float = clampf(spur[i] * (0.7 + 0.8 * f), 0.0, 1.0)
			c = c.lerp(weghell * (0.6 + 0.8 * f), s)
			auf = maxf(auf, s * 0.95)
			var t: float = smoothstep(0.35, 0.75, span[i] * 0.85 + (g - 0.5) * 0.7 + (f - 0.5) * 0.5)
			# Spaene und Borke liegen auch sonst fleckenweise herum
			t = maxf(t, 0.55 * smoothstep(0.63, 0.80, f) * smoothstep(rand, rand + 12.0, wx))
			c = c.lerp(gelb * (0.7 + 0.6 * f), t)
			auf = maxf(auf, t * 0.9) * smoothstep(1.0, 1.9, _szene._boden(wx, z)) * smoothstep(0.0, 24.0, minf(x, b - x)) * smoothstep(0.0, 24.0, minf(y, h - y))
			farben[i * 4] = int(255.0 * Color(c.x, 0, 0).linear_to_srgb().r)
			farben[i * 4 + 1] = int(255.0 * Color(c.y, 0, 0).linear_to_srgb().r)
			farben[i * 4 + 2] = int(255.0 * Color(c.z, 0, 0).linear_to_srgb().r)
			farben[i * 4 + 3] = int(255.0 * auf)
	var bild: Image = Image.create_from_data(b, h, false, Image.FORMAT_RGBA8, farben)
	bild.generate_mipmaps()
	var decke: Decal = Decal.new()
	decke.texture_albedo = ImageTexture.create_from_image(bild)
	decke.size = Vector3(DECKE.size.x, 24.0, DECKE.size.y)
	decke.upper_fade = 0.001
	decke.lower_fade = 0.001
	decke.cull_mask = 1
	_szene._buehne.add_child(decke)
	decke.position = Vector3(DECKE.get_center().x, 10.0, DECKE.get_center().y)


# --- Saegewerke -----------------------------------------------------------------------

func _saegewerke() -> void:
	var vorlage: Node3D = Figuren.laden("../../../Populous-TheEnd/assets/models/buildings/sawmill.glb")
	Building.tint_emblem_surfaces(vorlage, Werkplatz.STAMM)
	var effekte: Array = JSON.parse_string(FileAccess.get_file_as_string(HOLZ + "effekte.json"))["effekte"]
	for mi: MeshInstance3D in vorlage.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 2
	var sockel: BoxMesh = BoxMesh.new()
	sockel.size = Vector3(6.9 * MUEHLE, SOCKEL, 6.9 * MUEHLE)
	var mauer: StandardMaterial3D = _holz(HOLZ + "stein.png", Color(0.9, 0.8, 0.75))
	mauer.uv1_scale = Vector3(10.0, 4.0, 1.0)
	sockel.material = mauer
	for m in MUEHLEN:
		var werk: Node3D = vorlage.duplicate()
		_szene._buehne.add_child(werk)
		var y: float = _szene._boden(m[0], m[1])
		for e in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var r: Vector2 = Vector2(m[0], m[1]) + (e * 3.45 * MUEHLE).rotated(-deg_to_rad(m[2]))
			y = maxf(y, _szene._boden(r.x, r.y) - 0.2)
		werk.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(m[2])).scaled(Vector3.ONE * MUEHLE), Vector3(m[0], y, m[1]))
		# Am Hang steht das Werk auf einem gemauerten Sockel.
		var stein: MeshInstance3D = _szene._setzen(sockel, null, Vector3(m[0], y + 0.05 - SOCKEL * 0.5, m[1]), true)
		stein.rotation.y = deg_to_rad(m[2])
		stein.layers = 2
		var teile: Dictionary = {}
		for n in ["saege_gatter", "saege_welle", "saege_pleuel_gatter", "saege_kreuzkopf", "saege_pleuel_dampf", "saege_stamm", "saege_wagen"]:
			teile[n] = werk.find_child(n, true, false)
		_saegen.append([teile, m[0] * 0.7 + m[1] * 0.31])
		for e in effekte:
			if e["art"] == "rauch" and not e.has("farbe"):
				_szene._fahne(werk.transform * Vector3(e["ort"][0], e["ort"][1], e["ort"][2]), e["staerke"] * 1.45, m[3], m[1] * 0.41)
				# Der Aufkleber am Boden soll den Rauch nicht faerben.
				for q in _szene._qualm.slice(-m[3]):
					q["inst"].layers = 2
		# Glut im Kessel und ein Licht am Schnitt: das Werk hebt sich vom Boden ab.
		_szene._lampe(Color(1.0, 0.52, 0.20), 9.0, 15.0 * WUCHS, werk.transform * Vector3(0.2, 2.6, 3.0), m[1])


## Abschrift aus scripts/buildings/sawmill_look.gd (Kurbel, Gatter, Dampfpleuel, Stamm und Wagen).
const S: float = 1.15
const MITTE: Vector2 = Vector2(0.08, 0.70)


static func _zapfen(r: float, w: float) -> Vector2:
	return MITTE + Vector2(cos(w), sin(w)) * r


static func _ort(p: Vector2) -> Vector3:
	return Vector3(p.x * S + 0.10, p.y * S, 0.0)


static func _stand(w: float) -> Array:
	var p0: Vector2 = _zapfen(0.16, 2.0071286)
	var d0: Vector2 = _zapfen(0.25, 0.4363323)
	var p: Vector2 = _zapfen(0.16, 2.0071286 + w)
	var d: Vector2 = _zapfen(0.25, 0.4363323 + w)
	var l: float = Vector2(p0.x - MITTE.x, 1.50 - p0.y).length()
	var k: float = Vector2(1.24 - d0.x, d0.y - MITTE.y).length()
	return [p, Vector2(MITTE.x, p.y + sqrt(maxf(0.0, l * l - pow(p.x - MITTE.x, 2.0)))), d, Vector2(d.x + sqrt(maxf(0.0, k * k - pow(d.y - MITTE.y, 2.0))), MITTE.y)]


static func _stange(teil: Node3D, a0: Vector2, c0: Vector2, a: Vector2, c: Vector2) -> void:
	var b: Basis = Basis(Vector3.BACK, (c - a).angle() - (c0 - a0).angle())
	teil.transform = Transform3D(b, _ort(a) - b * _ort(a0))


static func _saegen_lauf(teile: Dictionary, w: float, t: float) -> void:
	var r: Array = _stand(0.0)
	var j: Array = _stand(w)
	var b: Basis = Basis(Vector3.BACK, w)
	teile["saege_welle"].transform = Transform3D(b, _ort(MITTE) - b * _ort(MITTE))
	teile["saege_gatter"].position = Vector3(0, (j[1].y - 1.50) * S, 0)
	teile["saege_kreuzkopf"].position = Vector3((j[3].x - 1.24) * S, 0, 0)
	_stange(teile["saege_pleuel_gatter"], r[0], r[1], j[0], j[1])
	_stange(teile["saege_pleuel_dampf"], r[2], r[3], j[2], j[3])
	var weit: float = minf(t / 11.0, 1.0) * 2.047
	teile["saege_stamm"].position = Vector3(0, 0, -weit)
	teile["saege_stamm"].visible = t < 11.0
	teile["saege_wagen"].position = Vector3(0, 0, -minf(weit, 0.661) * clampf(1.0 - (t - 11.0) / 1.8, 0.0, 1.0))


# --- Wald und Kahlschlag --------------------------------------------------------------

func _nadelwerk(a: Vector3, b: Vector3, schwelle: float) -> ShaderMaterial:
	var mat: ShaderMaterial = _szene._stoff("laubwerk", {"bild": GrosseWelt.bild(KARTEN + "nadel.png"), "ton_a": a, "ton_b": b, "durch": Vector3(0.06, 0.035, 0.008), "wind": 0.10, "schwelle": schwelle})
	# Ohne Glanz: im blauen Streiflicht schimmern liegende Kronen sonst tuerkis.
	if _matt == null:
		_matt = Shader.new()
		_matt.code = mat.shader.code.replace("SPECULAR = 0.18", "SPECULAR = 0.02").replace("\"gemeinsam", "\"res://tools/trailer/gemeinsam")
	mat.shader = _matt
	return mat


func _baum(art: String, p: Vector2, hoch: float, schlank: float = 1.0) -> void:
	var breit: float = hoch * schlank * _r.randf_range(1.05, 1.40)
	var b: Basis = Basis(Vector3(1, 0, 0), _r.randf_range(-0.03, 0.03)) * Basis(Vector3.UP, _r.randf() * TAU)
	_dazu(art + str(_r.randi_range(0, 1)), Transform3D(b * Basis.from_scale(Vector3(breit, hoch, breit)), Vector3(p.x, _szene._boden(p.x, p.y) - 0.2, p.y)))


func _wald() -> void:
	# Restwald: am Rand feiner, einzelne versengt
	for z in range(-265, 150, 6):
		for x in range(-330, -110, 6):
			var p: Vector2 = Vector2(x, z) + Vector2(_r.randf_range(-2.8, 2.8), _r.randf_range(-2.8, 2.8))
			var tief: float = _kante(p.y) - p.x
			if tief < 0.0 or _r.randf() < maxf(0.10, (tief - 90.0) / 90.0) or not _frei(p, 0.2, 1.5) or _zum_stamm(p) < 4.0:
				continue
			var tot: bool = _r.randf() < (0.16 if tief < 12.0 else 0.04)
			_baum("tot" if tot else ("rand" if tief < 26.0 else "wald"), p, _r.randf_range(12.0, 21.0), 0.8 if tot else 1.0)
	# Uebrig gebliebene im Schlag, dazu wenige rechts und jenseits des Stroms zwischen den Felsen
	for p in [Vector2(-92, -9), Vector2(-120, 6), Vector2(-122, 24), Vector2(-104, 48), Vector2(-128, -50), Vector2(-131, -58), Vector2(-140, -8), Vector2(-108, -82), Vector2(-88, -88), Vector2(-124, -104),
			Vector2(-146, -44), Vector2(-109, -26), Vector2(-83, -66), Vector2(-150, 34), Vector2(-112, -132), Vector2(-102, -140), Vector2(-138, -92), Vector2(-90, -108)]:
		if _frei(p, 0.0, 1.6) and _zum_stamm(p) > 4.0:
			_baum("tot" if _r.randf() < 0.4 else "rand", p, _r.randf_range(11.0, 19.0), 0.85)
	for i in 420:
		var rechts: bool = i % 2 == 0
		var p: Vector2 = Vector2(_r.randf_range(68, 150), _r.randf_range(-150, 90)) if rechts else Vector2(_r.randf_range(-95, 45), _r.randf_range(-250, -96))
		# Nur truppweise
		if sin(p.x * 0.12 + 1.0) * sin(p.y * 0.10) > 0.55 and _frei(p, 0.3) and _zum_stamm(p) > 4.0:
			_baum("tot" if _r.randf() < 0.25 else ("rand" if rechts else "wald"), p, _r.randf_range(8.0, 16.0))


func _schlag() -> void:
	# Erst die liegenden Staemme und der Schlagabraum, dann die Stuempfe im Raster dazwischen; auf Wegen und am Ufer nichts
	var plaetze: Array[Vector2] = []
	for z10 in range(-1900, 1050, 42):
		for x10 in range(-2000, -560, 42):
			var p: Vector2 = Vector2(x10, z10) * 0.1 + Vector2(_r.randf_range(-1.7, 1.7), _r.randf_range(-1.7, 1.7))
			if p.x < _kante(p.y) - 4.0 or _r.randf() < 0.20:
				continue
			plaetze.append(p)
			var w: float = _r.randf()
			if w < 0.11:
				_stamm(p, -0.5 + _r.randf_range(-0.5, 0.5))
			elif w < 0.19 and _zum_weg(p) > 4.0 and _frei(p, 2.0, 0.5) and _zum_stamm(p) > 3.0:
				# Schlagabraum: Kronen und Aeste, vom eigenen Gewicht flach gedrueckt
				var g: float = _r.randf_range(4.0, 7.5)
				_dazu("krone", _liegend(p, _r.randf() * TAU, 1.0, 1.0, 0.35, false) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.3 * g, g, 0.65 * g)), Vector3(0, 0, -0.5 * g)))
	for i in 170:
		plaetze.append(Vector2(_r.randf_range(66, 128), _r.randf_range(-100, 0)))
	for p in plaetze:
		if _zum_weg(p) > 3.0 and _frei(p, 0.3) and _zum_stamm(p) > 1.6:
			_stumpf(p)
	for m in POLTER:
		_polter(Vector2(m[0], m[1]), deg_to_rad(m[2]), m[3])
	# Bretterstapel neben den Werken
	for m in MUEHLEN:
		var lage: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(m[2])), Vector3(m[0], 0, m[1]))
		for k in 4:
			var o: Vector3 = lage * Vector3([-8.6, -8.4, 8.8, -11.6][k], 0, [3.0, -2.6, 4.2, 0.4][k]) * WUCHS
			var hoch: float = [2.0, 1.5, 1.7, 1.2][k]
			if not _ohne_fels(Vector2(o.x, o.z), 1.8):
				continue
			_dazu("bretter", Transform3D(lage.basis * Basis(Vector3.UP, _r.randf_range(-0.12, 0.12)) * Basis.from_scale(Vector3(2.0, hoch, 4.6)), Vector3(o.x, _szene._boden(o.x, o.z) + hoch * 0.5 - 0.1, o.z)), _r.randf_range(0.8, 1.1))


func _stumpf(p: Vector2) -> void:
	var feld: Vector2i = Vector2i((p / 4.0).floor())
	for j in range(-1, 2):
		for i in range(-1, 2):
			for q in _stuempfe.get(feld + Vector2i(i, j), []):
				if p.distance_to(q) < 2.7:
					return
	_stuempfe.get_or_add(feld, []).append(p)
	var g: float = _r.randf_range(0.75, 1.35)
	_dazu("stumpf", Transform3D(Basis(Vector3.RIGHT, _r.randf_range(-0.12, 0.16)) * Basis(Vector3.UP, _r.randf() * TAU) * Basis.from_scale(Vector3(g, g * _r.randf_range(0.7, 1.5), g)), Vector3(p.x, _szene._boden(p.x, p.y), p.y)), _r.randf_range(0.65, 1.1))


func _stamm(p: Vector2, gier: float) -> void:
	var dick: float = _r.randf_range(0.50, 0.82)
	var lang: float = _r.randf_range(8.0, 14.0)
	var d: Vector2 = Vector2(sin(gier), cos(gier)) * lang * 0.5
	for k in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		if _zum_weg(p + d * k) < 3.5 or not _frei(p + d * k, 0.5, 0.6) or _zum_stamm(p + d * k) < 3.0:
			return
	# Hohl liegen darf er, im Boden stecken nicht
	var lage: Transform3D = _liegend(p, gier, lang, dick, dick * 0.8)
	_gefaellt.append([p - d, p + d])
	_dazu("stamm", lage, _r.randf_range(0.75, 1.15))


func _polter(p: Vector2, gier: float, unten: int) -> void:
	const DICK: float = 0.80
	# Der ganze Stapel liegt mit der Neigung des Hangs.
	var l: Vector2 = Vector2(sin(gier), cos(gier)) * 4.2
	var q: Vector2 = Vector2(cos(gier), -sin(gier)) * DICK * unten
	var h: Array = [l, -l, q, -q].map(func(o: Vector2) -> float: return _szene._boden(p.x + o.x, p.y + o.y))
	var z: Vector3 = Vector3(2.0 * l.x, h[0] - h[1], 2.0 * l.y).normalized()
	var x: Vector3 = Vector3(2.0 * q.x, h[2] - h[3], 2.0 * q.y)
	x = (x - z * x.dot(z)).normalized()
	var b: Basis = Basis(x, z.cross(x), z)
	var fuss: Vector3 = Vector3(p.x, maxf((h[0] + h[1] + h[2] + h[3]) * 0.25, _szene._boden(p.x, p.y) - 0.15), p.y)
	for reihe in mini(unten - 1, 5):
		for i in unten - reihe:
			var o: Vector3 = b * Vector3((i - (unten - reihe - 1) * 0.5) * DICK * 2.02, DICK * (0.85 + reihe * 1.74), _r.randf_range(-0.45, 0.45))
			var d: float = DICK * _r.randf_range(0.86, 1.04)
			_dazu("stamm", Transform3D(b * Basis(Vector3.BACK, _r.randf() * TAU) * Basis.from_scale(Vector3(d, d, 9.0 * _r.randf_range(0.93, 1.05))),
				fuss + o), _r.randf_range(0.8, 1.2))


func _ausstreuen() -> void:
	var p: RefCounted = Pflanzen.new()
	var gruen: ShaderMaterial = _nadelwerk(Vector3(0.74, 0.62, 0.30), Vector3(1.05, 0.66, 0.28), 0.26)
	var braun: ShaderMaterial = _nadelwerk(Vector3(1.15, 0.42, 0.26), Vector3(1.75, 0.60, 0.32), 0.50)
	_borke = _holz(KARTEN + "rinde.png", Color(0.62, 0.42, 0.34))
	var arten: Dictionary = {}
	for v in 2:
		arten["wald%d" % v] = p.tanne(600 + v, 1, gruen, _borke)
		arten["rand%d" % v] = p.tanne(610 + v, 1, gruen, _borke)
		arten["tot%d" % v] = p.tanne(620 + v, 1, braun, _borke)
	arten["krone"] = p.tanne(630, 1, braun, _rinde)
	arten["stumpf"] = _rundholz([[Vector3(0, -0.6, 0), 1.0], [Vector3(0, 0.12, 0), 0.74], [Vector3(0, 0.62, 0), 0.62]], Vector3.UP, 10, false)
	arten["stamm"] = _rundholz([[Vector3(0, 0, -0.5), 1.0], [Vector3(0, 0, 0), 0.94], [Vector3(0, 0, 0.5), 0.86]], Vector3.BACK, 9, true)
	var kasten: BoxMesh = BoxMesh.new()
	kasten.material = _holz(HOLZ + "saegewerk_brett.png", Color(1.1, 0.95, 0.8))
	arten["bretter"] = kasten
	for art in _haufen:
		var viele: MultiMesh = MultiMesh.new()
		viele.transform_format = MultiMesh.TRANSFORM_3D
		viele.use_colors = not (art.begins_with("wald") or art.begins_with("rand") or art.begins_with("tot") or art == "krone")
		viele.mesh = arten[art]
		viele.instance_count = _haufen[art].size()
		for i in _haufen[art].size():
			viele.set_instance_transform(i, _haufen[art][i][0])
			if viele.use_colors:
				viele.set_instance_color(i, _haufen[art][i][1])
		var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
		inst.multimesh = viele
		inst.layers = 2
		_szene._buehne.add_child(inst)


# --- Fallende Baeume und Techniker ----------------------------------------------------

func _faellen() -> void:
	var p: RefCounted = Pflanzen.new()
	var gruen: ShaderMaterial = _nadelwerk(Vector3(0.95, 0.50, 0.20), Vector3(0.95, 0.50, 0.20), 0.30)
	var scheibe: Mesh = _rundholz([[Vector3(0, 0.004, 0), 0.029], [Vector3(0, -0.001, 0), 0.029]], Vector3.DOWN, 10, false)
	for f in FALL:
		var ort: Vector3 = Vector3(f[0], _szene._boden(f[0], f[1]) + 0.7, f[1])
		var d: Vector3 = Vector3(cos(deg_to_rad(f[3])), 0, sin(deg_to_rad(f[3])))
		var baum: MeshInstance3D = _szene._setzen(p.tanne(640 + _baeume.size(), 2, gruen, _borke), null, ort, true)
		baum.layers = 2
		baum.extra_cull_margin = 4.0
		var schnitt: MeshInstance3D = MeshInstance3D.new()
		schnitt.mesh = scheibe
		schnitt.layers = 2
		baum.add_child(schnitt)
		var stumpf: MeshInstance3D = _szene._setzen(_rundholz([[Vector3(0, -0.6, 0), 0.95], [Vector3(0, 0.2, 0), 0.66], [Vector3(0, 0.68, 0), 0.56]], Vector3.UP, 12, false), null, ort - Vector3(0, 0.7, 0), true)
		stumpf.layers = 2
		# Er kommt auf den Aesten zu liegen: der hoechste Punkt unter dem Stamm bestimmt die Ruhelage, nie unter der Lava.
		var steigt: float = -1.0
		for k in range(4, 11):
			var weit: float = f[4] * 0.1 * k
			steigt = maxf(steigt, atan2(maxf(_szene._boden(ort.x + d.x * weit, ort.z + d.z * weit), 0.6) + 1.1 - 0.05 * k - ort.y, weit))
		var ende: float = PI * 0.5 - steigt
		_baeume.append({"inst": baum, "ort": ort, "ab": f[2], "achse": Vector3.UP.cross(d).normalized(), "hoch": f[4], "ende": ende, "d": d})
		for i in 9:
			var weit: float = f[4] * (0.25 + 0.095 * i)
			var o: Vector3 = ort + d * weit + Vector3(-d.z, 0, d.x) * _r.randf_range(-2.2, 2.2)
			o.y = _szene._boden(o.x, o.z)
			var q: MeshInstance3D = _szene._setzen(QuadMesh.new(), _szene._stoff("qualm", {"eigen": i * 2.3 + f[0], "weich": 2.5, "nahtod": 3.0,
				"ton": Vector3(0.060, 0.019, 0.010), "glut": Vector3(0.11, 0.026, 0.006), "saum": Vector3(0.012, 0.010, 0.014)}), o)
			q.layers = 2
			q.extra_cull_margin = 8.0
			_staub.append({"inst": q, "ort": o, "ab": f[2] + FALLZEIT - 0.05 + 0.012 * absf(i - 4.0), "gross": _r.randf_range(5.5, 9.0)})


func _baum_stellen(b: Dictionary, zeit: float) -> void:
	var u: float = zeit - b["ab"]
	var w: float = 0.0
	if u < 0.0:
		# Schlaege lassen ihn zittern
		w = 0.006 * sin(zeit * 14.0) * smoothstep(-1.5, -0.2, u)
	elif u < FALLZEIT:
		w = b["ende"] * (0.10 * u / FALLZEIT + 0.90 * pow(u / FALLZEIT, 3.0))
	else:
		var n: float = u - FALLZEIT
		w = b["ende"] - 0.075 * absf(sin(n * 5.5)) * exp(-n * 3.4)
	var h: float = b["hoch"]
	b["inst"].transform = Transform3D(Basis(b["achse"], w) * Basis.from_scale(Vector3(h * 1.15, h, h * 1.15)), b["ort"] + b["d"] * 0.35 * smoothstep(0.0, FALLZEIT, u))


## Techniker nur als grobe Netze: sie sind hoechstens 20 Bildpunkte hoch.
func _techniker() -> void:
	var vorlage: Node3D = Figuren.laden("nah/techniker.glb")
	for mi: MeshInstance3D in vorlage.find_children("*", "MeshInstance3D", true, false):
		if not (mi.name in ["Hammer", "Hammer_Stiel", "Koerper_001", "Koerper.001", "Haarkappe", "Schuerze", "Schurz_hinten", "Schurz_vorn", "Stulpe", "Stirnband"]):
			mi.free()
			continue
		mi.mesh = _grob(mi.mesh)
		mi.layers = 2
	var plaetze: Array = []
	for f in FALL:
		# Schraeg hinter dem Baum, nicht unter ihm
		for s in [115.0, -120.0]:
			var w: float = deg_to_rad(f[3] + s)
			plaetze.append([Vector2(f[0], f[1]), Vector2(cos(w), sin(w)) * 1.75])
	for p in [Vector2(-92, -9), Vector2(-120, 6), Vector2(-109, -26), Vector2(-83, -66), Vector2(-90, -108)]:
		plaetze.append([p, Vector2(0.6, 1.5)])
	for i in plaetze.size():
		var figur: Node3D = vorlage.duplicate()
		_szene._buehne.add_child(figur)
		var o: Vector2 = plaetze[i][0] + plaetze[i][1]
		figur.transform = Transform3D(Basis(Vector3.UP, atan2(-plaetze[i][1].x, -plaetze[i][1].y)).scaled(Vector3.ONE * 1.12), Vector3(o.x, _szene._boden(o.x, o.y), o.y))
		_leute.append([figur, Figuren.spieler(figur), i * 0.37])
	vorlage.free()


static func _grob(alt: Mesh) -> ArrayMesh:
	var stufen: ImporterMesh = ImporterMesh.new()
	for i in alt.get_surface_count():
		stufen.add_surface(Mesh.PRIMITIVE_TRIANGLES, alt.surface_get_arrays(i))
	stufen.generate_lods(40.0, 60.0, [])
	var neu: ArrayMesh = ArrayMesh.new()
	for i in alt.get_surface_count():
		var felder: Array = stufen.get_surface_arrays(i)
		var zeiger: PackedInt32Array = felder[Mesh.ARRAY_INDEX]
		for k in stufen.get_surface_lod_count(i):
			if zeiger.size() > 7500:
				zeiger = stufen.get_surface_lod_indices(i, k)
		# Nur die benutzten Punkte behalten
		var platz: Dictionary = {}
		var liste: PackedInt32Array = PackedInt32Array()
		var um: PackedInt32Array = PackedInt32Array()
		for v in zeiger:
			if not platz.has(v):
				platz[v] = liste.size()
				liste.append(v)
			um.append(platz[v])
		var punkte: int = felder[Mesh.ARRAY_VERTEX].size()
		for a in Mesh.ARRAY_MAX:
			if a == Mesh.ARRAY_INDEX or felder[a] == null or felder[a].size() == 0:
				continue
			var je: int = felder[a].size() / punkte
			var kurz: Variant = felder[a].duplicate()
			kurz.resize(liste.size() * je)
			for n in liste.size():
				for m in je:
					kurz[n * je + m] = felder[a][liste[n] * je + m]
			felder[a] = kurz
		felder[Mesh.ARRAY_INDEX] = um
		neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, felder)
		neu.surface_set_material(i, alt.surface_get_material(i))
	return neu
