extends RefCounted

## Trailer Nr. 8: das Lesepult der Fuchsmagierin und ihr Buch. Modell (Pult, Einband): gymnastikschuh/einheiten/film_pult.py; Papier, Blaetter und
## Baendchen rechnet dieses Skript je Bild. Erst schlaegt sie ein Blatt um (Zeit.BLATT), ab Zeit.DURCH.x blaettert der Wind des Schreins das Buch auf,
## die Zeichen gluehen und beleuchten sie von unten.
## Achsen des Buchs: x = ihre Linke, y aus den Seiten heraus, z zum Kopf der Seiten; Ursprung = Zeit.BUCH.

const Welt: GDScript = preload("res://tools/trailer/grosse_welt.gd")
const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const Kreis: GDScript = preload("res://tools/trailer/moor_kreis.gd")
const Zeit: GDScript = preload("res://tools/trailer/moor_zeit.gd")
const SEITE: Vector2 = Zeit.BUCH_SEITE
const AUFLAGE: float = -0.036       # Oberseite des Einbands (film_pult.py)
const BLOCK: float = 0.046          # Dicke des Papiers an der Woelbung
const RAND: float = 0.020           # und am Rand
const S: int = 22                   # Schritte vom Falz zum Rand
const V: int = 6                    # Schritte vom Fuss zum Kopf der Seite
const LAGE: float = 0.0006          # Abstand liegender Blaetter
## Blatt 0 schlaegt sie selbst um, die uebrigen der Wind: Beginn, Dauer
const WIND: Array = [[8.16, 0.95], [8.46, 0.85], [8.68, 0.80], [8.92, 0.75], [9.10, 0.80], [9.34, 0.75], [9.54, 0.80], [9.78, 0.85], [9.98, 0.85], [10.24, 0.90],
	[10.52, 0.95], [10.88, 1.10], [11.32, 1.30]]
const LICHT: Color = Color(0.66, 0.36, 1.0)
const EBENE: int = 8                # nur ihre Figur steht zusaetzlich auf dieser Ebene: das Leuchten der Seiten trifft nur sie

var _buch: Transform3D = Transform3D.IDENTITY
var _lage: Transform3D = Transform3D.IDENTITY
var _blaetter: MeshInstance3D = null
var _band: MeshInstance3D = null
var _papier: Array[ShaderMaterial] = []
var _lampe: OmniLight3D = null
var _winkel: PackedFloat32Array = PackedFloat32Array()      # Steigung des ruhenden Blatts rechts, je Schritt
var _schritt: float = 0.0                                    # Laenge eines Schritts
var _ecken: PackedInt32Array = PackedInt32Array()


func aufstellen(szene: SceneTree) -> void:
	var fuss: Vector3 = Vector3(Zeit.FUECHSIN.x, szene._boden(Zeit.FUECHSIN.x, Zeit.FUECHSIN.y) - 0.01, Zeit.FUECHSIN.y)
	_lage = Transform3D(Basis(Vector3.UP, Zeit.FUECHSIN_DREHUNG), fuss)
	_buch = _lage * Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(Zeit.BUCH_NEIGUNG)), Zeit.BUCH)
	_pult(szene)
	_gras_weg(szene)
	_ruhe()
	var bild: ImageTexture = Welt.bild(Figuren.WERKSTATT + "trailer/modelle/lectern_page.png")
	for art in [{}, {"links": 1.0}, {"schnitt": 1.0}]:
		_papier.append(szene._stoff("moor_seite", {"seiten": bild}.merged(art)))
	var block: ArrayMesh = _block()
	for i in 3:
		block.surface_set_material(i, _papier[i])
	_teil(szene, block)
	_blaetter = _teil(szene, null)
	_band = _teil(szene, null)
	var seide: StandardMaterial3D = StandardMaterial3D.new()
	seide.albedo_color = Color(0.62, 0.05, 0.16)
	seide.roughness = 0.45
	seide.cull_mode = BaseMaterial3D.CULL_DISABLED
	seide.backlight_enabled = true
	seide.backlight = Color(0.20, 0.02, 0.05)
	_band.material_override = seide
	_lampe = OmniLight3D.new()
	_lampe.light_color = LICHT
	_lampe.omni_range = 1.7
	_lampe.omni_attenuation = 1.1
	_lampe.light_specular = 0.2
	_lampe.light_cull_mask = EBENE
	szene._buehne.add_child(_lampe)
	_lampe.position = _buch * Vector3(0.0, 0.12, 0.10)
	if szene._teile.has("moor_fuechsin"):
		for mi: MeshInstance3D in szene._teile["moor_fuechsin"]._figur.find_children("*", "MeshInstance3D", true, false):
			mi.layers |= EBENE


