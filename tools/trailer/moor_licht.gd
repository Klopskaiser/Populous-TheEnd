extends RefCounted

## Trailer Nr. 8: was aus den Aufgeloesten wird. Funken und feine Lichtfaeden loesen sich von der Oberflaeche des Braves (die Figur selbst zerfaellt in
## moor_aufloesen.gdshader), ziehen im Bogen zur Fuchsmagierin, legen sich um sie und vergehen; der Altar hellt dabei auf. Bahn: moor_faden.gdshaderinc.
## Braucht moor_leute (Orte) und moor_fuechsin (ziel()), wird nach beiden gestellt.

const Zeit: GDScript = preload("res://tools/trailer/moor_zeit.gd")
const Kreis: GDScript = preload("res://tools/trailer/moor_kreis.gd")
const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const FAEDEN: int = 60
const STUFEN: int = 110
const FUNKEN: int = 1500
const LICHT: Color = Color(0.60, 0.28, 1.0)

var _szene: SceneTree = null
var _stroeme: Array = []
var _altar: OmniLight3D = null
var _schein: MeshInstance3D = null


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	_altar = _lampe(Kreis.KUGEL + Vector3(0, -0.25, 0.45), 9.0)
	_schein = _tafel(Kreis.KUGEL, 3.4)


func _lampe(ort: Vector3, weit: float) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = LICHT
	l.omni_range = weit
	l.omni_attenuation = 1.2
	l.light_specular = 0.4
	l.light_energy = 0.0
	_szene._buehne.add_child(l)
	l.position = ort
	return l


func _tafel(ort: Vector3, breit: float) -> MeshInstance3D:
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2.ONE * breit
	var inst: MeshInstance3D = _szene._setzen(q, _szene._stoff("moor_faden_schein"), ort)
	inst.material_override.render_priority = 101
	inst.extra_cull_margin = 4.0
	return inst


## Erst beim ersten Stellen: dann sind die Figuren im Baum. Jeder Brave wird dazu einmal so hingestellt, wie er beim Aufloesen steht.
func _bauen(zeit: float) -> void:
	var leute: RefCounted = _szene._teile["moor_leute"]
	var auswahl: Array = []
	for o: Dictionary in leute.opfer:
		leute.stellen(o["beginn"] + 0.35)
		var figur: Node3D = o["figur"]
		if auswahl.is_empty():
			auswahl = _aussuchen(figur)
		var punkte: PackedVector3Array = _haut(figur, auswahl)
		var werte: Dictionary = {"figur": Projection(figur.transform), "beginn": o["beginn"], "aufloesen": Zeit.AUFLOESEN, "faden": Zeit.FADEN}
		var strom: Dictionary = {"beginn": o["beginn"], "ort": figur.position, "stoffe": [], "netze": [], "lampe": _lampe(figur.position + Vector3(0, 0.9, 0.35), 4.5),
			"schein": _tafel(figur.position + Vector3(0, 0.95, 0), 2.7)}
		for art in [["moor_faden", _baender(punkte), 103], ["moor_faden_funken", _ecken(punkte), 104]]:
			var mat: ShaderMaterial = _szene._stoff(art[0], werte)
			mat.render_priority = art[2]
			var inst: MeshInstance3D = _szene._setzen(art[1], mat, Vector3.ZERO)
			inst.custom_aabb = AABB(Vector3(-6, 0, -3), Vector3(12, 6, 13))
			strom["stoffe"].append(mat)
			strom["netze"].append(inst)
		_stroeme.append(strom)
	leute.stellen(zeit)


## Punkte auf Haut, Haar und Schurz, gleichmaessig verteilt: je 4-cm-Wuerfel hoechstens wenige. [Netz, Flaeche, Ecke]
func _aussuchen(figur: Node3D) -> Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 88
	var aus: Array = []
	var voll: Dictionary = {}
	var netze: Array = figur.find_children("Koerper*", "MeshInstance3D", true, false) + figur.find_children("Schurz*", "MeshInstance3D", true, false) \
		+ figur.find_children("Haar", "MeshInstance3D", true, false)
	for mi: MeshInstance3D in netze:
		var orte: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in (26000 if mi.name.begins_with("Koerper") else 1500):
			var e: int = rng.randi_range(0, orte.size() - 1)
			var w: Vector3i = Vector3i((orte[e] * 25.0).floor())
			if voll.get(w, 0) < 3:
				voll[w] = voll.get(w, 0) + 1
				aus.append([mi.name, e])
	for i in range(aus.size() - 1, 0, -1):          # mischen
		var j: int = rng.randi_range(0, i)
		var h: Array = aus[i]
		aus[i] = aus[j]
		aus[j] = h
	return aus.slice(0, FUNKEN)


