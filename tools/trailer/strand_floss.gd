extends RefCounted

## Trailer Nr. 7: was fuer die Uebung aus Holz, Seil und Stroh gezimmert ist. Strohpuppen auf Pfaehlen (puppe(), gestellt von strand_feuer.gd) und
## das Floss mit der Attrappe eines Dampfpanzers der Drachenmaid. Die Attrappe besteht aus einzelnen Teilen (`teile`), die der Sturm spaeter
## wegreissen kann: Knoten unter `floss`, dazu Ruhelage, Mitte und Masse. Wie der Sturm sie zerreisst, steht in strand_truemmer.gd; fuer das
## Bersten gibt es die Staemme des Flosses noch einmal einzeln (`staemme`), bis dahin steht das Netz `rumpf`.

const GrosseWelt: GDScript = preload("res://tools/trailer/grosse_welt.gd")
const Zeit: GDScript = preload("res://tools/trailer/strand_zeit.gd")
const KARTEN: String = "D:/game/gymnastikschuh/einheiten/out/trailer/karten"
const ORT: Vector3 = Vector3(-26.0, 0.0, -30.0)
## Bug der Attrappe zum Strand hin, halb zur Kamera (Drehung um y; die Attrappe sieht nach +z)
const DREH: float = 1.32

const STROH: Array[Color] = [Color(0.86, 0.66, 0.27), Color(0.93, 0.76, 0.38), Color(0.74, 0.53, 0.19), Color(0.97, 0.83, 0.50), Color(0.62, 0.44, 0.17)]
const HOLZ: Array[Color] = [Color(0.78, 0.60, 0.40), Color(0.68, 0.50, 0.32), Color(0.88, 0.71, 0.50), Color(0.60, 0.44, 0.29)]
const DUNKEL: Color = Color(0.26, 0.19, 0.15)
const SEIL: Color = Color(0.70, 0.58, 0.38)

var floss: Node3D = null
## {knoten, name, ruhe: Transform3D (unter floss), mitte: Vector3 (im Knoten), masse: kg}
var teile: Array[Dictionary] = []
## wie teile, Netze in den Koordinaten des Flosses, erst nach dem Bersten sichtbar
var staemme: Array[Dictionary] = []
var rumpf: MeshInstance3D = null
var _truemmer: RefCounted = null
var _szene: SceneTree = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


# --- Netze ----------------------------------------------------------------------------------------

static func neu() -> SurfaceTool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _ecke(st: SurfaceTool, p: Vector3, n: Vector3, f: Color, uv: Vector2 = Vector2.ZERO) -> void:
	st.set_normal(n)
	st.set_color(f)
	st.set_uv(uv)
	st.add_vertex(p)


## Dreieck mit gesetzten Normalen; die Reihenfolge der Ecken richtet sich nach ihnen (Vorderseite = im Uhrzeigersinn)
static func _dreieck(st: SurfaceTool, p: Array, n: Array, f: Color) -> void:
	var um: bool = (p[1] - p[0]).cross(p[2] - p[0]).dot(n[0] + n[1] + n[2]) > 0.0
	for i in ([0, 2, 1] if um else [0, 1, 2]):
		_ecke(st, p[i], n[i], f)


static func _viereck(st: SurfaceTool, p: Array, n: Array, f: Color) -> void:
	_dreieck(st, [p[0], p[1], p[2]], [n[0], n[1], n[2]], f)
	_dreieck(st, [p[0], p[2], p[3]], [n[0], n[2], n[3]], f)


## Brett, Balken: Quader der Groesse g in der Lage t
static func brett(st: SurfaceTool, g: Vector3, t: Transform3D, f: Color) -> void:
	for a in 3:
		for s in [-1.0, 1.0]:
			var n: Vector3 = Vector3.ZERO
			n[a] = s
			var u: Vector3 = Vector3.ZERO
			u[(a + 1) % 3] = s
			var v: Vector3 = Vector3.ZERO
			v[(a + 2) % 3] = 1.0
			var p: Array = []
			for e in [[-1, -1], [-1, 1], [1, 1], [1, -1]]:
				p.append(t * ((n + u * e[0] + v * e[1]) * g * 0.5))
			var nn: Vector3 = (t.basis * n).normalized()
			_viereck(st, p, [nn, nn, nn, nn], f)


