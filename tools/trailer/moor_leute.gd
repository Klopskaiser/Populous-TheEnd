extends RefCounted

## Trailer Nr. 8: elf Braves gehen ruhig einer nach dem anderen ueber den Steg und die Rampe hinauf zum Altar. Die ersten vier kommen kurz vor
## ihrer OPFER-Zeit an, bleiben stehen, heben den Kopf und loesen sich in Licht auf (moor_aufloesen.gdshader); den Rest macht moor_licht.gd.
## Der Weg wird vom Ende her gerechnet: Strecke s <= 0 bis zum Halt. Jeder Fussballen steht, solange er belastet ist, fest an seinem Platz und auf der
## Hoehe des Bodens dort; die Beine folgen ihm (zwei Gelenke). Alles haengt nur an der Bildzeit.

const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const Leute: GDScript = preload("res://tools/trailer/leute.gd")
const Moor: GDScript = preload("res://tools/trailer/moor.gd")
const Kreis: GDScript = preload("res://tools/trailer/moor_kreis.gd")
const Zeit: GDScript = preload("res://tools/trailer/moor_zeit.gd")
const STAMM: Color = Color(0.60, 0.13, 0.66)
const TEMPO: float = 1.25          # m/s
const SCHRITT: float = 1.50        # m je Umlauf des Clips (zwei Schritte) bei Groesse 1
const BEINE: float = 0.85          # Ausschlag gegenueber dem Clip: er schreitet, er marschiert nicht
const ARME: float = 0.62
const HALT: float = 0.85           # so lange (s) wird er langsamer
## Belastet ist der linke Ballen von .. bis (Umlauf 0..1), der rechte einen halben Umlauf spaeter; in der Mitte steht der Koerper ueber ihm
const LAST: Vector2 = Vector2(0.075, 0.445)
const MITTE: float = 0.26
## So lange vor dem Aufloesen steht er
const VORHER: float = 0.50
## Je Mann: Halteplatz (x, z), wann er dort steht, x auf halbem Weg ueber die Plattform (z = MITTEN), Schwenk am Ende (dx/dz). Die Wege sind so
## gelegt, dass aus der Sicht der Kamera (5.8 bis 9.4 s) kein Nachfolgender vor dem steht, der sich gerade aufloest
const PLAETZE: Array = [
	[Vector2(0.50, 1.50), Zeit.OPFER[0] - VORHER, 0.25, 0.15], [Vector2(-0.06, 1.74), Zeit.OPFER[1] - VORHER, -0.36, -0.20],
	[Vector2(0.45, 1.52), Zeit.OPFER[2] - VORHER, -0.08, 0.0], [Vector2(-0.20, 1.55), Zeit.OPFER[3] - VORHER, -0.60, -0.20],
	[Vector2(0.36, 1.55), 10.75, -0.78, 0.0], [Vector2(-0.35, 3.10), 11.05, 0.0, 0.0], [Vector2(0.06, 5.15), 10.85, 0.0, 0.0], [Vector2(-0.05, 6.55), 11.15, 0.0, 0.0],
	[Vector2(0.08, 7.95), 11.50, 0.0, 0.0], [Vector2(-0.06, 9.35), 11.90, 0.0, 0.0], [Vector2(0.05, 10.85), 12.20, 0.0, 0.0]]
const MITTEN: float = 3.25
## Dieser sieht im Vorbeigehen zur Fuchsmagierin
const NEUGIERIG: int = 3
const BLICK: Vector2 = Vector2(3.35, 4.65)
const FUECHSIN: Vector3 = Vector3(2.35, 2.05, 6.7)

