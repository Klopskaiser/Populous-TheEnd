extends RefCounted

## Trailer Nr. 7, 5 bis 8 s: unter den Palmen liest ein Priester aus dem offenen Buch, hebt die Rechte, und die Braves vor ihm sinken
## nacheinander auf die Knie. Weiter hinten ueben drei weitere Priester: hier wird ausgebildet. Figuren: einheiten/film_predigt.py.
## Alles haengt nur an der Bildzeit; Priester und Braves sind je Bild fuer sich berechenbar.

const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const Zeit: GDScript = preload("res://tools/trailer/strand_zeit.gd")
const STAMM: Color = Color(0.16, 0.56, 0.20)
const HAUT: Array[Color] = [Color(1, 1, 1), Color(0.84, 0.78, 0.74), Color(1.12, 1.10, 1.08), Color(0.66, 0.58, 0.54), Color(0.95, 0.90, 0.84), Color(0.54, 0.46, 0.42)]
const HAAR: Array[Color] = [Color(1, 1, 1), Color(0.45, 0.42, 0.42), Color(1.9, 1.6, 1.2), Color(1.6, 0.95, 0.65), Color(0.7, 0.66, 0.62), Color(2.2, 2.1, 2.0)]

## Der Prediger: x, z und der Punkt, zu dem er steht. HEBT in film_predigt.py: die Rechte geht bei 5,45 bis 6,05 s hoch, der Clip laeuft um SPAET spaeter.
const PREDIGER: Vector2 = Vector2(5.55, 1.70)
const SPAET: float = 0.35
const GEMEINDE: Vector2 = Vector2(5.45, -2.0)
## Blick zur Lamia: hin, dort, weg, vorbei (s)
const AUFBLICK: Array[float] = [6.25, 6.60, 7.00, 7.50]
## Er kniet so weit hinter seinem Stand (Mitte des Koerpers, m)
const RUECK: float = 0.33
## Braves: x, z (Stand), Beginn des Kniens (s), Clip, Tempo, Haut, Haar, kurzes Haar
const BRAVES: Array = [
	[4.55, -0.55, 6.15, "b", 1.00, 0, 1, false],
	[5.50, -0.95, 6.45, "a", 0.94, 3, 1, true],
	[6.45, -0.70, 6.30, "c", 1.05, 2, 3, false],
	[7.35, -0.35, 6.65, "a", 1.00, 1, 4, false],
	[3.95, -1.85, 5.80, "c", 0.92, 5, 1, true],
	[5.00, -2.35, 6.00, "a", 1.04, 4, 0, false],
	[6.25, -2.20, 7.20, "b", 0.86, 0, 2, false],         # zoegert und folgt als Letzter
	[4.15, -3.55, -9.0, "b", 1.00, 1, 0, true],
	[5.55, -3.80, -9.0, "a", 1.00, 2, 5, false],
]
## Schueler weiter hinten: x, z, Blickpunkt, Versatz im Clip (s)
const SCHUELER: Array = [
	[9.5, 2.0, Vector2(9.9, -1.0), 2.6],
	[10.7, 3.1, Vector2(9.0, 1.6), 7.4],
	[11.2, -1.2, Vector2(8.0, -0.2), 10.2],
]
## Eigene Lichtebene: die Lampen hellen nur die Gemeinde auf, sie hebt sich so vom Hain und vom Tempel ab
const EBENE: int = 1 << 6
## Lampen: Ort, Farbe, Staerke, Reichweite
const LAMPEN: Array = [[Vector3(2.6, 3.4, 3.4), Color(1.0, 0.92, 0.78), 2.6, 9.0], [Vector3(9.6, 3.6, 4.4), Color(1.0, 0.92, 0.80), 2.2, 7.0]]
## Feuerschalen und Standarten (x, z)
const SCHALEN: Array[Vector2] = [Vector2(7.20, 2.05), Vector2(3.60, -4.55)]
const STANDARTEN: Array = [[8.45, 1.45, 0.15]]