## Rohr entlang der Punkte mit je einem Halbmesser; mit Deckeln
static func rohr(st: SurfaceTool, punkte: Array, radien: Array, f: Color, seg: int = 10, zu: bool = true) -> void:
	var ringe: Array = []
	var quer: Vector3 = Vector3.ZERO
	for i in punkte.size():
		var weg: Vector3 = (punkte[mini(i + 1, punkte.size() - 1)] - punkte[maxi(i - 1, 0)]).normalized()
		if i == 0:
			quer = weg.cross(Vector3.UP if absf(weg.y) < 0.9 else Vector3.RIGHT).normalized()
		quer = (quer - weg * quer.dot(weg)).normalized()
		var hoch: Vector3 = weg.cross(quer)
		var ring: Array = []
		for k in seg:
			var w: float = TAU * k / seg
			ring.append([punkte[i] + (quer * cos(w) + hoch * sin(w)) * radien[i], quer * cos(w) + hoch * sin(w)])
		ringe.append(ring)
	for i in punkte.size() - 1:
		for k in seg:
			var j: int = (k + 1) % seg
			_viereck(st, [ringe[i][k][0], ringe[i][j][0], ringe[i + 1][j][0], ringe[i + 1][k][0]], [ringe[i][k][1], ringe[i][j][1], ringe[i + 1][j][1], ringe[i + 1][k][1]], f)
	if zu:
		for e in [0, punkte.size() - 1]:
			var n: Vector3 = (punkte[e] - punkte[1 if e == 0 else e - 1]).normalized()
			for k in seg:
				_dreieck(st, [punkte[e], ringe[e][k][0], ringe[e][(k + 1) % seg][0]], [n, n, n], f)


## Seil: n Windungen um die Achse (Mitte m, Richtung r) im Abstand a
static func seil(st: SurfaceTool, m: Vector3, r: Vector3, a: float, n: float, dick: float = 0.016, f: Color = SEIL) -> void:
	r = r.normalized()
	var quer: Vector3 = r.cross(Vector3.UP if absf(r.y) < 0.9 else Vector3.RIGHT).normalized()
	var hoch: Vector3 = r.cross(quer)
	var p: Array = []
	var d: Array = []
	for i in int(n * 14) + 1:
		var w: float = TAU * i / 14.0
		p.append(m + (quer * cos(w) + hoch * sin(w)) * a + r * dick * 1.7 * (i / 14.0 - n * 0.5))
		d.append(dick)
	rohr(st, p, d, f, 5, false)


## Durchhaengendes Seil von a nach b
static func leine(st: SurfaceTool, a: Vector3, b: Vector3, tief: float, dick: float = 0.016, f: Color = SEIL) -> void:
	var p: Array = []
	var d: Array = []
	for i in 13:
		var u: float = i / 12.0
		p.append(a.lerp(b, u) - Vector3.UP * tief * 4.0 * u * (1.0 - u))
		d.append(dick)
	rohr(st, p, d, f, 5, false)


