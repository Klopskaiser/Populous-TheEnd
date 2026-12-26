extends RefCounted

## Trailer Nr. 8: die Schlange der Braves. Sie gehen mit gesenktem Kopf ohne Halt ueber Steg und Rampe zum Altar; im letzten Schritt hebt jeder den Kopf
## zur Kugel und loest sich im Gehen auf (moor_aufloesen.gdshader; das Licht macht moor_licht.gd). Die Krieger und wer von ihnen in die Schlange gezwungen
## wird, stehen in moor_krieger.gd; hier ist, was alle brauchen: Weg, Gang, Fuesse, Arme, Haltung nach Zeiten.
## Platz n der Schlange kommt zu Zeit.OPFER_AB + n * OPFER_TAKT an. Strecke s: 0 = dort beginnt er sich aufzuloesen, davor negativ. Jeder Ballen steht,
## solange er belastet ist, fest an seinem Platz und auf der Hoehe des Bodens dort; die Beine folgen ihm. Alles haengt nur an der Bildzeit.

const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const Leute: GDScript = preload("res://tools/trailer/leute.gd")
const Moor: GDScript = preload("res://tools/trailer/moor.gd")
const Kreis: GDScript = preload("res://tools/trailer/moor_kreis.gd")
const Zeit: GDScript = preload("res://tools/trailer/moor_zeit.gd")
const STAMM: Color = Color(0.60, 0.13, 0.66)
const TEMPO: float = 0.95          # m/s
const ENDE: float = 0.70           # so weit kommt er noch, waehrend er sich aufloest
const ALTAR: Vector2 = Vector2(0.10, 1.34)
## Belastet ist der linke Ballen von .. bis (Umlauf 0..1), der rechte einen halben Umlauf spaeter; in der Mitte steht der Koerper ueber ihm
const LAST: Vector2 = Vector2(0.04, 0.50)
const MITTE: float = 0.26
const CLIP_SCHRITT: float = 1.50   # m je Umlauf des Clips (zwei Schritte) bei Groesse 1
const ZEHEN: Array[String] = ["toe.L", "toe.R"]
const KNIE_SEITE: float = 0.30       # so weit (Tangens) weicht ein Knie hoechstens zur Seite aus
## Wer schon auf dem Steg geht: Platz, Laenge eines Umlaufs (zwei Schritte), Haltung, Vorsprung vor seinem Platz [[Zeit, m], ..]. Die Plaetze 6 bis 8
## kommen vom Haeuflein dazu (moor_krieger.gd); dahinter bleibt eine Luecke, vor der man den Stoss sieht
const SCHLANGE: Array = [[0, 1.16, 0, []], [1, 1.24, 1, []], [2, 1.12, 2, []], [3, 1.20, 0, []], [4, 1.15, 3, []], [5, 1.18, 1, []]]
## Unter dem violetten Licht, das Gruen schluckt, sieht sie sonst rosa und spaeter blutrot aus: mehr Gruen, von .. bis
const HAUT_FERN: Vector3 = Vector3(0.97, 1.05, 1.03)
const HAUT_NAH: Vector3 = Vector3(0.93, 1.17, 1.13)
const HAUT_ZEIT: Vector2 = Vector2(4.5, 9.5)
## Haltungen: gebrochen; Arme um den Leib; Haende gefaltet; ein Arm vor dem Leib
const HALTUNGEN: Array = [
	{"beugt": 0.30, "kopf": Vector2(0.0, 0.42)},
	{"beugt": 0.36, "kopf": Vector2(0.10, 0.36), "gl": 1.0, "gr": 1.0, "hl": Vector3(-0.13, 1.09, 0.23), "hr": Vector3(0.14, 1.05, 0.18),
		"el": Vector3(0.9, -0.4, 0.1), "er": Vector3(-0.9, -0.4, 0.1)},
	{"beugt": 0.27, "kopf": Vector2(-0.06, 0.50), "gl": 1.0, "gr": 1.0, "hl": Vector3(0.035, 1.00, 0.27), "hr": Vector3(-0.035, 0.99, 0.27)},
	{"beugt": 0.33, "kopf": Vector2(-0.12, 0.46), "gr": 1.0, "hr": Vector3(0.15, 1.10, 0.18), "er": Vector3(-0.9, -0.4, 0.1)}]

## Fuer moor_licht.gd: je Opfer {"figur", "beginn"} in der Reihenfolge der Schlange
var opfer: Array = []
var bereit: bool = false
var krieger: RefCounted = null
var _maenner: Array = []
var _szene: SceneTree = null
var _mass: Dictionary = {}               # je Art: Haltung `stand` je Knochen, Huefte, Ballen im Gang (128 Stellen je Fuss) und im Stand
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	_rng.seed = 18
	var vorlage: Node3D = Figuren.laden("nah/brave.glb")
	Figuren.stufen(vorlage)
	for p in SCHLANGE:
		var m: Dictionary = brave(vorlage, p[0], _rng.randi_range(0, Leute.HAUT.size() - 1), _rng.randi_range(0, Leute.HAAR.size() - 1))
		m["lang"] = p[1] * m["gross"]
		m["vorsprung"] = p[3]
		m["werte"] = spuren([[0.0, HALTUNGEN[p[2]]]])
		m["weg"] = weg(m["seit"], 34.0)
	krieger = load("res://tools/trailer/moor_krieger.gd").new()
	krieger.aufstellen(szene, self, vorlage)
	vorlage.free()
	opfer.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["beginn"] < b["beginn"])


static func ankunft(platz: int) -> float:
	return Zeit.OPFER_AB + platz * Zeit.OPFER_TAKT