## Fuer moor_licht.gd: je Opfer {"figur", "beginn"}
var opfer: Array = []
var bereit: bool = false
var _maenner: Array = []
var _szene: SceneTree = null
var _grund: Array[Quaternion] = []       # Haltung `stand` je Knochen
var _huefte: Vector3 = Vector3.ZERO
var _ballen: Array = []                  # Ballen im Gang je Fuss, 128 Stellen eines Umlaufs
var _ruhe: Array[Vector3] = []           # Ballen im Stand


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	var vorlage: Node3D = Figuren.laden("nah/brave.glb")
	Figuren.stufen(vorlage)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 18
	for i in PLAETZE.size():
		var mann: Node3D = vorlage.duplicate()
		szene._buehne.add_child(mann)
		var haut: Color = Leute.HAUT[rng.randi_range(0, Leute.HAUT.size() - 1)]
		var haar: Color = Leute.HAAR[rng.randi_range(0, Leute.HAAR.size() - 1)]
		var gross: float = rng.randf_range(0.95, 1.04)
		var stoffe: Array[ShaderMaterial] = []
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
				if i < Zeit.OPFER.size():
					stoffe.append(_licht_stoff(mat, farbe))
					mi.set_surface_override_material(f, stoffe[-1])
				elif farbe != mat.albedo_color:
					var eigen: BaseMaterial3D = mat.duplicate()
					eigen.albedo_color = farbe
					mi.set_surface_override_material(f, eigen)
		_maenner.append({"nr": i, "figur": mann, "spieler": Figuren.spieler(mann), "k": Figuren.skelett(mann), "gross": gross, "eigen": rng.randf() * 50.0,
			"an": PLAETZE[i][1], "fuss": i % 2 if i < 4 else rng.randi_range(0, 1), "weg": _weg(PLAETZE[i], rng.randf_range(-0.12, 0.12)), "stoffe": stoffe})
		if i < Zeit.OPFER.size():
			opfer.append({"figur": mann, "beginn": Zeit.OPFER[i]})
	vorlage.free()


