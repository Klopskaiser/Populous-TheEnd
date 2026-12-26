extends RefCounted

## Trailer Nr. 8: die Ritualkammer fuer die Naehe, nach dem Spielmodell (tools/gebaeude, ritual()): runde Plattform, niedrige Ringmauer mit
## Durchlass vorn (+z), sechs Menhire, hinten die Stele mit dem Stammeszeichen, in der Mitte der Altar mit der schwebenden violetten Kugel.

const Welt: GDScript = preload("res://tools/trailer/grosse_welt.gd")
const RUND: float = 4.45           # Halbmesser der Plattform
const KREIS: float = 3.15          # auf dem die Menhire stehen
const HOCH: float = 0.80           # Oberkante der Plattform
const KUGEL: Vector3 = Vector3(0, 2.95, 0)
## Winkel (Grad, 90 = vorn +z) und Hoehe wie im Modell
## Stele: halbe Breite, Hoehe, halbe Tiefe; sie steht hinter den hinteren Menhiren
const STELE: Vector3 = Vector3(0.64, 3.95, 0.17)
const STELE_Z: float = -3.42
## Ringmauer: Mitte (Halbmesser), halbe Dicke, halber Winkel des Durchlasses, Hoehe ueber der Plattform
const MAUER: Vector4 = Vector4(4.12, 0.23, 0.37, 0.60)
const STEINE: Array = [[-325.0, 2.75], [-15.0, 3.15], [-65.0, 3.55], [-115.0, 3.55], [-165.0, 3.15], [-215.0, 2.75]]

var _szene: SceneTree = null
var _licht: OmniLight3D = null
var _kugel: MeshInstance3D = null
var _schalen: Array[OmniLight3D] = []


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	var fels: ImageTexture = Welt.bild("D:/game/Populous-TheEnd/assets/textures/terrain/rock.png")
	var stein: Callable = func(werte: Dictionary) -> ShaderMaterial: return szene._stoff("moor_stein", {"fels": fels}.merged(werte))
	var rau: FastNoiseLite = FastNoiseLite.new()
	rau.seed = 3
	rau.frequency = 0.8
	rau.fractal_octaves = 4
	# Plattform in zwei Stufen
	szene._setzen(_drehkoerper([[RUND + 0.45, 0.0], [RUND + 0.45, 0.52], [RUND + 0.41, 0.57], [RUND + 0.02, 0.59], [RUND, HOCH - 0.04], [RUND - 0.04, HOCH],
		[2.0, HOCH + 0.004], [0.0, HOCH + 0.004]], 144, rau, 0.03),
		stein.call({"moos": 0.7, "dichte": 0.6, "platten": 1.0, "kerben": 0.6}), Vector3.ZERO, true)
	_mauer(stein)
	# Menhire, eigene Saat: jeder ein behauener Findling
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9
	for i in STEINE.size():
		var w: float = deg_to_rad(STEINE[i][0])
		var inst: MeshInstance3D = szene._setzen(_menhir(20 + i, STEINE[i][1]), stein.call({"moos": 0.7, "kerben": 1.0,
			"flechten": 1.0, "zeichen": Vector4(0.0, 0.55, STEINE[i][1] - 0.75, 0.42), "glut": 1.0}),
			Vector3(cos(w) * KREIS, HOCH - 0.06, sin(w) * KREIS), true)
		# UV.x = 0 zeigt zur Mitte
		inst.basis = Basis(Vector3.UP, atan2(-cos(w), -sin(w))) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-3.0, 4.0)))
	# Stele mit dem Stammeszeichen, hinten in der Achse des Durchlasses
	szene._setzen(_stele(), stein.call({"moos": 0.6, "kerben": 0.7, "flechten": 0.7, "glut": 0.9, "siegel": Vector3(0.0, STELE.y - STELE.x - 0.02, STELE.x * 0.80), "stamm": _spirale()}),
		Vector3(0, HOCH - 0.06, STELE_Z), true)
	# Altar
	szene._setzen(_drehkoerper([[1.15, 0.0], [1.15, 0.20], [1.10, 0.23], [0.0, 0.23]], 72, rau, 0.02), stein.call({"moos": 0.35, "dichte": 0.8, "kerben": 0.6}), Vector3(0, HOCH, 0), true)
	szene._setzen(_drehkoerper([[0.74, 0.0], [0.66, 0.25], [0.62, 0.70], [0.66, 0.88], [0.80, 0.98], [0.80, 1.08], [0.62, 1.12], [0.56, 1.06], [0.0, 1.05]], 72, rau, 0.02),
		stein.call({"moos": 0.25, "dichte": 0.8, "kerben": 0.7, "ringsum": 1.0, "zeichen": Vector4(3.0, 0.47, 0.0, 0.392), "glut": 1.4}), Vector3(0, HOCH + 0.2, 0), true)
	var glut: StandardMaterial3D = StandardMaterial3D.new()
	glut.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glut.albedo_color = Color(0.70, 0.42, 1.0) * 1.6
	var teich: CylinderMesh = CylinderMesh.new()
	teich.top_radius = 0.56
	teich.bottom_radius = 0.56
	teich.height = 0.02
	szene._setzen(teich, glut, Vector3(0, HOCH + 1.27, 0))
	var kugel: SphereMesh = SphereMesh.new()
	kugel.radius = 0.27
	kugel.height = 0.54
	_kugel = szene._setzen(kugel, szene._stoff("moor_kugel"), KUGEL)
	_licht = OmniLight3D.new()
	_licht.light_color = Color(0.62, 0.32, 1.0)
	_licht.omni_range = 11.0
	_licht.omni_attenuation = 1.3
	_licht.shadow_enabled = true
	szene._buehne.add_child(_licht)
	_licht.position = KUGEL
	_feuerschalen()