## Strohbuendel entlang der Punkte mit Halbmessern: dunkler Kern, darauf n Halme, die an den Enden ueberstehen und sich spreizen.
static func buendel(st: SurfaceTool, rng: RandomNumberGenerator, punkte: Array, radien: Array, n: int, spreiz: float = 0.5, ueber: float = 0.10, breit: float = 0.022) -> void:
	var kern: Array = radien.map(func(r: float) -> float: return r * 0.86)
	rohr(st, punkte, kern, Color(0.42, 0.29, 0.11, 0.0), 10)
	var lang: float = 0.0
	for i in punkte.size() - 1:
		lang += punkte[i].distance_to(punkte[i + 1])
	var letzter: int = punkte.size() - 1
	for h in n:
		var w: float = rng.randf() * TAU
		var von: float = rng.randf_range(-0.04, 0.35)
		var bis: float = rng.randf_range(0.65, 1.04)
		var ton: Color = STROH[rng.randi_range(0, STROH.size() - 1)]
		var ab: float = rng.randf_range(0.94, 1.14)
		var w2: float = w + rng.randf_range(-0.35, 0.35)
		var vorher: Array = []
		for s in 6:
			var u: float = lerpf(von, bis, s / 5.0)
			var x: float = clampf(u, 0.0, 1.0) * letzter
			var i: int = mini(int(x), letzter - 1)
			var weg: Vector3 = (punkte[i + 1] - punkte[i]).normalized()
			var quer: Vector3 = weg.cross(Vector3.UP if absf(weg.y) < 0.9 else Vector3.RIGHT).normalized()
			var hoch: Vector3 = weg.cross(quer)
			var ww: float = lerpf(w, w2, s / 5.0)
			var raus: Vector3 = quer * cos(ww) + hoch * sin(ww)
			var r: float = lerpf(radien[i], radien[i + 1], x - i) * ab
			var frei: float = (0.6 if s == 0 else 1.0) * float((s == 0 and von < 0.05) or (s == 5 and bis > 0.92))
			var p: Vector3 = punkte[i].lerp(punkte[i + 1], x - i) + raus * (r + spreiz * ueber * frei) + weg * ueber * frei * (1.0 if s == 5 else -1.0)
			var b: Vector3 = weg.cross(raus) * breit * 0.5
			var f: Color = Color(ton.r, ton.g, ton.b, frei)
			var jetzt: Array = [p - b, p + b, (raus + weg * 0.1).normalized(), f]
			if s > 0:
				for e in [[vorher, 0], [vorher, 1], [jetzt, 1], [vorher, 0], [jetzt, 1], [jetzt, 0]]:
					_ecke(st, e[0][e[1]], e[0][2], e[0][3])
			vorher = jetzt


## Tuch als Gitter: p(u, v) mit v = 0 an der Befestigung
static func tuch(ort: Callable, nx: int = 8, ny: int = 10) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ny + 1:
		for i in nx + 1:
			st.set_uv(Vector2(float(i) / nx, float(j) / ny))
			st.add_vertex(ort.call(float(i) / nx, float(j) / ny))
	for j in ny:
		for i in nx:
			var a: int = j * (nx + 1) + i
			for k in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


static func holz(rau: float = 0.85) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = GrosseWelt.bild(KARTEN + "/rinde.png")
	m.albedo_color = Color(2.5, 2.4, 2.3)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.9, 0.9, 0.9)
	m.roughness = rau
	m.metallic_specular = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# --- Strohpuppe -----------------------------------------------------------------------------------