## Ein Brave fuer Platz n der Schlange (-1: keiner); wer bis zum Schluss drankommt, kann sich aufloesen.
func brave(vorlage: Node3D, platz: int, haut: int, haar: int) -> Dictionary:
	var m: Dictionary = figur("brave", vorlage, Leute.HAUT[haut], Leute.HAAR[haar], platz >= 0 and ankunft(platz) < Zeit.DAUER)
	m["an"] = ankunft(platz) if platz >= 0 else INF
	if not m["stoffe"].is_empty():
		opfer.append({"figur": m["figur"], "beginn": m["an"]})
	return m


func figur(art: String, vorlage: Node3D, haut: Color, haar: Color, vergeht: bool) -> Dictionary:
	var mann: Node3D = vorlage.duplicate()
	mann.set_meta("art", art)
	_szene._buehne.add_child(mann)
	var stoffe: Array[ShaderMaterial] = []
	var hautstoffe: Array = []
	for mi: MeshInstance3D in mann.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 1.0
		for f in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.mesh.surface_get_material(f) as BaseMaterial3D
			if mat == null:
				continue
			var farbe: Color = mat.albedo_color
			if mat.resource_name == "nah_stamm":
				farbe = STAMM
			elif mat.resource_name in ["nah_haut", "nah_haar"]:
				var ton: Color = haut if mat.resource_name == "nah_haut" else haar
				farbe = Color(farbe.r * ton.r, farbe.g * ton.g, farbe.b * ton.b)
			if vergeht:
				stoffe.append(_licht_stoff(mat, farbe))
				mi.set_surface_override_material(f, stoffe[-1])
				if mat.resource_name == "nah_haut":
					hautstoffe.append([stoffe[-1], farbe])
			elif farbe != mat.albedo_color or mat.resource_name == "nah_haut":
				var eigen: BaseMaterial3D = mat.duplicate()
				eigen.albedo_color = farbe
				mi.set_surface_override_material(f, eigen)
				if mat.resource_name == "nah_haut":
					hautstoffe.append([eigen, farbe])
	var gross: float = _rng.randf_range(0.95, 1.04)
	var m: Dictionary = {"art": art, "figur": mann, "spieler": Figuren.spieler(mann), "k": Figuren.skelett(mann), "gross": gross, "eigen": _rng.randf() * 50.0,
		"an": INF, "seit": _rng.randf_range(-0.10, 0.10), "s0": _rng.randf() * 2.0, "lang": 1.2 * gross, "stoffe": stoffe, "haut": hautstoffe, "vorsprung": [], "werte": {}, "bahn": [], "staende": []}
	_maenner.append(m)
	return m


## Dieselben Farben, Texturen und Punktfarben, aber er kann in Licht zerfallen.
func _licht_stoff(mat: BaseMaterial3D, farbe: Color) -> ShaderMaterial:
	var werte: Dictionary = {"farbe": farbe, "metall": mat.metallic, "rau": mat.roughness, "straehnen": 1.0 if mat.resource_name == "nah_haar" else 0.0, "uv_mal": Vector2(mat.uv1_scale.x, mat.uv1_scale.y),
		"punktfarbe": 1.0 if mat.vertex_color_use_as_albedo else 0.0}
	if mat.albedo_texture != null:
		werte["bild"] = mat.albedo_texture
	if mat.roughness_texture != null:
		werte["bild_rau"] = mat.roughness_texture
	var uneben: bool = mat.normal_enabled and mat.normal_texture != null
	if uneben:
		werte["bild_normal"] = mat.normal_texture
		werte["normal_stark"] = mat.normal_scale
	return _szene._stoff("moor_aufloesen" if uneben else "moor_aufloesen_glatt", werte)


# --- Weg und Strecke ---------------------------------------------------------------------------------------------------------------------------------

## Weg vom Altar zurueck bis z = bis, alle 2 cm ein Punkt; Punkt i liegt bei s = ENDE - i * 0.02.
static func weg(seit: float, bis: float) -> PackedVector2Array:
	var aus: PackedVector2Array = PackedVector2Array()
	var p: Vector2 = Vector2(_quer(seit, ALTAR.y), ALTAR.y)
	while p.y < bis:
		aus.append(p)
		var dx: float = _quer(seit, p.y + 0.02) - _quer(seit, p.y)
		p.y += 0.02 * 0.02 / Vector2(dx, 0.02).length()
		p.x = _quer(seit, p.y)
	return aus


## Weg durch beliebige Punkte (der letzte ist das Ende, s = ENDE); er beginnt mit dem Blick `gier`.
static func weg_durch(punkte: Array[Vector2], gier: float) -> PackedVector2Array:
	var kurve: Curve2D = Curve2D.new()
	kurve.bake_interval = 0.01
	for i in range(punkte.size() - 1, -1, -1):
		var hin: Vector2 = Vector2(sin(gier), cos(gier)) * 0.4 if i == 0 else (punkte[mini(i + 1, punkte.size() - 1)] - punkte[i - 1]) * 0.2
		kurve.add_point(punkte[i], hin, -hin)
	var aus: PackedVector2Array = PackedVector2Array()
	for i in int(kurve.get_baked_length() / 0.02) + 1:
		aus.append(kurve.sample_baked(i * 0.02, true))
	return aus


## Er kommt auf dem Steg heran und bleibt bei z = `halt` stehen: genau dann, wenn beide Fuesse unten sind.
func kommt(m: Dictionary, halt: float, wann: float, schritte: int) -> void:
	m["weg"] = weg(m["seit"], halt + 8.0)
	var i: int = 0
	while m["weg"][i].y < halt:
		i += 1
	var ziel: float = ENDE - i * 0.02
	var weit: float = (LAST.y + 0.02 - MITTE + 0.5 * schritte) * m["lang"]
	m["bahn"] = [[0.0, ziel - weit, weit / wann * 1.35], [wann, ziel, 0.0], [99.0, ziel, 0.0]]