## Profil [Halbmesser, Hoehe] um die Hochachse; UV in Metern.
static func _drehkoerper(profil: Array, rund: int, rau: FastNoiseLite, tief: float, glatt: bool = false) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0 if glatt else -1)
	for j in profil.size() - 1:
		for i in rund:
			var e: Array = []
			for k in [[i, j], [i + 1, j], [i, j + 1], [i + 1, j + 1]]:
				var w: float = TAU * (k[0] % rund) / rund
				var a: Array = profil[k[1]]
				var p: Vector3 = Vector3(cos(w) * a[0], a[1], sin(w) * a[0])
				p += Vector3(cos(w), 0.0, sin(w)) * rau.get_noise_3dv(p * 2.2) * tief * 2.0
				e.append([p, Vector2(TAU * k[0] / rund * 0.624, a[1])])
			for k in [0, 1, 2, 1, 3, 2]:
				st.set_uv(e[k][1])
				st.add_vertex(e[k][0])
	st.generate_normals()
	return st.commit()


## Trockenmauer: vier Lagen Bruchsteine im Verband, oben breite Decksteine, dahinter ein dunkler Kern, damit nirgends Licht durchscheint.
func _mauer(stein: Callable) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9
	const ARTEN: int = 7
	var lagen: Array = []
	for i in ARTEN:
		lagen.append([])
	var dazu: Callable = func(w: float, y: float, halb: Vector3, raus: float = 0.0) -> void:
		var b: Basis = Basis(Vector3.UP, PI * 0.5 - w + rng.randf_range(-0.05, 0.05)) \
			* Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), PI if rng.randf() < 0.5 else 0.0, rng.randf_range(-0.045, 0.045)))
		lagen[rng.randi_range(0, ARTEN - 1)].append(Transform3D(b * Basis.from_scale(halb), Vector3(cos(w), 0, sin(w)) * (MAUER.x + raus) + Vector3(0, HOCH + y, 0)))
	var a0: float = PI * 0.5 + MAUER.z
	var a1: float = PI * 2.5 - MAUER.z
	var hoch: Array[float] = [0.165, 0.150, 0.135, 0.120]
	var y: float = -0.01
	for lage in 4:
		var h: float = hoch[lage]
		var w: float = a0 + (0.02 if lage % 2 == 0 else -0.03)
		while w < a1:
			var b: float = rng.randf_range(0.12, 0.25) if lage < 3 else rng.randf_range(0.21, 0.36)
			b = minf(b, maxf((a1 - w) * MAUER.x * 0.5, 0.10))
			dazu.call(w + b / MAUER.x, y + h * 0.5 + rng.randf_range(-0.008, 0.008),
				Vector3(b * 1.05, h * 0.545, MAUER.y * (1.0 if lage < 3 else 1.12) * rng.randf_range(0.94, 1.06)), rng.randf_range(-0.015, 0.015))
			w += b * 2.0 / MAUER.x
		y += h
	# Pfeiler am Durchlass: drei grosse Quader, auf dem linken steht die Feuerschale
	for s in [-1.0, 1.0]:
		var w: float = PI * 0.5 + s * (MAUER.z - 0.035)
		dazu.call(w, 0.13, Vector3(0.25, 0.150, 0.29))
		dazu.call(w, 0.38, Vector3(0.23, 0.135, 0.27))
		dazu.call(w, 0.585, Vector3(0.28, 0.095, 0.31))
	var stoff: ShaderMaterial = stein.call({"moos": 0.75, "dichte": 0.9, "kerben": 0.9, "flechten": 0.8, "einzel": 1.0})
	for i in ARTEN:
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _bruchstein(40 + i)
		mm.instance_count = lagen[i].size()
		for k in lagen[i].size():
			mm.set_instance_transform(k, lagen[i][k])
		var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = stoff
		_szene._buehne.add_child(inst)
	# Kern
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const TEILE: int = 90
	for i in TEILE:
		var e: Array[Vector3] = []
		for k in [i, i + 1]:
			var w: float = lerpf(a0 + 0.01, a1 - 0.01, float(k) / TEILE)
			for q in [Vector2(-0.15, 0.0), Vector2(-0.15, 0.50), Vector2(0.15, 0.50), Vector2(0.15, 0.0)]:
				e.append(Vector3(cos(w) * (MAUER.x + q.x), HOCH + q.y, sin(w) * (MAUER.x + q.x)))
		for k in 3:
			for v in [k, k + 1, k + 5, k, k + 5, k + 4]:
				st.add_vertex(e[v])
	st.generate_normals()
	var kern: StandardMaterial3D = StandardMaterial3D.new()
	kern.albedo_color = Color(0.05, 0.045, 0.05)
	kern.roughness = 1.0
	kern.cull_mode = BaseMaterial3D.CULL_DISABLED
	_szene._setzen(st.commit(), kern, Vector3.ZERO, false)