## Netze einer Puppe, Ursprung auf dem Wasserspiegel am Pfahl, sie sieht nach +z. Kopf: 0 Eimer, 1 Spitzhelm, 2 Hoerner.
## Liefert {stroh, holz, tuch (oder null)}.
static func puppe(rng: RandomNumberGenerator, kopf: int, mit_tuch: bool) -> Dictionary:
	var s: SurfaceTool = neu()
	var h: SurfaceTool = neu()
	var krumm: float = rng.randf_range(-0.05, 0.05)
	var balken: Color = Color(0.50, 0.38, 0.27)
	rohr(h, [Vector3(krumm * 1.5, -2.2, 0), Vector3(krumm, 0.2, 0), Vector3(0, 1.72, 0)], [0.075, 0.068, 0.055], balken, 9)
	var arm: Vector3 = Vector3(0.80, 1.50 + rng.randf_range(-0.03, 0.10), 0.0)
	var arm2: Vector3 = Vector3(-0.80, 1.50 + rng.randf_range(-0.10, 0.03), 0.0)
	rohr(h, [arm2, arm], [0.036, 0.036], balken, 7)
	# Beine, Rumpf, Rock ueber dem Guertel, Arme, Kopf
	for q in [-1.0, 1.0]:
		buendel(s, rng, [Vector3(q * 0.10, 0.92, 0.03), Vector3(q * 0.15, 0.55, 0.05), Vector3(q * 0.17, 0.20, 0.04)], [0.12, 0.095, 0.085], 110, 0.7, 0.12)
	buendel(s, rng, [Vector3(0, 0.80, 0.02), Vector3(0, 0.98, 0.03), Vector3(0, 1.26, 0.05), Vector3(0, 1.50, 0.02), Vector3(0, 1.62, 0.0)], [0.22, 0.165, 0.255, 0.22, 0.11], 300, 0.3, 0.06)
	buendel(s, rng, [Vector3(0, 1.02, 0.03), Vector3(0, 0.90, 0.03), Vector3(0, 0.74, 0.03)], [0.17, 0.23, 0.30], 130, 0.9, 0.12)
	buendel(s, rng, [Vector3(0.12, 1.47, 0.02), arm * 0.55 + Vector3(0, 0.66, 0.02), arm], [0.12, 0.095, 0.075], 110, 1.1, 0.15)
	buendel(s, rng, [Vector3(-0.12, 1.47, 0.02), arm2 * 0.55 + Vector3(0, 0.66, 0.02), arm2], [0.12, 0.095, 0.075], 110, 1.1, 0.15)
	buendel(s, rng, [Vector3(0, 1.56, 0.01), Vector3(0, 1.68, 0.03), Vector3(0, 1.80, 0.03), Vector3(0, 1.90, 0.01)], [0.09, 0.145, 0.150, 0.10], 130, 0.8, 0.07)
	seil(h, Vector3(0, 1.00, 0.03), Vector3.UP, 0.185, 3.0)
	seil(h, Vector3(0, 1.585, 0.01), Vector3.UP, 0.115, 2.0)
	seil(h, Vector3(0, 0.12, 0.0), Vector3.UP, 0.085, 4.0, 0.018)
	for q in [arm, arm2]:
		seil(h, q * 0.86 + Vector3(0, 0.21, 0.01), q, 0.088, 2.0)
	for q in [-1.0, 1.0]:
		seil(h, Vector3(q * 0.17, 0.32, 0.04), Vector3.UP, 0.098, 2.0)
	# Schraege Stricke ueber die Brust
	rohr(h, [Vector3(-0.17, 1.52, 0.12), Vector3(0.0, 1.28, 0.32), Vector3(0.18, 1.02, 0.12)], [0.015, 0.015, 0.015], SEIL, 5)
	if kopf == 0:      # Eimer, umgestuelpt und schief
		var t: Transform3D = Transform3D(Basis(Vector3.BACK, 0.16) * Basis(Vector3.RIGHT, 0.10), Vector3(0.01, 1.76, 0.02))
		rohr(h, [t * Vector3(0, 0, 0), t * Vector3(0, 0.27, 0)], [0.205, 0.165], Color(0.52, 0.40, 0.30), 14)
		for y in [0.045, 0.21]:
			seil(h, t * Vector3(0, y, 0), t.basis.y, 0.200 - y * 0.13, 1.0, 0.017, Color(0.14, 0.13, 0.14))
	elif kopf == 1:    # Blechhut mit Nasensteg
		rohr(h, [Vector3(0, 1.78, 0.02), Vector3(0, 1.86, 0.02), Vector3(0.01, 1.97, 0.02), Vector3(0.02, 2.13, 0.0)], [0.200, 0.180, 0.110, 0.010], Color(0.24, 0.24, 0.28), 14)
		seil(h, Vector3(0, 1.79, 0.02), Vector3.UP, 0.200, 1.0, 0.020, Color(0.15, 0.14, 0.16))
	else:              # Topf mit zwei krummen Aesten: sie sollen die Drachenmaid darstellen
		rohr(h, [Vector3(0, 1.80, 0.02), Vector3(0, 1.91, 0.02), Vector3(0, 1.98, 0.02)], [0.185, 0.160, 0.06], Color(0.30, 0.25, 0.24), 14)
		for q in [-1.0, 1.0]:
			rohr(h, [Vector3(q * 0.13, 1.88, 0.0), Vector3(q * 0.25, 1.97, -0.02), Vector3(q * 0.29, 2.10, -0.04), Vector3(q * 0.24, 2.24, -0.02)], [0.036, 0.032, 0.024, 0.007], Color(0.60, 0.50, 0.38), 7)
	s.index()
	h.index()
	var lappen: ArrayMesh = null
	if mit_tuch:       # Wappenrock: von den Schultern bis ueber das Knie
		lappen = tuch(func(u: float, v: float) -> Vector3:
			var b: float = lerpf(0.21, 0.27, v)
			return Vector3((0.5 - u) * 2.0 * b, 1.54 - 0.92 * v, 0.22 + 0.11 * sin(minf(v * 2.6, 1.0) * PI * 0.5) - 0.22 * pow(absf(u - 0.5) * 2.0, 2.0) * (1.0 - 0.6 * v)))
	return {"stroh": s.commit(), "holz": h.commit(), "tuch": lappen}