func _teil(szene: SceneTree, netz: Mesh) -> MeshInstance3D:
	var inst: MeshInstance3D = szene._setzen(netz, null, Vector3.ZERO, true)
	inst.transform = _buch
	inst.layers = 4                 # wie die Fuechsin: ihre Aufhellung gilt auch hier
	return inst


func _pult(szene: SceneTree) -> void:
	var pult: Node3D = Figuren.laden("trailer/modelle/lectern.glb")
	szene._buehne.add_child(pult)
	pult.transform = _lage
	var stein: Dictionary = {"fels": Welt.bild("D:/game/Populous-TheEnd/assets/textures/terrain/rock.png"), "dichte": 1.6, "kerben": 0.8, "moos": 0.55, "flechten": 0.5}
	var metall: Callable = func(ton: Color, rau: float) -> StandardMaterial3D:
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = ton
		m.metallic = 0.55
		m.roughness = rau
		return m
	var leder: StandardMaterial3D = StandardMaterial3D.new()
	leder.albedo_color = Color(0.105, 0.040, 0.110)
	leder.roughness = 0.62
	var holz: ShaderMaterial = szene._stoff("moor_blatt_holz")
	var stoffe: Dictionary = {
		"Pult_Stein": szene._stoff("moor_stein", stein.merged({"zeichen": Vector4(0.0, 0.34, 0.68, 0.085), "glut": 0.9})),
		"Pult_Siegel": szene._stoff("moor_stein", stein.merged({"siegel": Vector3(0.0, 0.0, 0.080), "stamm": Kreis._spirale(), "glut": 0.9, "moos": 0.0}, true)),
		"Pult_Tafel": szene._stoff("moor_stein", stein.merged({"zeichen": Vector4(0.0, 0.0, 0.0, 0.066), "ringsum": 1.0, "glut": 0.9, "moos": 0.0}, true)),
		"Pult_Holz": holz, "Pult_Leiste": holz, "Pult_Wulst": holz,
		"Pult_Eisen": metall.call(Color(0.17, 0.15, 0.18), 0.50), "Pult_Naegel": metall.call(Color(0.26, 0.23, 0.26), 0.42),
		"Buch_Einband": leder, "Buch_Ecken": metall.call(Color(0.62, 0.42, 0.17), 0.36)}
	for mi: MeshInstance3D in pult.find_children("*", "MeshInstance3D", true, false):
		mi.layers |= 4
		mi.material_override = stoffe[mi.mesh.surface_get_material(0).resource_name]


## Wo der Fuss steht, waechst kein Halm hindurch.
func _gras_weg(szene: SceneTree) -> void:
	var ort: Vector3 = _lage * Vector3(0.0, 0.0, 0.52)
	for inst: MultiMeshInstance3D in szene._buehne.find_children("*", "MultiMeshInstance3D", false, false):
		for i in inst.multimesh.instance_count:
			var lage: Transform3D = inst.multimesh.get_instance_transform(i)
			if Vector2(lage.origin.x - ort.x, lage.origin.z - ort.z).length() < 0.30:
				inst.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), lage.origin - Vector3(0, 3, 0)))


## Hoehe des liegenden Papiers ueber dem Einband, u = 0 im Falz .. 1 am Rand: steil aus dem Falz, dann in weitem Bogen nach aussen fallend.
static func _hoch(u: float) -> float:
	var auf: float = BLOCK * (0.10 + 0.90 * pow(sin(minf(u / 0.22, 1.0) * PI * 0.5), 0.8))
	return auf - (BLOCK - RAND) * pow(maxf(0.0, (u - 0.22) / 0.78), 1.6)