## Weg, der abseits bei `von` (Blick `gier`) beginnt und bei z = ein auf den Steg einschwenkt.
static func weg_von(seit: float, von: Vector2, gier: float, ein: float, schwung: Vector2) -> PackedVector2Array:
	var aus: PackedVector2Array = weg(seit, ein)
	var kurve: Curve2D = Curve2D.new()
	kurve.bake_interval = 0.01
	kurve.add_point(aus[-1], Vector2.ZERO, (aus[-1] - aus[-6]).normalized() * schwung.y)
	kurve.add_point(von, Vector2(sin(gier), cos(gier)) * schwung.x, Vector2.ZERO)
	for i in range(1, int(kurve.get_baked_length() / 0.02) + 1):
		aus.append(kurve.sample_baked(i * 0.02, true))
	return aus


## x des Wegs an der Stelle z: auf dem Steg dessen Mitte; auf der Plattform biegen sie aus, damit keiner vor dem steht, der sich gerade aufloest.
static func _quer(seit: float, z: float) -> float:
	var gerade: float = Moor.steg_x(z) + seit
	return lerpf(ALTAR.x + seit * 0.6, lerpf(-0.30 + seit * 0.6, gerade, smoothstep(3.1, 5.6, z)), smoothstep(ALTAR.y, 3.3, z))


## Punkt (x, z) des Wegs bei der Strecke s und Blickrichtung dort.
static func _ort(weg: PackedVector2Array, s: float) -> Vector3:
	var u: float = clampf((ENDE - s) / 0.02, 0.0, weg.size() - 1.001)
	var i: int = int(u)
	var p: Vector2 = weg[i].lerp(weg[i + 1], u - i)
	var a: Vector2 = weg[maxi(i - 8, 0)].lerp(weg[maxi(i - 8, 0) + 1], u - i)
	var h: int = mini(i + 8, weg.size() - 2)
	var r: Vector2 = a - weg[h].lerp(weg[h + 1], u - i)
	return Vector3(p.x, atan2(r.x, r.y), p.y)


## Was dort unter dem Fuss ist: Plattform, ihre untere Stufe, Bohlen, sonst das Land.
func fest(x: float, z: float) -> float:
	var r: float = Vector2(x, z).length()
	if r < Kreis.RUND:
		return Kreis.HOCH + 0.003
	if absf(x - Moor.steg_x(z)) < Moor.STEG_HALB + 0.03:
		return Moor.steg_hoch(z)
	var land: float = _szene._teile["moor"]._land(x, z)
	return maxf(land, 0.57) if r < Kreis.RUND + 0.45 else land


## Strecke zur Zeit t: mit der Schlange, beim Aufloesen langsamer. `bahn` [[Zeit, s, Tempo], ..]: wie einer aus dem Stand dazukommt.
static func strecke(m: Dictionary, t: float) -> float:
	var bahn: Array = m["bahn"]
	if not bahn.is_empty() and t < bahn[-1][0]:
		if t <= bahn[0][0]:
			return bahn[0][1]
		var i: int = 0
		while t > bahn[i + 1][0]:
			i += 1
		var l: float = bahn[i + 1][0] - bahn[i][0]
		var u: float = (t - bahn[i][0]) / l
		return bahn[i][1] * (2.0 * u * u * u - 3.0 * u * u + 1.0) + bahn[i + 1][1] * (3.0 * u * u - 2.0 * u * u * u) \
			+ l * (bahn[i][2] * (u * u * u - 2.0 * u * u + u) + bahn[i + 1][2] * (u * u * u - u * u))
	var tau: float = t - m.get("takt", m["an"])          # takt: der Krieger in der Schlange geht mit, vergeht aber nicht
	if tau > 0.0:
		tau = minf(tau, 1.0)
		return TEMPO * (tau - 0.28 * tau * tau)
	var vor: float = 0.0
	if not m["vorsprung"].is_empty():
		var v: Array = m["vorsprung"]
		var u: float = clampf((t - v[0][0]) / (v[1][0] - v[0][0]), 0.0, 1.0)
		vor = lerpf(v[0][1], v[1][1], lerpf(u, smoothstep(0.0, 1.0, u), 0.3))
	return TEMPO * tau + vor


# --- Haltung nach Zeiten -----------------------------------------------------------------------------------------------------------------------------

## [[Zeit, {Name: Wert}], ..] -> je Name seine eigene Spur [[Zeit, Wert], ..]
static func spuren(zeiten: Array) -> Dictionary:
	var aus: Dictionary = {}
	for z in zeiten:
		for name in z[1]:
			aus.get_or_add(name, []).append([z[0], z[1][name]])
	return aus


static func wert(m: Dictionary, name: String, t: float, sonst: Variant) -> Variant:
	var spur: Array = m["werte"].get(name, [])
	if spur.is_empty():
		return sonst
	if t <= spur[0][0]:
		return spur[0][1]
	for i in range(1, spur.size()):
		if t < spur[i][0]:
			return lerp(spur[i - 1][1], spur[i][1], smoothstep(spur[i - 1][0], spur[i][0], t))
	return spur[-1][1]