# --- Floss und Attrappe ---------------------------------------------------------------------------

func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	_rng.seed = 733
	floss = Node3D.new()
	szene._buehne.add_child(floss)
	var h: SurfaceTool = neu()
	# Staemme laengs, drei Querhoelzer, Seile an jeder Kreuzung
	for i in 8:
		var x: float = -1.82 + 0.52 * i
		var a: float = 3.0 + _rng.randf_range(-0.25, 0.30)
		var b: float = 3.0 + _rng.randf_range(-0.25, 0.30)
		var r: float = _rng.randf_range(0.24, 0.28)
		var ton: Color = HOLZ[_rng.randi_range(0, 3)].darkened(0.12)
		var weg: Array = [Vector3(x, 0.10, -a), Vector3(x + _rng.randf_range(-0.03, 0.03), 0.10, 0), Vector3(x, 0.10, b)]
		rohr(h, weg, [r * 0.92, r, r * 0.95], ton, 11)
		var einzeln: SurfaceTool = neu()
		rohr(einzeln, weg, [r * 0.92, r, r * 0.95], ton, 11)
		_stamm("Stamm_%d" % i, einzeln, 120.0)
	for z in [-2.2, 0.0, 2.2]:
		var quer: SurfaceTool = neu()
		for st: SurfaceTool in [h, quer]:
			rohr(st, [Vector3(-2.35, 0.42, z), Vector3(2.35, 0.42, z + 0.06)], [0.10, 0.10], HOLZ[1], 8)
		_stamm("Balken_%d" % (staemme.size() - 7), quer, 30.0)
		for i in 8:
			seil(h, Vector3(-1.82 + 0.52 * i, 0.26, z), Vector3(0.6, 0, 1), 0.24, 1.6, 0.026)
	# Bojenpfosten mit Seil ringsum
	for e in [[-2.15, -2.7], [2.15, -2.7], [2.15, 2.7], [-2.15, 2.7]]:
		var pfosten: SurfaceTool = neu()
		for st: SurfaceTool in [h, pfosten]:
			rohr(st, [Vector3(e[0], 0.1, e[1]), Vector3(e[0] * 1.02, 1.05, e[1])], [0.07, 0.06], HOLZ[3], 7)
		_stamm("Pfosten_%d" % (staemme.size() - 10), pfosten, 5.0)
	leine(h, Vector3(-2.17, 0.95, -2.7), Vector3(-2.17, 0.95, 2.7), 0.25, 0.03)
	leine(h, Vector3(2.17, 0.95, -2.7), Vector3(2.17, 0.95, 2.7), 0.25, 0.03)
	h.index()
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = h.commit()
	inst.material_override = holz()
	floss.add_child(inst)
	rumpf = inst
	_attrappe()
	_truemmer = load("res://tools/trailer/strand_truemmer.gd").new()
	_truemmer.aufstellen(szene, self)


func _stamm(name: String, st: SurfaceTool, masse: float) -> void:
	st.index()
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = st.commit()
	inst.material_override = holz()
	inst.visible = false
	floss.add_child(inst)
	staemme.append({"knoten": inst, "name": name, "ruhe": Transform3D(), "mitte": inst.mesh.get_aabb().get_center(), "masse": masse})


## Ein Teil: Netz um den eigenen Ursprung, Lage unter dem Floss
func _teil(name: String, st: SurfaceTool, mat: Material, wo: Vector3, masse: float, netz: ArrayMesh = null) -> MeshInstance3D:
	if netz == null:
		st.index()
		netz = st.commit()
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = name
	inst.mesh = netz
	inst.material_override = mat
	inst.position = wo
	floss.add_child(inst)
	teile.append({"knoten": inst, "name": name, "ruhe": inst.transform, "mitte": netz.get_aabb().get_center(), "masse": masse})
	return inst