## Dieselben Farben, Texturen und Punktfarben, aber er kann in Licht zerfallen.
func _licht_stoff(mat: BaseMaterial3D, farbe: Color) -> ShaderMaterial:
	var werte: Dictionary = {"farbe": farbe, "metall": mat.metallic, "rau": mat.roughness, "uv_mal": Vector2(mat.uv1_scale.x, mat.uv1_scale.y),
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


## Weg vom Halteplatz zurueck bis hinter das Ende des Stegs, alle 2 cm ein Punkt (Index = Strecke vor dem Halt).
static func _weg(platz: Array, seit: float) -> PackedVector2Array:
	var aus: PackedVector2Array = PackedVector2Array()
	var p: Vector2 = platz[0]
	while aus.size() < 1500:
		aus.append(p)
		var dx: float = _quer(platz, seit, p.y + 0.02) - _quer(platz, seit, p.y)
		p.y += 0.02 * 0.02 / Vector2(dx, 0.02).length()
		p.x = _quer(platz, seit, p.y)
	return aus


## x des Wegs an der Stelle z: auf dem Steg dessen Mitte, dann ueber die Plattform zum Platz.
static func _quer(platz: Array, seit: float, z: float) -> float:
	const AB: float = 5.5
	var ende: Vector2 = platz[0]
	var gerade: float = Moor.steg_x(z) + seit
	if ende.y > 2.0:
		return lerpf(ende.x, gerade, smoothstep(0.0, 3.0, z - ende.y))
	if z > MITTEN:
		return lerpf(platz[2], gerade, smoothstep(MITTEN, AB, z))
	var l: float = MITTEN - ende.y
	var u: float = clampf((z - ende.y) / l, 0.0, 1.0)
	return lerpf(ende.x, platz[2], smoothstep(0.0, 1.0, u)) + platz[3] * l * u * (1.0 - u) * (1.0 - u)


## Punkt (x, z) des Wegs bei der Strecke s (<= 0 vor dem Halt) und Blickrichtung dort.
static func _ort(weg: PackedVector2Array, s: float) -> Vector3:
	var u: float = clampf(-s / 0.02, 0.0, weg.size() - 12.0)
	var i: int = int(u)
	var p: Vector2 = weg[i].lerp(weg[i + 1], u - i)
	var a: int = maxi(i - 8, 0)
	var r: Vector2 = weg[a].lerp(weg[a + 1], u - i) - weg[a + 10].lerp(weg[a + 11], u - i) if i >= 8 else weg[0] - weg[10]
	return Vector3(p.x, atan2(r.x, r.y), p.y)


## Was dort unter dem Fuss ist: Bohlen des Stegs und der Rampe, dann die Plattform.
static func fest(x: float, z: float) -> float:
	return Kreis.HOCH + 0.003 if Vector2(x, z).length() < Kreis.RUND else Moor.steg_hoch(z)


## Strecke zur Zeit tau (0 = steht): gleichmaessig, am Ende weich langsamer.
static func _strecke(tau: float) -> float:
	if tau > -HALT:
		var u: float = minf(tau, 0.0) / HALT
		return -TEMPO * HALT * 0.5 * u * u
	return TEMPO * (tau + HALT * 0.5)


static func _wann(s: float) -> float:
	const BREMS: float = TEMPO * HALT * 0.5
	return -HALT * sqrt(maxf(-s, 0.0) / BREMS) if s > -BREMS else s / TEMPO - HALT * 0.5


## Mischt Gang (Umlauf p, Anteil w) und Stand in das Skelett.
func _haltung(m: Dictionary, p: float, w: float) -> void:
	var k: Skeleton3D = m["k"]
	var s: AnimationPlayer = m["spieler"]
	k.reset_bone_poses()          # Knochen ohne eigene Spur setzt seek() nicht zurueck, sonst hinge das Bild am vorigen
	s.play("walk")
	s.seek(fposmod(p, 1.0) * s.current_animation_length * 0.9999, true)
	s.pause()
	for i in k.get_bone_count():
		var name: String = k.get_bone_name(i)
		var teil: float = ARME if "arm" in name or "hand" in name or "shoulder" in name else BEINE
		k.set_bone_pose_rotation(i, _grund[i].slerp(k.get_bone_pose_rotation(i), teil * w))
	k.set_bone_pose_position(0, _huefte.lerp(k.get_bone_pose_position(0), BEINE * w))


## Beim allerersten Stellen (noch im Aufbau) bewegen die Clips die Knochen nicht; dann wird beim naechsten Mal noch einmal gemessen.
func _vermessen() -> void:
	_grund.clear()
	_ruhe.clear()
	_ballen.clear()
	var m: Dictionary = _maenner[0]
	var k: Skeleton3D = m["k"]
	var s: AnimationPlayer = m["spieler"]
	k.reset_bone_poses()
	s.play("stand")
	s.seek(0.0, true)
	for i in k.get_bone_count():
		_grund.append(k.get_bone_pose_rotation(i))
	_huefte = k.get_bone_pose_position(0)
	for f in 2:
		_ruhe.append(k.get_bone_global_pose(k.find_bone(["toe.L", "toe.R"][f])).origin)
		_ballen.append(PackedVector3Array())
	for i in 128:
		_haltung(m, i / 128.0, 1.0)
		for f in 2:
			_ballen[f].append(k.get_bone_global_pose(k.find_bone(["toe.L", "toe.R"][f])).origin)
	bereit = _ballen[0][0].distance_to(_ballen[0][64]) > 0.1


func _ballen_im_gang(f: int, p: float) -> Vector3:
	var u: float = fposmod(p, 1.0) * 128.0
	var i: int = int(u) % 128
	return _ballen[f][i].lerp(_ballen[f][(i + 1) % 128], u - floorf(u))


## Tritt eines Fusses in der Welt: Platz des Ballens und Boden dort. s = Strecke des Koerpers, wenn er darueber steht.
func _tritt(m: Dictionary, f: int, s: float) -> Vector3:
	var o: Vector3 = _ort(m["weg"], s)
	# im Gang setzt er schmaler auf als im Stand
	var x: float = _ruhe[f].x * (1.0 if s >= 0.0 else 0.88)
	var b: Vector3 = Basis(Vector3.UP, o.y) * Vector3(x, 0, _ruhe[f].z - (0.085 if s < 0.0 else 0.0)) * m["gross"]
	var p: Vector2 = Vector2(o.x + b.x, o.z + b.z)
	return Vector3(p.x, fest(p.x, p.y), p.y)


## Wo der Ballen eines Fusses zur Zeit tau hingehoert: {"platz": Welt, "hebt": 0..1 im Schwung, ...}. Der letzte Tritt schliesst neben dem anderen Fuss.
func _fuss(m: Dictionary, f: int, tau: float, s: float) -> Dictionary:
	var lang: float = SCHRITT * m["gross"]
	# Umlauf, in dem dieser Fuss belastet ist: Mitte bei s = (n + versatz) * lang; der Standfuss m.fuss hat versatz 0
	var versatz: float = 0.0 if f == m["fuss"] else -0.5
	var n: int = floori(s / lang - versatz + 0.5)
	n = mini(n, 0)
	var mitte: float = (n + versatz) * lang
	var ab: float = _wann(mitte + (LAST.y - MITTE) * lang) if mitte < 0.0 else 1e6
	var an: float = _wann(mitte + (LAST.x - MITTE) * lang)
	if tau >= an and tau <= ab:
		return {"von": _tritt(m, f, mitte), "u": 0.0, "steht": true}
	if tau < an:
		var vorher: float = mitte - lang
		return {"von": _tritt(m, f, vorher), "nach": _tritt(m, f, mitte), "steht": false,
			"s0": vorher + (LAST.y - MITTE) * lang, "s1": mitte + (LAST.x - MITTE) * lang, "t0": _wann(vorher + (LAST.y - MITTE) * lang), "t1": an}
	if n == 0:          # schliesst zum Standfuss auf
		if tau >= SCHLUSS:
			return {"von": _tritt(m, f, 0.0), "u": 0.0, "steht": true}
		return {"von": _tritt(m, f, mitte), "nach": _tritt(m, f, 0.0), "steht": false, "s0": mitte + (LAST.y - MITTE) * lang, "s1": 0.0, "t0": ab, "t1": SCHLUSS}
	var spaeter: float = mitte + lang
	return {"von": _tritt(m, f, mitte), "nach": _tritt(m, f, spaeter), "steht": false,
		"s0": mitte + (LAST.y - MITTE) * lang, "s1": spaeter + (LAST.x - MITTE) * lang, "t0": ab, "t1": _wann(spaeter + (LAST.x - MITTE) * lang)}


const SCHLUSS: float = -0.02       # dann setzt der zweite Fuss neben dem ersten auf


static func _gang_anteil(tau: float) -> float:
	return 1.0 - smoothstep(-0.55, 0.02, tau)


func stellen(zeit: float) -> void:
	if not bereit:
		_vermessen()
	for m in _maenner:
		_mann(m, zeit)


func _mann(m: Dictionary, zeit: float) -> void:
	var tau: float = zeit - m["an"]
	var s: float = _strecke(tau)
	var gross: float = m["gross"]
	var lang: float = SCHRITT * gross
	var basis_p: float = MITTE + 0.5 * m["fuss"]
	var w: float = _gang_anteil(tau)
	var auf: float = 0.0
	var figur: Node3D = m["figur"]
	if m["nr"] < Zeit.OPFER.size():
		auf = (zeit - Zeit.OPFER[m["nr"]]) / Zeit.AUFLOESEN
		figur.visible = auf < 1.0
		for mat: ShaderMaterial in m["stoffe"]:
			mat.set_shader_parameter("fort", clampf(auf, 0.0, 1.0))
		if not figur.visible:
			return
	_haltung(m, basis_p + s / lang, w)
	var o: Vector3 = _ort(m["weg"], s)
	# Fuesse: Platz am Boden, dazwischen getragen; der Koerper liegt in der Mitte beider Hoehen
	var hoch: Array = [0.0, 0.0]
	var lage: Array = []
	var k: Skeleton3D = m["k"]
	for f in 2:
		var t: Dictionary = _fuss(m, f, tau, s)
		lage.append(t)
		if t["steht"]:
			hoch[f] = t["von"].y
		else:
			var u: float = clampf((tau - t["t0"]) / maxf(t["t1"] - t["t0"], 0.01), 0.0, 1.0)
			t["u"] = u
			# hinauf hebt er den Fuss frueh, hinab senkt er ihn spaet
			hoch[f] = lerpf(t["von"].y, t["nach"].y, smoothstep(0.05, 0.55, u) if t["nach"].y > t["von"].y else smoothstep(0.5, 1.0, u))
	var tief: float = minf(hoch[0], hoch[1])
	var mitte: float = lerpf(tief, (hoch[0] + hoch[1]) * 0.5, 0.85)
	figur.transform = Transform3D(Basis(Vector3.UP, o.y).scaled(Vector3.ONE * gross), Vector3(o.x, mitte, o.z))
	var zurueck: Transform3D = figur.transform.affine_inverse()
	for f in 2:
		var t: Dictionary = lage[f]
		var jetzt: Vector3 = k.get_bone_global_pose(k.find_bone(["toe.L", "toe.R"][f])).origin
		var rueck: Vector3 = Vector3.ZERO
		if t["steht"]:
			rueck = zurueck * t["von"] - Vector3(jetzt.x, 0, jetzt.z)
		else:
			var a: Vector3 = _abstand(m, f, t["von"], t["s0"], t["t0"], basis_p, lang)
			var b: Vector3 = _abstand(m, f, t["nach"], t["s1"], t["t1"], basis_p, lang)
			rueck = a.lerp(b, smoothstep(0.0, 1.0, t["u"]))
		rueck.y = (hoch[f] - mitte) / gross
		_bein(k, ["L", "R"][f], rueck)
	_kopf(m, zeit, tau, auf)


## Wie weit der Ballen am Beginn oder Ende eines Schwungs neben der Haltung aus dem Clip liegt (in der Figur).
func _abstand(m: Dictionary, f: int, platz: Vector3, s: float, t: float, basis_p: float, lang: float) -> Vector3:
	var o: Vector3 = _ort(m["weg"], s)
	var lage: Transform3D = Transform3D(Basis(Vector3.UP, o.y).scaled(Vector3.ONE * m["gross"]), Vector3(o.x, 0, o.z))
	var clip: Vector3 = _ruhe[f].lerp(_ballen_im_gang(f, basis_p + s / lang), _gang_anteil(t))
	var da: Vector3 = lage.affine_inverse() * Vector3(platz.x, 0, platz.z)
	return Vector3(da.x - clip.x, 0, da.z - clip.z)


## Verschiebt den Fuss um `rueck` (Figur); Huefte und Drehung des Fusses bleiben, das Knie weicht in seiner Ebene aus.
static func _bein(k: Skeleton3D, seite: String, rueck: Vector3) -> void:
	var o: int = k.find_bone("thigh." + seite)
	var u: int = k.find_bone("shin." + seite)
	var f: int = k.find_bone("foot." + seite)
	var h: Transform3D = k.get_bone_global_pose(k.get_bone_parent(o))
	var to: Transform3D = k.get_bone_global_pose(o)
	var tu: Transform3D = k.get_bone_global_pose(u)
	var tf: Transform3D = k.get_bone_global_pose(f)
	var a: float = to.origin.distance_to(tu.origin)
	var b: float = tu.origin.distance_to(tf.origin)
	var hin: Vector3 = tf.origin + rueck - to.origin
	var d: float = clampf(hin.length(), absf(a - b) + 0.02, (a + b) * 0.9985)
	hin = hin.normalized()
	# Knie zeigt nach vorn; ist das Bein fast gestreckt, gilt die Richtung der Figur
	var quer: Vector3 = tu.origin - to.origin + Vector3(0, 0, 0.03)
	quer = (quer - hin * quer.dot(hin)).normalized()
	var x: float = (a * a - b * b + d * d) / (2.0 * d)
	var knie: Vector3 = to.origin + hin * x + quer * sqrt(maxf(a * a - x * x, 0.0))
	var knoechel: Vector3 = to.origin + hin * d
	var qo: Quaternion = Quaternion((tu.origin - to.origin).normalized(), (knie - to.origin).normalized()) * to.basis.get_rotation_quaternion()
	var qu: Quaternion = Quaternion((tf.origin - tu.origin).normalized(), (knoechel - knie).normalized()) * tu.basis.get_rotation_quaternion()
	k.set_bone_pose_rotation(o, h.basis.get_rotation_quaternion().inverse() * qo)
	k.set_bone_pose_rotation(u, qo.inverse() * qu)
	k.set_bone_pose_rotation(f, qu.inverse() * tf.basis.get_rotation_quaternion())


## Ruhiger Blick, jeder ein wenig anders; am Altar hebt er den Kopf zur Kugel.
func _kopf(m: Dictionary, zeit: float, tau: float, auf: float) -> void:
	var k: Skeleton3D = m["k"]
	var e: float = m["eigen"]
	var da: float = smoothstep(-0.30, 0.45, tau) if m["nr"] < 5 else 0.0
	var blick: float = (0.09 * sin(zeit * 0.55 + e) + 0.05 * sin(zeit * 1.31 + e * 2.0)) * (1.0 - da)
	var nick: float = lerpf(0.05 + 0.06 * sin(e * 3.7) + 0.03 * sin(zeit * 0.8 + e * 3.0), -0.42, da)
	var hin: Vector3 = m["figur"].transform.affine_inverse() * (Kreis.KUGEL if da > 0.0 else FUECHSIN)
	var gier: float = clampf(atan2(hin.x, hin.z), -1.1, 1.1)
	if da > 0.0:
		blick += gier * 0.55 * da
	elif m["nr"] == NEUGIERIG:
		var an: float = smoothstep(BLICK.x, BLICK.x + 0.45, zeit) * (1.0 - smoothstep(BLICK.y - 0.5, BLICK.y, zeit))
		blick = lerpf(blick, gier * 0.92, an)
		nick = lerpf(nick, -0.04, an)
	_drehen(k, "neck", blick * 0.35, nick * 0.4, 0.0)
	_drehen(k, "head", blick * 0.65, nick * 0.6, 0.04 * sin(zeit * 0.43 + e))
	# atmet; beim Aufloesen oeffnet sich die Brust ein wenig
	_drehen(k, "chest", 0.0, 0.012 * sin(zeit * 1.5 + e) - 0.05 * da - 0.05 * smoothstep(0.0, 0.8, auf), 0.0)


static func _drehen(k: Skeleton3D, knochen: String, gier: float, nick: float, neig: float) -> void:
	var i: int = k.find_bone(knochen)
	k.set_bone_pose_rotation(i, k.get_bone_pose_rotation(i) * Quaternion(Vector3.UP, gier) * Quaternion(Vector3.RIGHT, nick) * Quaternion(Vector3.BACK, neig))