## Mischt Gang (Umlauf p, Anteil der Beine und Arme) und Stand in das Skelett.
func _haltung(m: Dictionary, p: float, beine: float, arme: float) -> void:
	var k: Skeleton3D = m["k"]
	var s: AnimationPlayer = m["spieler"]
	var mass: Dictionary = _mass[m["art"]]
	k.reset_bone_poses()          # Knochen ohne eigene Spur setzt seek() nicht zurueck, sonst hinge das Bild am vorigen
	s.play("walk")
	s.seek(fposmod(p, 1.0) * s.current_animation_length * 0.9999, true)
	s.pause()
	for i in k.get_bone_count():
		var name: String = k.get_bone_name(i)
		var teil: float = arme if "arm" in name or "hand" in name or "shoulder" in name else beine
		k.set_bone_pose_rotation(i, mass["grund"][i].slerp(k.get_bone_pose_rotation(i), teil))
	k.set_bone_pose_position(0, mass["huefte"].lerp(k.get_bone_pose_position(0), beine))


## Beim allerersten Stellen (noch im Aufbau) bewegen die Clips die Knochen nicht; dann wird beim naechsten Mal noch einmal gemessen.
func _vermessen() -> void:
	_mass.clear()
	for m in _maenner:
		if _mass.has(m["art"]):
			continue
		var k: Skeleton3D = m["k"]
		var s: AnimationPlayer = m["spieler"]
		k.reset_bone_poses()
		s.play("stand")
		s.seek(0.0, true)
		var grund: Array[Quaternion] = []
		for i in k.get_bone_count():
			grund.append(k.get_bone_pose_rotation(i))
		var mass: Dictionary = {"grund": grund, "huefte": k.get_bone_pose_position(0), "ruhe": [], "ballen": []}
		_mass[m["art"]] = mass
		for f in 2:
			mass["ruhe"].append(k.get_bone_global_pose(k.find_bone(ZEHEN[f])).origin)
			mass["ballen"].append(PackedVector3Array())
		for i in 128:
			_haltung(m, i / 128.0, 1.0, 1.0)
			for f in 2:
				mass["ballen"][f].append(k.get_bone_global_pose(k.find_bone(ZEHEN[f])).origin)
		bereit = mass["ballen"][0][0].distance_to(mass["ballen"][0][64]) > 0.1


# --- Stellen -----------------------------------------------------------------------------------------------------------------------------------------

func stellen(zeit: float) -> void:
	if not bereit:
		_vermessen()
	var ton: Vector3 = HAUT_FERN.lerp(HAUT_NAH, smoothstep(HAUT_ZEIT.x, HAUT_ZEIT.y, zeit))
	for m in _maenner:
		_mann(m, zeit)
		for h in m["haut"]:
			var farbe: Color = Color(h[1].r * ton.x, h[1].g * ton.y, h[1].b * ton.z)
			if h[0] is ShaderMaterial:
				h[0].set_shader_parameter("farbe", farbe)
			else:
				h[0].albedo_color = farbe


func _mann(m: Dictionary, zeit: float) -> void:
	var figur: Node3D = m["figur"]
	var auf: float = (zeit - m["an"]) / Zeit.AUFLOESEN
	figur.visible = auf < 1.0 and zeit < m.get("bis", INF)
	if not figur.visible:
		return
	for mat: ShaderMaterial in m["stoffe"]:
		mat.set_shader_parameter("fort", clampf(auf, 0.0, 1.0))
	var geht: bool = m.has("weg") and (m["bahn"].is_empty() or m["staende"].is_empty() or zeit >= m["bahn"][0][0])
	var fuesse: Array = _gang(m, zeit) if geht else _stand(m, zeit)
	_oberkoerper(m, zeit)
	for f in 2:
		_bein(m["k"], ["L", "R"][f], fuesse[f][0], fuesse[f][1], fuesse[f][2])
	_schurz(m["k"])
	_arme(m, zeit)


## Anteil des Gangs: wer aus dem Stand kommt, geht erst nach einem halben Schritt ganz.
static func _anteil(m: Dictionary, s: float) -> float:
	return 1.0 if m["bahn"].is_empty() else smoothstep(0.0, 0.35, s - m["bahn"][0][1])


## Tritt eines Fusses, wenn der Koerper bei der Strecke s ueber ihm steht: [Platz in der Welt, Blickrichtung]
func _tritt(m: Dictionary, f: int, s: float) -> Array:
	var o: Vector3 = _ort(m["weg"], s)
	var ruhe: Vector3 = _mass[m["art"]]["ruhe"][f]
	var w: float = _anteil(m, s)          # im Gang setzt er schmaler auf als im Stand
	var b: Vector3 = Basis(Vector3.UP, o.y) * Vector3(ruhe.x * lerpf(1.0, 0.88, w), 0, ruhe.z - 0.085 * w) * m["gross"]
	return [Vector3(o.x + b.x, fest(o.x + b.x, o.z + b.z), o.z + b.z), o.y]