## Bretterwand breit x hoch, Bretter laufen laengs x, etwas schief und ungleich lang; Mitte im Ursprung, Dicke in z
func _wand(st: SurfaceTool, breit: float, hoch: float, reihen: int, lage: Transform3D = Transform3D()) -> void:
	for i in reihen:
		var y: float = hoch * ((i + 0.5) / reihen - 0.5)
		brett(st, Vector3(breit * _rng.randf_range(0.97, 1.06), hoch / reihen * 0.93, 0.05), lage * Transform3D(Basis(Vector3.BACK, _rng.randf_range(-0.014, 0.014)), Vector3(_rng.randf_range(-0.05, 0.05), y, _rng.randf_range(-0.012, 0.012))),
			HOLZ[_rng.randi_range(0, 3)])
	for x in [-0.38, 0.38]:
		brett(st, Vector3(0.11, hoch * 1.04, 0.05), lage * Transform3D(Basis(), Vector3(breit * x, 0, 0.05)), HOLZ[3])


## Scheibenrad aus Brettern, dunkler Reifen, Nabe; Achse x
func _rad(st: SurfaceTool, r: float) -> void:
	for i in 5:
		var z: float = r * 2.0 * ((i + 0.5) / 5.0 - 0.5)
		var l: float = 2.0 * sqrt(maxf(r * r - z * z, 0.0)) * 0.99
		brett(st, Vector3(0.10, l, r * 0.4 * 0.96), Transform3D(Basis(), Vector3(0, 0, z)), HOLZ[(i * 3 + 1) % 4])
	var p: Array = []
	var d: Array = []
	for i in 25:
		p.append(Vector3(0, cos(TAU * i / 24.0), sin(TAU * i / 24.0)) * r)
		d.append(0.075)
	rohr(st, p, d, DUNKEL, 6, false)
	rohr(st, [Vector3(-0.16, 0, 0), Vector3(0.16, 0, 0)], [0.17, 0.17], DUNKEL, 10)
	for w in [0.5, -0.5]:
		brett(st, Vector3(0.15, r * 1.75, 0.10), Transform3D(Basis(Vector3.RIGHT, w), Vector3.ZERO), DUNKEL.lightened(0.10))


## Korb ohne Boden: Ringe aus Weidenruten; Schornstein
func _korb(st: SurfaceTool, hoch: float, r0: float, r1: float) -> void:
	for i in 6:
		var u: float = (i + 0.5) / 6.0
		rohr(st, [Vector3(0, hoch * (u - 0.085), 0), Vector3(0, hoch * u, 0), Vector3(0, hoch * (u + 0.085), 0)], [lerpf(r0, r1, u) - 0.02, lerpf(r0, r1, u) + 0.025, lerpf(r0, r1, u) - 0.02], DUNKEL if i % 2 == 0 else DUNKEL.lightened(0.16), 12, i == 5)