var _szene: SceneTree
var _prediger: Dictionary = {}
var _schueler: Array = []
var _braves: Array = []
var _feuer: Array = []
## Was im aufkommenden Sturm flattert: [Stoff, Name des Reglers, Ruhe, Sturm]
var _wehend: Array = []
var _stroh: StandardMaterial3D
var _holz: StandardMaterial3D


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	_stoffe()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 707
	var priester: Node3D = Figuren.laden("trailer/modelle/priest_sermon.glb")
	var priester_fern: Node3D = _leicht(priester)
	Figuren.stufen(priester)
	_prediger = _figur(priester, _platz(PREDIGER, GEMEINDE, 1.04), 2, 1, false, rng)
	_matte(PREDIGER, atan2(GEMEINDE.x - PREDIGER.x, GEMEINDE.y - PREDIGER.y), Vector2(1.25, 1.05), true)
	for i in SCHUELER.size():
		var s: Array = SCHUELER[i]
		var m: Dictionary = _figur(priester_fern, _platz(Vector2(s[0], s[1]), s[2], 0.97 + 0.03 * i), [3, 4, 1][i], [4, 2, 0][i], false, rng)
		m["ab"] = s[3]
		_schueler.append(m)
	priester.free()
	priester_fern.free()
	var brave: Node3D = Figuren.laden("trailer/modelle/brave_kneel.glb")
	Figuren.hose(brave)         # im Knien und von der Seite schliesst der Schurz nicht
	for f in brave.find_child("Hose", true, false).mesh.get_surface_count():
		brave.find_child("Hose", true, false).mesh.surface_get_material(f).albedo_color = Color(0.30, 0.17, 0.09)
	var brave_fern: Node3D = _leicht(brave)
	Figuren.stufen(brave)
	for i in BRAVES.size():
		var b: Array = BRAVES[i]
		var ort: Vector2 = Vector2(b[0], b[1])
		var zu: Vector2 = PREDIGER + Vector2(rng.randf_range(-0.25, 0.25), 0.0)
		var m: Dictionary = _figur(brave if i < 4 else brave_fern, _platz(ort, zu, rng.randf_range(0.95, 1.05)), b[5], b[6], b[7], rng)
		m["plan"] = b
		m["stand"] = m["figur"].transform
		_braves.append(m)
		var hin: Vector2 = (zu - ort).normalized()
		_matte(ort - hin * RUECK, atan2(hin.x, hin.y) + rng.randf_range(-0.12, 0.12), Vector2(0.78, 1.15), false)
	brave.free()
	brave_fern.free()
	for l in LAMPEN:
		var licht: OmniLight3D = OmniLight3D.new()
		licht.light_color = l[1]
		licht.light_energy = l[2]
		licht.omni_range = l[3]
		licht.light_cull_mask = EBENE
		licht.light_specular = 0.2
		_szene._buehne.add_child(licht)
		licht.position = l[0]
	for s in SCHALEN:
		_schale(s)
	for s in STANDARTEN:
		_standarte(Vector2(s[0], s[1]), s[2])


func _stoffe() -> void:
	_stroh = StandardMaterial3D.new()
	_stroh.albedo_color = Color(0.74, 0.56, 0.30)
	_stroh.vertex_color_use_as_albedo = true
	_stroh.roughness = 0.95
	_stroh.cull_mode = BaseMaterial3D.CULL_DISABLED
	_holz = StandardMaterial3D.new()
	_holz.albedo_color = Color(0.30, 0.19, 0.11)
	_holz.roughness = 0.85


func _platz(ort: Vector2, zu: Vector2, gross: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(zu.x - ort.x, zu.y - ort.y)).scaled(Vector3.ONE * gross), Vector3(ort.x, _szene._boden(ort.x, ort.y) + 0.012, ort.y))


## Figur mit eigener Haut, eigenem Haar und eigener Breite.
func _figur(vorlage: Node3D, wo: Transform3D, haut: int, haar: int, kurz: bool, rng: RandomNumberGenerator) -> Dictionary:
	var figur: Node3D = vorlage.duplicate()
	_szene._buehne.add_child(figur)
	var breit: float = rng.randf_range(0.97, 1.06)
	figur.transform = wo * Transform3D(Basis.from_scale(Vector3(breit, 1.0, breit)), Vector3.ZERO)
	for mi: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 1.5
		mi.layers = 1 | EBENE
		if mi.name == "Haar" and kurz:
			mi.visible = false
		for i in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null or not (mat.resource_name in ["nah_haut", "nah_haar"]):
				continue
			var eigen: BaseMaterial3D = mat.duplicate()
			var ton: Color = HAUT[haut] if mat.resource_name == "nah_haut" else HAAR[haar]
			eigen.albedo_color = Color(mat.albedo_color.r * ton.r, mat.albedo_color.g * ton.g, mat.albedo_color.b * ton.b)
			mi.set_surface_override_material(i, eigen)
	return {"figur": figur, "spieler": Figuren.spieler(figur), "knochen": Figuren.skelett(figur), "eigen": rng.randf() * 20.0}