## Stellt Figur und Beine fuer den Gang; gibt je Fuss [Verschiebung des Ballens, Drehung, Aufrichten der Ferse] zurueck.
func _gang(m: Dictionary, zeit: float) -> Array:
	var s: float = strecke(m, zeit)
	var lang: float = m["lang"]
	var s0: float = m["s0"] if m["bahn"].is_empty() else m["bahn"][0][1]
	var w: float = _anteil(m, s)
	var weite: float = lang / (CLIP_SCHRITT * m["gross"])
	_haltung(m, MITTE + (s - s0) / lang, w * minf(weite * 1.08, 1.0), w * weite * wert(m, "arme", zeit, 0.55))
	var o: Vector3 = _ort(m["weg"], s)
	var lage: Array = []
	var hoch: Array[float] = [0.0, 0.0]
	for f in 2:
		# belastet ist er um s0 + (n + versatz) * lang herum; aus dem Stand macht der rechte den ersten Schritt
		var versatz: float = 0.5 * f
		var mitte: float = s0 + (floorf((s - s0) / lang - versatz + 0.5) + versatz) * lang
		if s < mitte + (LAST.x - MITTE) * lang:          # noch im Schwung hierher
			mitte -= lang
		var ab: float = mitte + (LAST.y - MITTE) * lang
		var steht: float = mitte
		if not m["bahn"].is_empty():
			ab = maxf(ab, s0)
			steht = maxf(mitte, s0)
		var von: Array = _tritt(m, f, steht)
		if s <= ab:
			lage.append({"steht": von})
			hoch[f] = von[0].y
			continue
		var s1: float = mitte + (1.0 + LAST.x - MITTE) * lang
		var nach: Array = _tritt(m, f, mitte + lang)
		var u: float = clampf((s - ab) / (s1 - ab), 0.0, 1.0)
		lage.append({"von": von, "nach": nach, "s0": ab, "s1": s1, "u": u})
		# hinauf hebt er den Fuss frueh, hinab senkt er ihn spaet
		hoch[f] = lerpf(von[0].y, nach[0].y, smoothstep(0.05, 0.55, u) if nach[0].y > von[0].y else smoothstep(0.5, 1.0, u))
		lage[f]["hebt"] = 0.025 * sin(PI * u)
	var mitte_y: float = lerpf(minf(hoch[0], hoch[1]), (hoch[0] + hoch[1]) * 0.5, 0.85)
	m["figur"].transform = Transform3D(Basis(Vector3.UP, o.y).scaled(Vector3.ONE * m["gross"]), Vector3(o.x, mitte_y, o.z))
	var zurueck: Transform3D = m["figur"].transform.affine_inverse()
	var k: Skeleton3D = m["k"]
	var aus: Array = []
	for f in 2:
		var l: Dictionary = lage[f]
		var jetzt: Vector3 = k.get_bone_global_pose(k.find_bone(ZEHEN[f])).origin
		var ziel: Vector3 = Vector3.ZERO
		var gier: float = 0.0
		if l.has("steht"):
			ziel = zurueck * l["steht"][0]
			gier = angle_difference(o.y, l["steht"][1])
		else:
			var a: Vector3 = _abstand(m, f, l["von"][0], l["s0"], s0)
			var b: Vector3 = _abstand(m, f, l["nach"][0], l["s1"], s0)
			ziel = Vector3(jetzt.x, 0, jetzt.z) + a.lerp(b, smoothstep(0.0, 1.0, l["u"]))
			gier = angle_difference(o.y, lerp_angle(l["von"][1], l["nach"][1], smoothstep(0.0, 1.0, l["u"])))
		# was der Clip den Ballen ueber die Ruhelage hebt, bleibt
		ziel.y = (hoch[f] - mitte_y) / m["gross"] + jetzt.y + l.get("hebt", 0.0)
		aus.append([ziel, clampf(gier, -0.7, 0.7), 0.0])
	return aus


## Wie weit der Ballen am Beginn oder Ende eines Schwungs neben der Haltung aus dem Clip liegt (in der Figur).
func _abstand(m: Dictionary, f: int, platz: Vector3, s: float, s0: float) -> Vector3:
	var o: Vector3 = _ort(m["weg"], s)
	var lage: Transform3D = Transform3D(Basis(Vector3.UP, o.y).scaled(Vector3.ONE * m["gross"]), Vector3(o.x, 0, o.z))
	var mass: Dictionary = _mass[m["art"]]
	var u: float = fposmod(MITTE + (s - s0) / m["lang"], 1.0) * 128.0
	var gang: Vector3 = mass["ballen"][f][int(u) % 128].lerp(mass["ballen"][f][(int(u) + 1) % 128], u - floorf(u))
	var clip: Vector3 = mass["ruhe"][f].lerp(gang, _anteil(m, s) * minf(m["lang"] / (CLIP_SCHRITT * m["gross"]) * 1.08, 1.0))
	var da: Vector3 = lage.affine_inverse() * Vector3(platz.x, 0, platz.z)
	return Vector3(da.x - clip.x, 0, da.z - clip.z)


## Stand mit einzelnen Schritten. staende: [[Zeit, Dauer, Ort (x, z), Blickrichtung, Fuesse (breiter, links vor rechts), erster Fuss], ..]
func _stand(m: Dictionary, zeit: float) -> Array:
	_haltung(m, 0.0, 0.0, 0.0)
	var ruhe: Array = _mass[m["art"]]["ruhe"]
	var platz: Vector2 = m["staende"][0][2]
	var gier: float = m["staende"][0][3]
	var fuss: Array = []
	for f in 2:
		fuss.append([_standplatz(m, f, m["staende"][0]), gier, 0.0])
	for i in range(1, m["staende"].size()):
		var st: Array = m["staende"][i]
		if zeit <= st[0]:
			break
		var u: float = clampf((zeit - st[0]) / st[1], 0.0, 1.0)
		platz = platz.lerp(st[2], smoothstep(0.0, 1.0, u))
		gier = lerp_angle(gier, st[3], smoothstep(0.0, 1.0, u))
		for f in 2:
			var v: float = clampf(u * 1.85 - (0.0 if f == st[5] else 0.85), 0.0, 1.0)
			var neu: Vector3 = _standplatz(m, f, st)
			var weit: float = clampf(neu.distance_to(fuss[f][0]) * 0.35, 0.0, 0.10)
			var y: float = lerpf(fuss[f][0].y, neu.y, smoothstep(0.1, 0.7, v)) + weit * sin(PI * v)
			fuss[f][0] = fuss[f][0].lerp(neu, smoothstep(0.0, 1.0, v))
			fuss[f][0].y = y
			fuss[f][1] = lerp_angle(fuss[f][1], st[3], smoothstep(0.0, 1.0, v))
			fuss[f][2] = maxf(fuss[f][2], 0.35 * sin(PI * v))
	var mitte_y: float = lerpf(minf(fuss[0][0].y, fuss[1][0].y), (fuss[0][0].y + fuss[1][0].y) * 0.5, 0.7)
	m["figur"].transform = Transform3D(Basis(Vector3.UP, gier).scaled(Vector3.ONE * m["gross"]), Vector3(platz.x, mitte_y, platz.y))
	var zurueck: Transform3D = m["figur"].transform.affine_inverse()
	var aus: Array = []
	for f in 2:
		aus.append([zurueck * fuss[f][0] + Vector3(0, ruhe[f].y, 0), angle_difference(gier, fuss[f][1]), fuss[f][2]])
	return aus