func _attrappe() -> void:
	var h: StandardMaterial3D = holz()
	var stroh: ShaderMaterial = _szene._stoff("strand_stroh", {"wind": 1.6})
	var st: SurfaceTool = neu()
	const BODEN: float = 0.52
	# Kasten
	st = neu()
	for i in 7:
		brett(st, Vector3(0.27, 0.07, 3.9 + _rng.randf_range(-0.1, 0.1)), Transform3D(Basis(), Vector3(-0.87 + 0.29 * i, 0, 0)), HOLZ[i % 4])
	_teil("Boden", st, h, Vector3(0, BODEN + 0.50, 0), 90.0)
	for q in [-1.0, 1.0]:
		st = neu()
		_wand(st, 3.7, 0.92, 4, Transform3D(Basis(Vector3.UP, PI * 0.5 * q), Vector3.ZERO))
		_teil("Seite_" + ("L" if q > 0 else "R"), st, h, Vector3(q * 1.02, BODEN + 1.0, -0.1), 40.0)
	st = neu()
	_wand(st, 2.0, 0.95, 4, Transform3D(Basis(Vector3.RIGHT, -0.42), Vector3.ZERO))
	_teil("Bug", st, h, Vector3(0, BODEN + 1.02, 1.90), 30.0)
	st = neu()
	_wand(st, 2.0, 0.95, 4, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	_teil("Heck", st, h, Vector3(0, BODEN + 1.0, -1.98), 30.0)
	st = neu()
	for i in 8:
		brett(st, Vector3(2.15, 0.06, 0.42), Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.03, 0.03)), Vector3(0, 0, -1.72 + 0.46 * i)), HOLZ[(i * 3) % 4])
	_teil("Deck", st, h, Vector3(0, BODEN + 1.50, 0), 70.0)
	# Raeder und Achsen
	for z in [1.25, -1.30]:
		st = neu()
		rohr(st, [Vector3(-1.45, 0, 0), Vector3(1.45, 0, 0)], [0.09, 0.09], DUNKEL, 8)
		_teil("Achse_" + ("V" if z > 0 else "H"), st, h, Vector3(0, BODEN + 0.86, z), 25.0)
		for q in [-1.0, 1.0]:
			st = neu()
			_rad(st, 0.86)
			_teil("Rad_" + ("V" if z > 0 else "H") + ("L" if q > 0 else "R"), st, h, Vector3(q * 1.38, BODEN + 0.86, z), 45.0)
	# Turm und krummes Kanonenrohr aus drei Faessern
	st = neu()
	for i in 4:
		_wand(st, 1.15, 0.55, 2, Transform3D(Basis(Vector3.UP, PI * 0.5 * i), Vector3.ZERO) * Transform3D(Basis(), Vector3(0, 0, 0.55)))
	brett(st, Vector3(1.2, 0.05, 1.2), Transform3D(Basis(), Vector3(0, 0.28, 0)), HOLZ[1])
	_teil("Turm", st, h, Vector3(0, BODEN + 1.82, 0.45), 40.0)
	var rohrweg: Array = [Vector3(0, 0, 0), Vector3(0.05, 0.10, 0.95), Vector3(-0.03, 0.33, 1.85), Vector3(0.04, 0.40, 2.70)]
	for i in 3:
		st = neu()
		var a: Vector3 = rohrweg[i]
		var b: Vector3 = rohrweg[i + 1]
		var r: float = 0.34 - 0.03 * i
		rohr(st, [Vector3.ZERO, (b - a) * 0.5, (b - a) * 1.03], [r * 0.92, r * 1.08, r * 0.92], [DUNKEL.lightened(0.05), DUNKEL.lightened(0.18), DUNKEL.lightened(0.05)][i], 14)
		for u in [0.12, 0.88]:
			seil(st, (b - a) * u, b - a, r * 0.97, 1.5, 0.035)
		if i == 2:
			rohr(st, [(b - a) * 0.95, (b - a) * 1.12], [0.40, 0.42], DUNKEL, 14)
			rohr(st, [(b - a) * 1.10, (b - a) * 1.125], [0.27, 0.27], Color(0.02, 0.02, 0.02), 14)
		_teil("Rohr_%d" % (i + 1), st, h, Vector3(0, BODEN + 2.05, 0.75) + a, 22.0)
	# Kessel: eine Rolle Stroh quer hinter dem Turm, mit Seil umwickelt
	st = neu()
	buendel(st, _rng, [Vector3(0, 0, -0.85), Vector3(0, 0, 0), Vector3(0, 0, 0.75)], [0.50, 0.56, 0.50], 420, 0.6, 0.14, 0.045)
	for z in [-0.5, 0.0, 0.45]:
		seil(st, Vector3(0, 0, z), Vector3(0, 0, 1), 0.585, 2.0, 0.030, Color(0.35, 0.26, 0.16, 0.0))
	_teil("Kessel", st, stroh, Vector3(0, BODEN + 2.05, -0.95), 35.0)
	# Schornsteine: je zwei Koerbe
	for q in [-1.0, 1.0]:
		st = neu()
		_korb(st, 0.80, 0.23, 0.20)
		_teil("Schlot_unten_" + ("L" if q > 0 else "R"), st, h, Vector3(q * 0.42, BODEN + 2.45, -1.25), 9.0)
		st = neu()
		_korb(st, 0.70, 0.20, 0.33)
		var o: MeshInstance3D = _teil("Schlot_oben_" + ("L" if q > 0 else "R"), st, h, Vector3(q * 0.42, BODEN + 3.24, -1.25), 9.0)
		o.rotation = Vector3(0.05, 0, -0.10 * q)
		teile[-1]["ruhe"] = o.transform
	# Strohballen auf Deck und zwischen den Raedern
	for b in [[Vector3(0.72, BODEN + 1.72, -0.35), 0.0], [Vector3(-0.74, BODEN + 1.72, -0.2), 0.2], [Vector3(0.0, BODEN + 1.72, 1.62), PI * 0.5]]:
		st = neu()
		buendel(st, _rng, [Vector3(0, 0, -0.38), Vector3(0, 0, 0), Vector3(0, 0, 0.38)], [0.22, 0.25, 0.22], 130, 0.9, 0.14, 0.04)
		seil(st, Vector3.ZERO, Vector3(0, 0, 1), 0.27, 1.5, 0.022, Color(0.35, 0.26, 0.16, 0.0))
		var inst: MeshInstance3D = _teil("Ballen", st, stroh, b[0], 12.0)
		inst.rotation.y = b[1]
		teile[-1]["ruhe"] = inst.transform
	# Gemaltes Gebiss auf einem gelben Tuch vor dem Bug
	var gebiss: ArrayMesh = tuch(func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 2.1, 0.55 - 1.30 * v, 0.24 * (1.0 - v) * -1.0 + 0.30 * v), 12, 8)
	_teil("Gebiss", null, _szene._stoff("strand_tuch", {"gebiss": 1.0, "schlag": 0.07, "weht": Vector3.ZERO}), Vector3(0, BODEN + 1.06, 2.12), 3.0, gebiss)
	# Fahne am Heck
	st = neu()
	rohr(st, [Vector3.ZERO, Vector3(0.03, 1.1, 0), Vector3(0, 2.2, 0)], [0.045, 0.040, 0.030], HOLZ[2], 7)
	_teil("Mast", st, h, Vector3(-0.85, BODEN + 1.5, -1.85), 6.0)
	var fahne: ArrayMesh = tuch(func(u: float, v: float) -> Vector3: return Vector3(-v * 0.35, 2.15 - u * 0.62 * (1.0 - 0.55 * v), -v * 1.05), 5, 12)
	_teil("Fahne", null, _szene._stoff("strand_tuch", {"schlag": 0.16, "weht": Vector3.ZERO, "eigen": 3.0}), Vector3(-0.85, BODEN + 1.5, -1.85), 1.0, fahne)