## Das ruhende Blatt als Folge gleich langer Schritte.
func _ruhe() -> void:
	const FEIN: int = 1200
	var weg: PackedFloat32Array = PackedFloat32Array([0.0])
	for i in FEIN:
		weg.append(weg[i] + Vector2(SEITE.x / FEIN, _hoch((i + 1.0) / FEIN) - _hoch(float(i) / FEIN)).length())
	_schritt = weg[FEIN] / S
	var alt: Vector2 = Vector2(0.0, _hoch(0.0))
	var j: int = 0
	for i in S:
		while j < FEIN and weg[j] < (i + 1.0) * _schritt:
			j += 1
		var neu: Vector2 = Vector2(SEITE.x * j / FEIN, _hoch(float(j) / FEIN))
		_winkel.append((neu - alt).angle())
		alt = neu
	for b in S:
		for v in V:
			var e: int = b * (V + 1) + v
			_ecken.append_array([e, e + 1, e + V + 1, e + 1, e + V + 2, e + V + 1])


## Die beiden ruhenden Papierbloecke: Oberseite rechts, links, Schnittkanten.
func _block() -> ArrayMesh:
	var netz: ArrayMesh = ArrayMesh.new()
	const N: int = 28
	for s: float in [-1.0, 1.0]:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in N + 1:
			var u: float = float(i) / N
			var steigt: float = (_hoch(minf(u + 0.004, 1.0)) - _hoch(maxf(u - 0.004, 0.0))) / (SEITE.x * (minf(u + 0.004, 1.0) - maxf(u - 0.004, 0.0)))
			for v in 2:
				st.set_normal(Vector3(-s * steigt, 1.0, 0.0).normalized())
				st.set_uv(Vector2(u, 1.0 - v))
				st.set_uv2(Vector2(WIND.size() + 1, 0) if s < 0.0 else Vector2.ZERO)
				st.add_vertex(Vector3(s * u * SEITE.x, AUFLAGE + _hoch(u), (v - 0.5) * SEITE.y))
		for i in N:
			var e: int = i * 2
			for k in ([0, 2, 1, 1, 2, 3] if s < 0.0 else [0, 1, 2, 1, 3, 2]):
				st.add_index(e + k)
		st.commit(netz)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var feld: Callable = func(a: Vector3, b: Vector3, ha: float, hb: float, nach: Vector3, ua: float, ub: float) -> void:
		for e in [[a, 0.0, ua], [b, 0.0, ub], [a, ha, ua], [a, ha, ua], [b, 0.0, ub], [b, hb, ub]]:
			st.set_normal(nach)
			st.set_uv(Vector2(e[2], e[1]))
			st.add_vertex(e[0] + Vector3(0, e[1], 0))
	for s: float in [-1.0, 1.0]:
		for t: float in [-0.5, 0.5]:
			for i in N:
				var u: float = float(i) / N
				var w: float = (i + 1.0) / N
				feld.call(Vector3(s * u * SEITE.x, AUFLAGE, t * SEITE.y), Vector3(s * w * SEITE.x, AUFLAGE, t * SEITE.y), _hoch(u), _hoch(w), Vector3(0, 0, signf(t)), u, w)
		feld.call(Vector3(s * SEITE.x, AUFLAGE, -0.5 * SEITE.y), Vector3(s * SEITE.x, AUFLAGE, 0.5 * SEITE.y), RAND, RAND, Vector3(s, 0, 0), 0.0, 1.4)
	st.commit(netz)
	return netz


## Kraft des Winds: kommt mit dem Strom, legt sich, wenn sie sich wieder senkt.
static func _wind(zeit: float) -> float:
	return smoothstep(Zeit.DURCH.x - 0.15, Zeit.DURCH.x + 0.6, zeit) * lerpf(1.0, 0.25, smoothstep(10.6, 12.4, zeit))