## Eiserne Schale mit ruhiger violetter Flamme und kleinem Schein, nur auf dem linken Pfeiler: rechts stuende sie von Bild 160 bis 310 erst hinter
## Unterarm und Buch der Fuchsmagierin, dann genau auf ihrer rechten Hand und zuletzt neben ihrem Gesicht
func _feuerschalen() -> void:
	var eisen: StandardMaterial3D = StandardMaterial3D.new()
	eisen.albedo_color = Color(0.10, 0.085, 0.095)
	eisen.metallic = 0.75
	eisen.roughness = 0.48
	var glut: StandardMaterial3D = StandardMaterial3D.new()
	glut.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glut.albedo_color = Color(0.52, 0.22, 1.0) * 1.1
	var form: ArrayMesh = _drehkoerper([[0.0, 0.0], [0.13, 0.0], [0.135, 0.025], [0.055, 0.055], [0.05, 0.10], [0.10, 0.125], [0.19, 0.175], [0.245, 0.245], [0.265, 0.30], [0.285, 0.305],
		[0.285, 0.325], [0.255, 0.325], [0.235, 0.265], [0.0, 0.255]], 40, FastNoiseLite.new(), 0.0, true)
	var glutbett: CylinderMesh = CylinderMesh.new()
	glutbett.top_radius = 0.215
	glutbett.bottom_radius = 0.215
	glutbett.height = 0.012
	var tafel: QuadMesh = QuadMesh.new()
	tafel.size = Vector2(0.62, 0.86)
	tafel.center_offset = Vector3(0, 0.40, 0)
	for s in [-1.0]:
		var ort: Vector3 = schale(s)
		_szene._setzen(form, eisen, ort, true)
		_szene._setzen(glutbett, glut, ort + Vector3(0, 0.282, 0))
		_szene._setzen(tafel, _szene._stoff("moor_flamme", {"eigen": 3.0 + 4.3 * s}), ort + Vector3(0, 0.27, 0))
		var licht: OmniLight3D = OmniLight3D.new()
		licht.light_color = Color(0.60, 0.34, 1.0)
		licht.omni_range = 2.8
		licht.omni_attenuation = 1.4
		licht.light_specular = 0.4
		_szene._buehne.add_child(licht)
		licht.position = ort + Vector3(0, 0.62, 0)
		_schalen.append(licht)


## Fuss der Feuerschale links (-1) oder rechts (1) vom Durchlass, von vorn gesehen
static func schale(seite: float) -> Vector3:
	var w: float = PI * 0.5 - seite * (MAUER.z - 0.035)
	return Vector3(cos(w) * MAUER.x, HOCH + 0.675, sin(w) * MAUER.x)