## Die ausgesuchten Punkte in der jetzigen Haltung (in der Figur).
func _haut(figur: Node3D, auswahl: Array) -> PackedVector3Array:
	var k: Skeleton3D = Figuren.skelett(figur)
	var aus: PackedVector3Array = PackedVector3Array()
	var feld: Dictionary = {}
	for mi: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null or not auswahl.any(func(a: Array) -> bool: return a[0] == mi.name):
			continue
		var lagen: Array[Transform3D] = []
		for b in mi.skin.get_bind_count():
			var knochen: int = mi.skin.get_bind_bone(b)
			if knochen < 0:
				knochen = k.find_bone(mi.skin.get_bind_name(b))
			lagen.append(k.get_bone_global_pose(knochen) * mi.skin.get_bind_pose(b))
		var a: Array = mi.mesh.surface_get_arrays(0)
		feld[mi.name] = [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_BONES], a[Mesh.ARRAY_WEIGHTS], lagen]
	for wahl in auswahl:
		var f: Array = feld[wahl[0]]
		var je: int = f[1].size() / f[0].size()
		var p: Vector3 = Vector3.ZERO
		for i in je:
			var g: float = f[2][wahl[1] * je + i]
			if g > 0.0:
				p += f[3][f[1][wahl[1] * je + i]] * f[0][wahl[1]] * g
		aus.append(p)
	return aus


static func _netz(orte: PackedVector3Array, uv: PackedVector2Array, farben: PackedColorArray, ecken: PackedInt32Array) -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = orte
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = farben
	a[Mesh.ARRAY_INDEX] = ecken
	var netz: ArrayMesh = ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return netz


func _baender(punkte: PackedVector3Array) -> ArrayMesh:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var orte: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var farben: PackedColorArray = PackedColorArray()
	var ecken: PackedInt32Array = PackedInt32Array()
	for i in FAEDEN:
		var z: Color = Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		for j in STUFEN + 1:
			var n: int = orte.size()
			for s in [-1.0, 1.0]:
				orte.append(punkte[i * 7 % punkte.size()])
				uv.append(Vector2(float(j) / STUFEN, s))
				farben.append(z)
			if j < STUFEN:
				ecken.append_array([n, n + 1, n + 2, n + 1, n + 3, n + 2])
	return _netz(orte, uv, farben, ecken)


func _ecken(punkte: PackedVector3Array) -> ArrayMesh:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 6
	var orte: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var farben: PackedColorArray = PackedColorArray()
	var ecken: PackedInt32Array = PackedInt32Array()
	for p in punkte:
		var z: Color = Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		var n: int = orte.size()
		for e in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			orte.append(p)
			uv.append(e)
			farben.append(z)
		ecken.append_array([n, n + 1, n + 2, n + 1, n + 3, n + 2])
	return _netz(orte, uv, farben, ecken)


## 0 -> 1 -> 0: steigt von a bis b, faellt von c bis d.
static func _welle(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(c, d, t))


func stellen(zeit: float) -> void:
	if not _szene._teile.has("moor_leute") or not _szene._teile["moor_leute"].bereit:
		return
	if _stroeme.is_empty():
		_bauen(zeit)
	var fuechsin: RefCounted = _szene._teile.get("moor_fuechsin")
	var ziel: Vector3 = fuechsin.ziel() if fuechsin != null else Vector3(2.40, 1.95, 6.90)
	# ihre Hochachse: das Ziel liegt etwa 20 cm vor ihr
	var mitte: Vector3 = Vector3(2.35, ziel.y - 0.14, 6.7)
	if fuechsin != null and fuechsin.has_method("ort"):
		var brust: Vector3 = fuechsin.ort("chest")
		mitte = Vector3(brust.x, ziel.y - 0.14, brust.z)
	var am_altar: float = 0.0
	var bei_ihr: float = 0.0
	for s: Dictionary in _stroeme:
		var t: float = zeit - s["beginn"]
		var da: bool = t > -0.05 and t < Zeit.AUFLOESEN + Zeit.FADEN + 0.3
		for inst: MeshInstance3D in s["netze"]:
			inst.visible = da
		var hell: float = _welle(t, 0.05, 0.55, 0.7, 1.5)
		s["lampe"].light_energy = 1.5 * hell
		s["lampe"].visible = hell > 0.0
		s["schein"].visible = hell > 0.0
		s["schein"].material_override.set_shader_parameter("kraft", 0.42 * hell)
		am_altar += _welle(t, 0.05, 0.60, 0.65, 1.7)
		bei_ihr += _welle(t, 0.95, 1.6, 1.8, 2.6)
		for mat: ShaderMaterial in s["stoffe"]:
			mat.set_shader_parameter("ziel", ziel)
			mat.set_shader_parameter("mitte", mitte)
	am_altar = 1.0 - exp(-am_altar)
	bei_ihr = 1.0 - exp(-1.4 * bei_ihr)
	_altar.light_energy = 6.0 * am_altar
	_schein.material_override.set_shader_parameter("kraft", 0.55 * am_altar)
	if fuechsin != null and fuechsin.has_method("empfangen"):
		fuechsin.empfangen(bei_ihr)