## Querschnitt eines Blatts auf der Hoehe v (-0,5 Fuss .. 0,5 Kopf): Punkte vom Falz zum Rand. w = 0 liegt rechts .. 1 liegt links.
func _bogen(nr: int, w: float, v: float, zeit: float) -> PackedVector2Array:
	var frei: float = sin(PI * w)
	var wind: float = _wind(zeit)
	var hand: bool = nr == 0
	# ihre Hand fuehrt den Rand; im Wind hebt sich erst der Rand, jenseits der Senkrechten schleppt er nach
	var biegt: float = 0.86 if hand else 0.50 * cos(PI * w) + 0.10
	# liegende Blaetter obenauf: der Rand hebt sich in Stoessen
	var obenauf: float = 0.0
	if not hand:
		obenauf = exp(-maxf(WIND[nr - 1][0] - zeit, 0.0) / 0.25) if w < 0.5 else exp(-maxf(zeit - WIND[nr - 1][0] - WIND[nr - 1][1], 0.0) / 0.25)
	var hebt: float = wind * obenauf * 0.13 * (0.55 + 0.45 * sin(zeit * 17.0 + nr * 1.9 + v * 2.2)) * (1.0 - frei) * (1.0 if w < 0.5 else -1.0)
	var lagen: PackedFloat32Array = PackedFloat32Array()
	for i in S:
		var s: float = (i + 0.5) / S
		var x: float = w + biegt * frei * (s - 0.5) + hebt * s * s
		if not hand:
			x += wind * frei * s * (0.085 * sin(TAU * (1.15 * s - 2.6 * zeit) + v * 1.6) + 0.10 * v * sin(zeit * 9.0 + 0.6 * nr))
		lagen.append(lerpf(_winkel[i], PI - _winkel[i], x))
	var dreht: float = 0.0
	var punkte: PackedVector2Array = _lauf(lagen, 0.0)
	if hand:                          # der Rand laeuft gleichmaessig auf dem Halbkreis um den Falz
		var ruht: float = atan2(_hoch(1.0) - _hoch(0.0), SEITE.x)
		for k in 4:
			dreht += lerpf(ruht, PI - ruht, w) - (punkte[S] - punkte[0]).angle()
			punkte = _lauf(lagen, dreht)
	var ab: float = LAGE * lerpf(WIND.size() + 1 - nr, nr + 2, w)
	for i in S + 1:
		var p: Vector2 = punkte[i]
		punkte[i] = Vector2(p.x, maxf(p.y, _hoch(minf(absf(p.x) / SEITE.x, 1.0))) + ab)
	return punkte


func _lauf(lagen: PackedFloat32Array, dreht: float) -> PackedVector2Array:
	var p: Vector2 = Vector2(0.0, _hoch(0.0))
	var aus: PackedVector2Array = PackedVector2Array([p])
	for i in S:
		p += Vector2.from_angle(lagen[i] + dreht * smoothstep(0.0, 0.25, (i + 0.5) / S)) * _schritt
		aus.append(p)
	return aus


## Wie weit Blatt nr umgeschlagen ist (0 .. 1).
static func _um(nr: int, zeit: float) -> float:
	if nr == 0:
		return smoothstep(Zeit.BLATT.x, Zeit.BLATT.y, zeit)
	var u: float = clampf((zeit - WIND[nr - 1][0]) / WIND[nr - 1][1], 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


## Aussenkante des Blatts, das sie umschlaegt, auf halber Hoehe der Seite (Welt); hier sitzen ihre Finger.
func blattrand(zeit: float) -> Vector3:
	var p: Vector2 = _bogen(0, _um(0, zeit), 0.0, zeit)[S]
	return _buch * Vector3(-p.x, AUFLAGE + p.y, 0.0)


func _blaetter_bauen(zeit: float) -> ArrayMesh:
	var orte: PackedVector3Array = PackedVector3Array()
	var senkrecht: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()
	var ecken: PackedInt32Array = PackedInt32Array()
	for nr in WIND.size() + 1:
		var ab: int = orte.size()
		var w: float = _um(nr, zeit)
		var reihen: Array[PackedVector2Array] = []
		for v in V + 1:
			reihen.append(_bogen(nr, w, float(v) / V - 0.5, zeit))
		var ort: Callable = func(i: int, v: int) -> Vector3:
			return Vector3(-reihen[v][i].x, AUFLAGE + reihen[v][i].y, (float(v) / V - 0.5) * SEITE.y)
		for i in S + 1:
			for v in V + 1:
				orte.append(ort.call(i, v))
				var laengs: Vector3 = ort.call(mini(i + 1, S), v) - ort.call(maxi(i - 1, 0), v)
				var hoch: Vector3 = ort.call(i, mini(v + 1, V)) - ort.call(i, maxi(v - 1, 0))
				senkrecht.append(hoch.cross(laengs).normalized() * -1.0)
				uv.append(Vector2(float(i) / S, 1.0 - float(v) / V))
				uv2.append(Vector2(nr % 3, (nr + 1) % 3))
		for e in _ecken:
			ecken.append(ab + e)
	var feld: Array = []
	feld.resize(Mesh.ARRAY_MAX)
	feld[Mesh.ARRAY_VERTEX] = orte
	feld[Mesh.ARRAY_NORMAL] = senkrecht
	feld[Mesh.ARRAY_TEX_UV] = uv
	feld[Mesh.ARRAY_TEX_UV2] = uv2
	feld[Mesh.ARRAY_INDEX] = ecken
	var netz: ArrayMesh = ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, feld)
	netz.surface_set_material(0, _papier[0])
	return netz