## Lage des Flosses auf dem Wasser zur Zeit t; im Sturm schaukelt es staerker, zuletzt zieht es die Wasserhose heran und reisst am Bug
func lage(zeit: float) -> Transform3D:
	var h: Array[float] = []
	for d in [Vector2(2.6, 0), Vector2(-2.6, 0), Vector2(0, 2.6), Vector2(0, -2.6)]:
		h.append(_szene._wasser(ORT.x + d.x, ORT.z + d.y, zeit))
	var hoch: float = (h[0] + h[1] + h[2] + h[3]) * 0.25 + 0.06 * sin(zeit * 1.25) + 0.03 * sin(zeit * 2.1 + 1.0)
	var nick: float = atan2(h[3] - h[2], 5.2) * 0.7 + 0.030 * sin(zeit * 1.10 + 0.6)
	var roll: float = atan2(h[0] - h[1], 5.2) * 0.7 + 0.038 * sin(zeit * 0.93)
	var gier: float = DREH + 0.03 * sin(zeit * 0.4)
	if zeit > 11.0:
		var weht: float = Zeit.wind(zeit)
		var nah: float = smoothstep(14.3, 15.4, zeit) * (1.0 - smoothstep(17.1, 18.2, zeit))
		hoch += 0.10 * weht * sin(zeit * 2.7) + 0.20 * nah * sin(zeit * 6.1)
		nick += (0.050 * weht + 0.080 * nah) * sin(zeit * 2.9 + 0.4) + 0.07 * nah * sin(zeit * 7.3)
		roll += (0.065 * weht + 0.090 * nah) * sin(zeit * 2.3 + 2.0) + 0.06 * nah * sin(zeit * 6.7 + 1.0)
		gier += 0.10 * weht * sin(zeit * 1.3) - 0.35 * nah
		var ruck: float = smoothstep(Zeit.RISS - 0.12, Zeit.RISS, zeit) * (1.0 - smoothstep(Zeit.RISS + 0.12, Zeit.RISS + 0.45, zeit))
		hoch += 0.55 * ruck
		nick -= 0.16 * ruck
	return Transform3D(Basis.from_euler(Vector3(nick, 0.0, roll)) * Basis(Vector3.UP, gier), ORT + Vector3.UP * (hoch - 0.02))


func stellen(zeit: float) -> void:
	floss.transform = lage(zeit)
	_truemmer.stellen(zeit)