func _standplatz(m: Dictionary, f: int, st: Array) -> Vector3:
	var seite: float = 1.0 if f == 0 else -1.0
	var ruhe: Vector3 = _mass[m["art"]]["ruhe"][f]
	var b: Vector3 = Basis(Vector3.UP, st[3]) * Vector3(ruhe.x + seite * st[4].x, 0, ruhe.z + seite * st[4].y) * m["gross"]
	return Vector3(st[2].x + b.x, fest(st[2].x + b.x, st[2].y + b.z), st[2].y + b.z)


## Rumpf und Kopf: beugt (vor), dreht, neigt, tief (in die Knie), vor (Becken, m), kopf (Gier, Nick), blick (Punkt in der Welt) mit Anteil sieht;
## schultern (haengen nach vorn), bebt (Zittern).
func _oberkoerper(m: Dictionary, zeit: float) -> void:
	var k: Skeleton3D = m["k"]
	var e: float = m["eigen"]
	var beugt: float = wert(m, "beugt", zeit, 0.0)
	var dreht: float = wert(m, "dreht", zeit, 0.0)
	var neigt: float = wert(m, "neigt", zeit, 0.0)
	var bebt: float = wert(m, "bebt", zeit, 0.0)
	var haengt: float = wert(m, "schultern", zeit, 1.0 if m["art"] == "brave" else 0.0)
	var hebt: float = smoothstep(-0.75, 0.10, zeit - m["an"])          # im letzten Schritt sieht er zur Kugel auf
	beugt = lerpf(beugt, 0.04, hebt)
	k.set_bone_pose_position(0, k.get_bone_pose_position(0) + Vector3(0, -wert(m, "tief", zeit, 0.0), wert(m, "vor", zeit, 0.0) - 0.10 * maxf(beugt, 0.0)))
	_drehen(k, "hips", dreht * 0.15, beugt * 0.22, 0.0)
	_drehen(k, "spine", dreht * 0.35, beugt * 0.36, neigt * 0.5)
	_drehen(k, "chest", dreht * 0.50 + 0.012 * bebt * sin(zeit * 31.0 + e), beugt * 0.42 + 0.014 * sin(zeit * 1.7 + e) + 0.010 * bebt * sin(zeit * 43.0 + e), neigt * 0.5)
	var kopf: Vector2 = wert(m, "kopf", zeit, Vector2.ZERO)
	kopf += Vector2(0.07 * sin(zeit * 0.55 + e) + 0.04 * sin(zeit * 1.31 + e * 2.0), 0.04 * sin(zeit * 0.8 + e * 3.0) + 0.015 * bebt * sin(zeit * 37.0 + e))
	var sieht: float = wert(m, "sieht", zeit, 0.0)
	var ziel: Vector3 = wert(m, "blick", zeit, Kreis.KUGEL)
	if hebt > 0.0:
		sieht = maxf(sieht, hebt)
		ziel = Kreis.KUGEL
	if sieht > 0.0:
		var hals: Transform3D = m["figur"].transform * k.get_bone_global_pose(k.find_bone("neck"))
		var hin: Vector3 = hals.affine_inverse() * ziel - Vector3(0, 0.12, 0)
		kopf = kopf.lerp(Vector2(clampf(atan2(hin.x, hin.z), -1.25, 1.25), clampf(-atan2(hin.y, Vector2(hin.x, hin.z).length()), -0.6, 0.5)), sieht)
	_drehen(k, "neck", kopf.x * 0.40, kopf.y * 0.45, 0.0)
	_drehen(k, "head", kopf.x * 0.60, kopf.y * 0.55, 0.04 * sin(zeit * 0.43 + e))
	for seite in [1.0, -1.0]:          # Schultern haengen: nach vorn und hinab
		var i: int = k.find_bone("shoulder.L" if seite > 0.0 else "shoulder.R")
		var dreh: Quaternion = Quaternion(Vector3.UP, -0.20 * seite * haengt) * Quaternion(Vector3.BACK, -0.13 * seite * haengt)
		_um_achsen(k, i, dreh)


static func _drehen(k: Skeleton3D, knochen: String, gier: float, nick: float, neig: float) -> void:
	var i: int = k.find_bone(knochen)
	k.set_bone_pose_rotation(i, k.get_bone_pose_rotation(i) * Quaternion(Vector3.UP, gier) * Quaternion(Vector3.RIGHT, nick) * Quaternion(Vector3.BACK, neig))


## Dreht einen Knochen um die Achsen der Figur.
static func _um_achsen(k: Skeleton3D, i: int, dreh: Quaternion) -> void:
	var h: Quaternion = k.get_bone_global_pose(k.get_bone_parent(i)).basis.get_rotation_quaternion()
	k.set_bone_pose_rotation(i, h.inverse() * dreh * h * k.get_bone_pose_rotation(i))