## Figur mit rund einem Zehntel der Punkte (wie in kolonne.gd): jedes Netz wird je Bild von den Knochen verformt, auch wenn man es klein sieht.
func _leicht(mann: Node3D) -> Node3D:
	var figur: Node3D = mann.duplicate()
	for mi: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
		var alt: ArrayMesh = mi.mesh
		var neu: ArrayMesh = ArrayMesh.new()
		for f in alt.get_surface_count():
			var a: Array = alt.surface_get_arrays(f)
			var flagge: int = alt.surface_get_format(f) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			var voll: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			if voll.size() > 4000:
				var stufen: ImporterMesh = ImporterMesh.new()
				stufen.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", flagge)
				stufen.generate_lods(40.0, 60.0, [])
				for n in stufen.get_surface_lod_count(0):
					if voll.size() * 0.14 < stufen.get_surface_lod_indices(0, n).size() or a[Mesh.ARRAY_INDEX] == voll:
						a[Mesh.ARRAY_INDEX] = stufen.get_surface_lod_indices(0, n)
				a = _gepackt(a)
			neu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flagge)
			neu.surface_set_material(f, alt.surface_get_material(f))
		mi.mesh = neu
	return figur


## Wirft alle Punkte weg, die kein Dreieck mehr braucht.
static func _gepackt(a: Array) -> Array:
	var platz: Dictionary = {}
	var ecken: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in ecken.size():
		if not platz.has(ecken[i]):
			platz[ecken[i]] = platz.size()
		ecken[i] = platz[ecken[i]]
	var punkte: int = a[Mesh.ARRAY_VERTEX].size()
	for art in Mesh.ARRAY_INDEX:
		if a[art] == null:
			continue
		var je: int = a[art].size() / punkte
		var neu: Variant = a[art].duplicate()
		neu.resize(platz.size() * je)
		for alt in platz:
			for j in je:
				neu[platz[alt] * je + j] = a[art][alt * je + j]
		a[art] = neu
	a[Mesh.ARRAY_INDEX] = ecken
	return a


## Strohmatte aus Streifen, folgt dem Sand; beim Prediger mit gruenem Rand.
func _matte(ort: Vector2, dreh: float, mass: Vector2, gruen: bool) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quer: Vector2 = Vector2(cos(dreh), -sin(dreh))
	var laengs: Vector2 = Vector2(sin(dreh), cos(dreh))
	const N: int = 14
	const M: int = 6
	for j in N * 2:
		var v: float = (int(j * 0.5) + j % 2) / float(N) - 0.5
		var streif: float = 1.0 if int(j * 0.5) % 2 == 0 else 0.74
		for i in M + 1:
			var u: float = float(i) / M - 0.5
			var p: Vector2 = ort + quer * u * mass.x * (1.0 + 0.012 * sin(j * 2.4)) + laengs * v * mass.y
			var rand: bool = gruen and (i == 0 or i == M or j < 4 or j > N * 2 - 5)
			st.set_color((STAMM.srgb_to_linear() * 1.6 if rand else Color(1, 1, 1)) * streif)
			st.add_vertex(Vector3(p.x, _szene._boden(p.x, p.y) + 0.014, p.y))
	for j in range(0, N * 2, 2):
		for i in M:
			var a: int = j * (M + 1) + i
			for k in [a, a + 1, a + M + 1, a + 1, a + M + 2, a + M + 1]:
				st.add_index(k)
	st.generate_normals()
	_szene._setzen(st.commit(), _stroh, Vector3.ZERO)


func _stab(von: Vector3, bis: Vector3, dick: float, mat: Material) -> void:
	var z: CylinderMesh = CylinderMesh.new()
	z.top_radius = dick * 0.85
	z.bottom_radius = dick
	z.height = von.distance_to(bis)
	z.radial_segments = 10
	var inst: MeshInstance3D = _szene._setzen(z, mat, (von + bis) * 0.5, true)
	inst.basis = Basis(Quaternion(Vector3.UP, (bis - von).normalized()))