## Das Zeichen ist im Spiel 64 Punkte gross; hier vergroessert, der Shader zieht die Kante scharf.
static func _spirale() -> ImageTexture:
	var bild: Image = Image.load_from_file("D:/game/Populous-TheEnd/assets/models/buildings/ritual_chamber_stamm_spirale.png")
	bild.convert(Image.FORMAT_RGB8)
	bild.resize(512, 512, Image.INTERPOLATE_CUBIC)
	bild.generate_mipmaps()
	return ImageTexture.create_from_image(bild)


## Vielflaechner aus Ebenen (Normale, Abstand vom Ursprung), von der Hochachse aus abgetastet; `scharf` rundet die Kanten (gross = scharf).
## Zuletzt feine Unebenheit. UV.x = Meter quer, UV.y = Meter ueber dem Fuss; Zeichen nur, wo die Normale nach vorn (+z) zeigt (Shader).
static func _vielflach(ebenen: Array[Plane], hoch: float, kappe: float, rundum: int, reihen: int, scharf: float, rau: FastNoiseLite, tief: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const OBEN: int = 26
	for j in reihen + OBEN + 1:
		var von: Vector3 = Vector3(0, (hoch - kappe) * minf(float(j) / reihen, 1.0), 0)
		var steil: float = PI * 0.5 * maxf(0.0, float(j - reihen) / OBEN)
		for i in rundum + 1:
			var w: float = TAU * (i % rundum) / rundum - PI
			var weg: Vector3 = Vector3(sin(w) * cos(steil), sin(steil), cos(w) * cos(steil))
			var summe: float = 0.0
			for e in ebenen:
				var q: float = e.normal.dot(weg) / maxf(e.d - e.normal.dot(von), 0.001)
				if q > 0.0:
					summe += pow(q, scharf)
			var p: Vector3 = von + weg * pow(summe, -1.0 / scharf)
			p += Vector3(weg.x, weg.y, weg.z) * (rau.get_noise_3dv(p * 1.6) * tief + rau.get_noise_3dv(p * 7.0 + Vector3(5, 5, 5)) * tief * 0.35)
			st.set_uv(Vector2(p.x, p.y))
			st.add_vertex(p)
	for j in reihen + OBEN:
		for i in rundum:
			var q: int = j * (rundum + 1) + i
			for k in [q, q + rundum + 1, q + 1, q + 1, q + rundum + 1, q + rundum + 2]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


static func _rauschen(saat: int) -> FastNoiseLite:
	var rau: FastNoiseLite = FastNoiseLite.new()
	rau.seed = saat
	rau.frequency = 1.1
	rau.fractal_octaves = 4
	return rau


## Behauener Findling: flache Vorderseite (+z, dort stehen die Zeichen), schraege Seiten, abgeschlagene Kanten, schief abgebrochen.
static func _menhir(saat: int, hoch: float) -> ArrayMesh:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = saat * 7 + 3
	var e: Array[Plane] = []
	var dazu: Callable = func(n: Vector3, d: float) -> void: e.append(Plane(n.normalized(), d / n.length()))
	# Vorder- und Rueckseite, nach oben zurueckweichend
	dazu.call(Vector3(rng.randf_range(-0.04, 0.04), 0.035, 1), 0.31)
	dazu.call(Vector3(rng.randf_range(-0.12, 0.12), 0.055, -1), 0.31)
	dazu.call(Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.10, 0.16), -1), rng.randf_range(0.42, 0.50))
	# Seiten: je zwei Flaechen, die in halber Hoehe brechen
	for s in [-1.0, 1.0]:
		dazu.call(Vector3(s, rng.randf_range(0.02, 0.06), rng.randf_range(-0.18, 0.10)), rng.randf_range(0.50, 0.56))
		dazu.call(Vector3(s, rng.randf_range(0.10, 0.17), rng.randf_range(-0.25, 0.25)), rng.randf_range(0.70, 0.78) + 0.05 * (hoch - 3.0))
		# abgeschlagene Kanten vorn und hinten
		dazu.call(Vector3(s, rng.randf_range(-0.05, 0.10), rng.randf_range(0.8, 1.1)), rng.randf_range(0.70, 0.76))
		dazu.call(Vector3(s, rng.randf_range(-0.10, 0.16), rng.randf_range(-1.3, -0.8)), rng.randf_range(0.62, 0.72))
	# Ausbrueche: tiefere, stark geneigte Schlaege an Kanten
	for i in 4:
		var s: float = -1.0 if rng.randf() < 0.5 else 1.0
		var n: Vector3 = Vector3(s, rng.randf_range(0.25, 0.7), rng.randf_range(-1.1, -0.3) if i < 3 else rng.randf_range(0.7, 1.0)).normalized()
		dazu.call(n, n.dot(Vector3(s * 0.40, hoch * rng.randf_range(0.70, 0.95), signf(n.z) * 0.24)))
	# Kopf: eine schraege Bruchflaeche und zwei kleinere
	var kipp: float = rng.randf_range(0.14, 0.32) * (-1.0 if rng.randf() < 0.5 else 1.0)
	dazu.call(Vector3(kipp, 1, rng.randf_range(-0.22, 0.10)), hoch)
	dazu.call(Vector3(-kipp * 2.4, 1, rng.randf_range(-0.5, -0.1)), hoch + 0.07)
	dazu.call(Vector3(kipp * 3.2, 1, rng.randf_range(0.0, 0.5)), hoch + 0.12)
	return _vielflach(e, hoch, 0.42, 144, 120, 50.0, _rauschen(saat), 0.036)