## Zwei Gelenke: von `ab` ueber einen Knick in Richtung `quer` nach `hin`; gibt Knick und Ende zurueck.
static func _knick(ab: Vector3, hin: Vector3, a: float, b: float, quer: Vector3) -> Array:
	var weg: Vector3 = hin - ab
	var d: float = clampf(weg.length(), absf(a - b) + 0.02, (a + b) * 0.9985)
	weg = weg.normalized()
	quer = (quer - weg * quer.dot(weg)).normalized()
	var x: float = (a * a - b * b + d * d) / (2.0 * d)
	return [ab + weg * x + quer * sqrt(maxf(a * a - x * x, 0.0)), ab + weg * d]


## Bringt den Ballen nach `ziel` (Figur), dreht den Fuss um die Hochachse und hebt die Ferse; das Knie weicht in seiner Ebene aus.
static func _bein(k: Skeleton3D, seite: String, ziel: Vector3, gier: float, ferse: float) -> void:
	var o: int = k.find_bone("thigh." + seite)
	var u: int = k.find_bone("shin." + seite)
	var f: int = k.find_bone("foot." + seite)
	var h: Transform3D = k.get_bone_global_pose(k.get_bone_parent(o))
	var to: Transform3D = k.get_bone_global_pose(o)
	var tu: Transform3D = k.get_bone_global_pose(u)
	var tf: Transform3D = k.get_bone_global_pose(f)
	var zehe: Vector3 = k.get_bone_global_pose(k.find_bone("toe." + seite)).origin
	# das Becken neigt sich mit dem Rumpf, der Fuss nicht
	var quer_achse: Vector3 = Basis(Vector3.UP, gier) * Vector3.RIGHT
	var dreh: Quaternion = Quaternion(quer_achse, ferse) * Quaternion(Vector3.UP, gier) * h.basis.get_rotation_quaternion().inverse()
	var rf: Quaternion = dreh * tf.basis.get_rotation_quaternion()
	var a: float = to.origin.distance_to(tu.origin)
	var b: float = tu.origin.distance_to(tf.origin)
	# das Knie zeigt immer nach vorn, zwischen Becken und Fuss; zur Seite weicht es hoechstens so weit aus wie KNIE_SEITE (sonst folgte es bei
	# gebeugtem Rumpf dem gekippten Becken nach hinten und schluege beim Drehen nach aussen)
	var hin: Vector3 = ziel - dreh * (zehe - tf.origin)
	var laengs: Vector3 = (hin - to.origin).normalized()
	var becken: float = atan2(h.basis.z.x, h.basis.z.z)
	var vorn: Vector3 = Basis(Vector3.UP, becken + angle_difference(becken, gier) * 0.5) * Vector3.BACK
	vorn = (vorn - laengs * vorn.dot(laengs)).normalized()
	var neben: Vector3 = laengs.cross(vorn)
	var knie: Vector3 = tu.origin - to.origin + vorn * 0.05
	var kn: Array = _knick(to.origin, hin, a, b, vorn + neben * KNIE_SEITE * tanh(knie.dot(neben) / maxf(knie.dot(vorn), 0.05) / KNIE_SEITE))
	var qo: Quaternion = Quaternion((tu.origin - to.origin).normalized(), (kn[0] - to.origin).normalized()) * to.basis.get_rotation_quaternion()
	var qu: Quaternion = Quaternion((tf.origin - tu.origin).normalized(), (kn[1] - kn[0]).normalized()) * tu.basis.get_rotation_quaternion()
	k.set_bone_pose_rotation(o, h.basis.get_rotation_quaternion().inverse() * qo)
	k.set_bone_pose_rotation(u, qo.inverse() * qu)
	k.set_bone_pose_rotation(f, qu.inverse() * rf)


## Hebt die beiden Bahnen des Schurzes (je ein Knochen) so weit an, dass kein Oberschenkel hindurchsticht: jede liegt auf den Schenkeln auf und
## verdreht sich, wenn einer weiter vorn (hinten) ist als der andere. Haengt sie schon frei, bleibt sie, wie sie ist.
static func _schurz(k: Skeleton3D) -> void:
	const HALB: float = 0.088          # halbe Breite
	const LANG: float = 0.30
	for v in [1.0, -1.0]:          # vorn, hinten
		var i: int = k.find_bone("flap_front" if v > 0.0 else "flap_back")
		var lage: Transform3D = k.get_bone_global_pose(i)
		var hing: float = atan2(lage.basis.y.z * v, -lage.basis.y.y)
		var muss: Array[float] = [hing, hing]
		for f in 2:
			var oben: Vector3 = k.get_bone_global_pose(k.find_bone(["thigh.L", "thigh.R"][f])).origin - lage.origin
			var unten: Vector3 = k.get_bone_global_pose(k.find_bone(["shin.L", "shin.R"][f])).origin - lage.origin
			for n in 7:
				var c: Vector3 = oben.lerp(unten, 0.15 + 0.12 * n)
				var dick: float = lerpf(0.095 if v > 0.0 else 0.120, 0.082, n / 6.0) + 0.016
				var neben: float = maxf(absf(c.x) - HALB, 0.0)
				var weit: float = Vector2(c.y, c.z).length()
				if neben >= dick or weit > LANG + 0.10:
					continue
				dick = sqrt(dick * dick - neben * neben) * (1.0 - smoothstep(LANG, LANG + 0.10, weit))
				muss[f] = maxf(muss[f], atan2(c.z * v, -c.y) + asin(minf(dick / weit, 0.9)))
		var hoch: float = minf(maxf(muss[0], muss[1]), 1.3)
		if hoch <= hing + 0.001:
			continue
		# der Schenkel links (+x) weiter vorn: die Bahn dreht sich um ihre Laengsachse, ihre Mitte haengt dafuer tiefer
		var schief: float = clampf(0.55 * LANG * 0.8 * (sin(muss[0]) - sin(muss[1])) / (2.0 * HALB), -0.4, 0.4)
		hoch = maxf(hoch - absf(schief) * HALB / (LANG * 0.8), hing)
		_um_achsen(k, i, Quaternion(Vector3.RIGHT, -v * (hoch - hing)) * Quaternion(Vector3.UP, -v * atan(schief)))