## Eiserne Schale auf drei gekreuzten Staeben, darin eine kleine Flamme.
func _schale(ort: Vector2) -> void:
	var fuss: Vector3 = Vector3(ort.x, _szene._boden(ort.x, ort.y), ort.y)
	for i in 3:
		var w: float = TAU * i / 3.0 + 0.4
		_stab(fuss + Vector3(cos(w) * 0.30, -0.05, sin(w) * 0.30), fuss + Vector3(-cos(w) * 0.17, 0.98, -sin(w) * 0.17), 0.020, _holz)
	var eisen: StandardMaterial3D = StandardMaterial3D.new()
	eisen.albedo_color = Color(0.14, 0.12, 0.11)
	eisen.metallic = 0.5
	eisen.roughness = 0.55
	var topf: CylinderMesh = CylinderMesh.new()
	topf.top_radius = 0.25
	topf.bottom_radius = 0.11
	topf.height = 0.15
	_szene._setzen(topf, eisen, fuss + Vector3(0, 0.90, 0), true)
	for i in 2:
		var q: QuadMesh = QuadMesh.new()
		q.size = Vector2(0.9, 1.0)
		q.center_offset = Vector3(0, 0.5, 0)
		var f: MeshInstance3D = _szene._setzen(q, _szene._stoff("strand_predigt_flamme", {"eigen": _feuer.size() * 3.7 + i * 1.9}), fuss + Vector3(0.05 * i, 0.93, 0.0))
		f.scale = Vector3.ONE * (0.62 - 0.16 * i)
		_wehend.append([f.material_override, "sturm", 0.0, 1.0])
		f.extra_cull_margin = 1.0
	var licht: OmniLight3D = OmniLight3D.new()
	licht.light_color = Color(1.0, 0.55, 0.20)
	licht.omni_range = 3.2
	licht.light_specular = 0.2
	_szene._buehne.add_child(licht)
	licht.position = fuss + Vector3(0, 1.25, 0)
	_feuer.append(licht)


func _standarte(ort: Vector2, dreh: float) -> void:
	var fuss: Vector3 = Vector3(ort.x, _szene._boden(ort.x, ort.y), ort.y)
	# Das Tuch zeigt zum flachen Wasser, von dort sieht die Kamera her
	var lage: Basis = Basis(Vector3.UP, atan2(-2.4 - ort.x, 5.0 - ort.y) + dreh)
	_stab(fuss - Vector3(0, 0.2, 0), fuss + Vector3(0, 2.75, 0), 0.032, _holz)
	_stab(fuss + lage * Vector3(-0.40, 2.55, 0.04), fuss + lage * Vector3(0.40, 2.55, 0.04), 0.020, _holz)
	var gold: StandardMaterial3D = StandardMaterial3D.new()
	gold.albedo_color = Color(0.86, 0.64, 0.24)
	gold.metallic = 0.6
	gold.roughness = 0.35
	var kugel: SphereMesh = SphereMesh.new()
	kugel.radius = 0.07
	kugel.height = 0.14
	_szene._setzen(kugel, gold, fuss + Vector3(0, 2.80, 0), true)
	var tuch: PlaneMesh = PlaneMesh.new()
	tuch.orientation = PlaneMesh.FACE_Z
	tuch.size = Vector2(0.70, 1.25)
	tuch.subdivide_width = 8
	tuch.subdivide_depth = 18
	tuch.center_offset = Vector3(0, -0.625, 0)
	var inst: MeshInstance3D = _szene._setzen(tuch, _szene._stoff("strand_predigt_tuch", {"farbe": STAMM, "eigen": ort.x * 2.0}), fuss + lage * Vector3(0, 2.55, 0.06), true)
	inst.basis = lage
	_wehend.append([inst.material_override, "wind", 1.0, 3.4])
	inst.extra_cull_margin = 0.5


func stellen(zeit: float) -> void:
	_predigen(_prediger, zeit - SPAET)
	_aufblicken(zeit)
	_zur_bucht(_prediger, zeit, 11.35)
	for s in _schueler:
		_predigen(s, zeit + s["ab"])
		_zur_bucht(s, zeit, 11.2)
	for b in _braves:
		_knien(b, zeit)
		_zur_bucht(b, zeit, 11.0)
	var boe: float = smoothstep(11.0, 12.6, zeit)
	for w in _wehend:
		w[0].set_shader_parameter(w[1], lerpf(w[2], w[3], boe))
	for i in _feuer.size():
		_feuer[i].light_energy = 0.9 + 0.22 * sin(zeit * 13.0 + i * 2.0) + 0.14 * sin(zeit * 23.7 + i)


func _predigen(m: Dictionary, t: float) -> void:
	m["knochen"].reset_bone_poses()
	_clip(m["spieler"], "predigt", fposmod(t, 12.0))


static func _clip(sp: AnimationPlayer, name: String, t: float) -> void:
	sp.play(name)
	sp.seek(clampf(t, 0.0, sp.current_animation_length - 0.001), true)
	sp.pause()