## Lesebaendchen: liegt auf ihrer linken Seite, faellt ueber den Rand und haengt am Pult herab; im Wind weht es aus.
func _band_bauen(zeit: float) -> ArrayMesh:
	const TEILE: int = 26
	const LANG: float = 0.27
	const BREIT: float = 0.0085
	var ab: Vector3 = _buch.basis.inverse() * Vector3.DOWN
	var wind: float = _wind(zeit)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 9:                       # auf der Seite
		var u: float = lerpf(0.30, 1.0, i / 8.0)
		var p: Vector3 = Vector3(u * SEITE.x, AUFLAGE + _hoch(u) + 0.0006, lerpf(0.02, -0.055, u))
		for q in [-BREIT, BREIT]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p + Vector3(0, 0, q))
	var ort: Vector3 = Vector3(SEITE.x, AUFLAGE + RAND + 0.0006, -0.055)
	for i in TEILE:
		var l: float = (i + 1.0) / TEILE
		var faellt: float = lerpf(12.0, 84.0, smoothstep(0.10, 0.34, l))
		var weht: float = wind * smoothstep(0.08, 0.5, l) * (46.0 + 20.0 * sin(zeit * 7.3 - l * 5.0) + 13.0 * sin(zeit * 11.9 - l * 8.0 + 1.0))
		var w: float = deg_to_rad(faellt - weht + 1.5 * sin(zeit * 1.7 - l * 2.0) * l)
		var quer: float = 0.16 * wind * l * sin(zeit * 6.1 - l * 4.0)
		var weg: Vector3 = (Vector3.RIGHT * cos(w) + ab * sin(w) + Vector3.BACK * quer).normalized()
		ort += weg * LANG / TEILE
		var breite: Vector3 = Vector3.BACK.rotated(weg, wind * l * 0.9 * sin(zeit * 5.2 - l * 6.0))
		for q in [-BREIT, BREIT]:
			st.set_normal(breite.cross(weg).normalized())
			st.add_vertex(ort + breite * q)
	return st.commit()


func stellen(zeit: float) -> void:
	_blaetter.mesh = _blaetter_bauen(zeit)
	_band.mesh = _band_bauen(zeit)
	var kraft: float = smoothstep(Zeit.DURCH.x - 0.1, Zeit.DURCH.x + 1.3, zeit)
	var ruhig: float = smoothstep(10.6, 12.2, zeit)
	for m in _papier:
		m.set_shader_parameter("kraft", kraft * lerpf(1.0, 0.75, ruhig))
		m.set_shader_parameter("hauch", 0.30)
	# das Licht zittert mit den Blaettern
	var zittert: float = 1.0 + 0.13 * sin(zeit * 13.1) * sin(zeit * 7.7 + 1.0) * _wind(zeit)
	_lampe.light_energy = lerpf(0.10, 0.60 * zittert, kraft) * lerpf(1.0, 0.45, ruhig)