## Haende nach hl, hr (in der Figur, bei Groesse 1), Anteil gl, gr. Links und rechts: Ellbogen el, er zeigt dorthin; il, ir: wohin die Handflaeche oder
## der Schild zeigt; klinge: Richtung des Schwerts. bebt laesst die Haende zittern.
func _arme(m: Dictionary, zeit: float) -> void:
	var bebt: float = wert(m, "bebt", zeit, 0.0)
	for f in 2:
		var g: float = wert(m, ["gl", "gr"][f], zeit, 0.0) * (1.0 - smoothstep(-0.6, 0.2, zeit - m["an"]))
		if g <= 0.0:
			continue
		var seite: float = 1.0 if f == 0 else -1.0
		var ziel: Vector3 = wert(m, ["hl", "hr"][f], zeit, Vector3(0.25 * seite, 0.9, 0.1))
		ziel += Vector3(sin(zeit * 41.0 + f), sin(zeit * 47.0 + 2.0 * f), 0) * 0.004 * bebt
		_arm(m, f, ziel, wert(m, ["el", "er"][f], zeit, Vector3(0.6 * seite, -0.8, -0.3)), wert(m, ["il", "ir"][f], zeit, Vector3.ZERO), wert(m, "klinge", zeit, Vector3.ZERO), g)


static func _arm(m: Dictionary, f: int, ziel: Vector3, ellbogen: Vector3, innen: Vector3, klinge: Vector3, g: float) -> void:
	var k: Skeleton3D = m["k"]
	var seite: String = ["L", "R"][f]
	var vz: float = 1.0 if f == 0 else -1.0
	var schulter: int = k.find_bone("shoulder." + seite)
	var o: int = k.find_bone("upper_arm." + seite)
	var u: int = k.find_bone("forearm." + seite)
	var h: int = k.find_bone("hand." + seite)
	# geht die Hand hoch, hebt sich die Schulter mit
	var steigt: float = clampf((ziel.y - k.get_bone_global_pose(o).origin.y + 0.05) / 0.45, 0.0, 1.0)
	_um_achsen(k, schulter, Quaternion(Vector3.BACK, 0.38 * steigt * vz * g * m.get("schulter", 1.0)))
	var ts: Quaternion = k.get_bone_global_pose(schulter).basis.get_rotation_quaternion()
	var to: Transform3D = k.get_bone_global_pose(o)
	var tu: Transform3D = k.get_bone_global_pose(u)
	var th: Transform3D = k.get_bone_global_pose(h)
	var kn: Array = _knick(to.origin, th.origin.lerp(ziel, g), to.origin.distance_to(tu.origin), tu.origin.distance_to(th.origin),
		(tu.origin - to.origin).normalized().lerp(ellbogen.normalized(), g) + Vector3(0, 0, -0.01))
	var qo: Quaternion = Quaternion((tu.origin - to.origin).normalized(), (kn[0] - to.origin).normalized()) * to.basis.get_rotation_quaternion()
	var qu: Quaternion = Quaternion((th.origin - tu.origin).normalized(), (kn[1] - kn[0]).normalized()) * tu.basis.get_rotation_quaternion()
	var achse: Vector3 = (kn[1] - kn[0]).normalized()
	var qh: Quaternion = k.get_bone_pose_rotation(h)
	var ruhe_u: Basis = k.get_bone_global_rest(u).basis
	if f == 1 and klinge != Vector3.ZERO:
		var lokal: Vector3 = k.get_bone_global_rest(h).basis.inverse() * Vector3(-0.18, -0.18, 0.967)
		qu = _rollen(qu, achse, qu * qh * lokal, klinge, g)
		var jetzt: Vector3 = qu * qh * lokal
		var rest: Quaternion = Quaternion(jetzt.normalized(), klinge.normalized())
		var w: float = rest.get_angle()
		qh = qu.inverse() * Quaternion.IDENTITY.slerp(rest, g * minf(1.0, m.get("handgelenk", 0.95) / maxf(w, 0.01))) * qu * qh          # das Handgelenk gibt nur begrenzt nach
	elif innen != Vector3.ZERO:
		# Schild: seine Aussenseite; leere Hand: die Handflaeche
		var aussen: Vector3 = ruhe_u.inverse() * Vector3(0.7071 * vz, 0.7071, 0.0)
		qu = _rollen(qu, achse, qu * (aussen if m["art"] == "krieger" else -aussen), innen, g)
	k.set_bone_pose_rotation(o, ts.inverse() * qo)
	k.set_bone_pose_rotation(u, qo.inverse() * qu)
	k.set_bone_pose_rotation(h, qh)


## Dreht um die Achse des Unterarms, bis `jetzt` moeglichst nach `soll` zeigt.
static func _rollen(q: Quaternion, achse: Vector3, jetzt: Vector3, soll: Vector3, g: float) -> Quaternion:
	var a: Vector3 = jetzt - achse * jetzt.dot(achse)
	var b: Vector3 = soll - achse * soll.dot(achse)
	if a.length() < 0.05 or b.length() < 0.05:
		return q
	return Quaternion(achse, a.signed_angle_to(b, achse) * g * minf(b.length() / 0.3, 1.0)) * q