## Stele: schlanke Platte mit rundem Kopf
static func _stele() -> ArrayMesh:
	var e: Array[Plane] = [Plane(Vector3(0, 0.012, 1).normalized(), STELE.z + 0.03), Plane(Vector3(0, 0.012, -1).normalized(), STELE.z + 0.03)]
	var mitte: Vector3 = Vector3(0, STELE.y - STELE.x, 0)
	for i in 13:
		var n: Vector3 = Vector3(cos(PI * i / 12.0), sin(PI * i / 12.0), 0)
		e.append(Plane(n, n.dot(mitte) + STELE.x))
	for s in [-1.0, 1.0]:
		var n: Vector3 = Vector3(s, 0.0, 1.0).normalized()          # gefaste Vorderkanten
		e.append(Plane(n, (STELE.x + STELE.z - 0.03) / sqrt(2.0)))
	return _vielflach(e, STELE.y, STELE.x, 160, 110, 60.0, _rauschen(77), 0.022)


## Bruchstein der Mauer: Quader von -1 bis 1 mit unregelmaessig abgeschlagenen Ecken
static func _bruchstein(saat: int) -> ArrayMesh:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = saat
	var rau: FastNoiseLite = _rauschen(saat)
	var e: Array[Plane] = []
	for n in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var schief: Vector3 = Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.06, 0.06), rng.randf_range(-0.12, 0.12))
		e.append(Plane((n + schief).normalized(), 0.97))
	for i in 7:
		var n: Vector3 = Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.8, 0.8), rng.randf_range(-1, 1)).normalized()
		e.append(Plane(n, (absf(n.x) + absf(n.y) + absf(n.z)) * rng.randf_range(0.76, 0.88)))
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const K: int = 9
	for f in 6:
		var a: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD][f]
		var u: Vector3 = Vector3(a.y, a.z, a.x)
		var v: Vector3 = a.cross(u)
		for j in K + 1:
			for i in K + 1:
				var weg: Vector3 = (a + u * tan((2.0 * i / K - 1.0) * PI * 0.25) + v * tan((2.0 * j / K - 1.0) * PI * 0.25)).normalized()
				var summe: float = 0.0
				for q in e:
					var g: float = q.normal.dot(weg) / q.d
					if g > 0.0:
						summe += pow(g, 26.0)
				var p: Vector3 = weg * pow(summe, -1.0 / 26.0)
				p *= 1.0 + 0.10 * rau.get_noise_3dv(p.snapped(Vector3.ONE * 0.0001) * 1.2)
				st.set_uv(Vector2(p.x, p.y))
				st.add_vertex(p)
		for j in K:
			for i in K:
				var q: int = f * (K + 1) * (K + 1) + j * (K + 1) + i
				for k in [q, q + K + 1, q + 1, q + 1, q + K + 1, q + K + 2]:
					st.add_index(k)
	st.generate_normals()
	return st.commit()


func stellen(zeit: float) -> void:
	_kugel.position = KUGEL + Vector3(0, 0.05 * sin(zeit * 1.1), 0)
	_licht.light_energy = 5.0 + 0.4 * sin(zeit * 2.3) + 0.25 * sin(zeit * 5.1)
	for i in _schalen.size():
		_schalen[i].light_energy = 1.1 + 0.10 * sin(zeit * 3.1 + i * 2.0) + 0.06 * sin(zeit * 7.3 + i * 5.0)