## Der Prediger sieht kurz zur vorbeigleitenden Lamia hinueber: erst die Augen im Kopf, dann Hals und Brust.
func _aufblicken(zeit: float) -> void:
	var k: Skeleton3D = _prediger["knochen"]
	var figur: Node3D = _prediger["figur"]
	var hin: Vector3 = figur.transform.affine_inverse() * _szene._lamia(zeit).origin
	var gier: float = clampf(atan2(hin.x, hin.z), -1.5, 1.5)
	var u: float = smoothstep(AUFBLICK[0], AUFBLICK[1], zeit) * (1.0 - smoothstep(AUFBLICK[2], AUFBLICK[3], zeit))
	var frueh: float = smoothstep(AUFBLICK[0] - 0.05, AUFBLICK[1] - 0.10, zeit) * (1.0 - smoothstep(AUFBLICK[2], AUFBLICK[3] - 0.1, zeit))
	_drehen(k, "chest", gier * 0.12 * u, 0.0, 0.0)
	_drehen(k, "neck", gier * 0.36 * u, 0.0, 0.0)
	_drehen(k, "head", gier * 0.42 * frueh, 0.05 * u, 0.0)


## Vor dem Sturm drehen sich die Koepfe einer nach dem anderen zur Bucht, die Schultern ein wenig mit.
func _zur_bucht(m: Dictionary, zeit: float, ab: float) -> void:
	ab += 0.6 * fposmod(m["eigen"] * 0.37, 1.0)
	var u: float = smoothstep(ab, ab + 0.55, zeit)
	if u <= 0.0:
		return
	var hose: Vector2 = Zeit.hose_ort(zeit)
	var hin: Vector3 = m["figur"].transform.affine_inverse() * Vector3(hose.x, 2.0, hose.y)
	var gier: float = clampf(atan2(hin.x, hin.z), -1.5, 1.5) * u
	_drehen(m["knochen"], "chest", gier * 0.22, 0.0, 0.0)
	_drehen(m["knochen"], "neck", gier * 0.34, -0.05 * u, 0.0)
	_drehen(m["knochen"], "head", gier * 0.38, -0.06 * u, 0.0)


func _knien(m: Dictionary, zeit: float) -> void:
	var b: Array = m["plan"]
	var k: Skeleton3D = m["knochen"]
	var e: float = m["eigen"]
	var t: float = (zeit - b[2]) * b[4]
	k.reset_bone_poses()
	_clip(m["spieler"], "knien_" + b[3], t)
	var unten: float = smoothstep(1.2, 2.3, t)
	# Alle wiegen sich im Takt der Predigt, jeder ein wenig versetzt; im Knien nur noch aus der Huefte
	var takt: float = sin(zeit * 1.75 + 0.35 * sin(e))
	var ruhig: float = 1.0 - 0.8 * smoothstep(-0.2, 0.3, t) * (1.0 - unten)
	var stand: Transform3D = m["stand"]
	m["figur"].transform = Transform3D(stand.basis * Basis(Vector3.BACK, 0.016 * takt * (1.0 - smoothstep(-0.3, 0.3, t))), stand.origin)
	_drehen(k, "spine", 0.03 * sin(zeit * 0.6 + e), 0.02 * sin(zeit * 1.75 + 1.0) * ruhig, 0.045 * takt * ruhig)
	_drehen(k, "chest", 0.0, 0.015 * sin(zeit * 1.5 + e), -0.015 * takt * ruhig)
	# Blick zum Priester hinauf, je Figur mehr oder weniger gesenkt; auf die erhobene Hand sehen alle
	var hand: float = smoothstep(5.65 + SPAET, 6.05 + SPAET, zeit - 0.03 * fposmod(e, 5.0)) * (1.0 - smoothstep(7.4 + SPAET, 8.4 + SPAET, zeit))
	var senkt: float = 0.10 * sin(e * 3.0) * unten + 0.04 * sin(zeit * 0.9 + e)
	_drehen(k, "neck", 0.05 * sin(zeit * 0.5 + e), 0.4 * senkt - 0.07 * hand - 0.05 * unten, 0.0)
	_drehen(k, "head", 0.08 * sin(zeit * 0.43 + e * 2.0), 0.6 * senkt - 0.13 * hand - 0.10 * unten, 0.03 * takt)


## Zusatzdrehung auf die Haltung aus dem Clip; der Knochen laeuft entlang seiner y-Achse.
static func _drehen(k: Skeleton3D, name: String, gier: float, nick: float, neig: float) -> void:
	var i: int = k.find_bone(name)
	k.set_bone_pose_rotation(i, k.get_bone_pose_rotation(i) * Quaternion(Vector3.UP, gier) * Quaternion(Vector3.RIGHT, nick) * Quaternion(Vector3.BACK, neig))
