extends RefCounted

## Trailer Nr. 6: der Platz der Drachenmaid. Sie unterschreibt mit der Zeigekralle (Clip und Lage aus einheiten/film_drachenmaid.py),
## zwei Techniker halten das Brett mit dem Papyrus, andere gehen durch die Strasse. Alles haengt nur an der Bildzeit.
## Der Knoten `_platz` ist der Raum der Figur: sie sieht dort nach +z, in der Welt nach -z.

const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const GrosseWelt: GDScript = preload("res://tools/trailer/grosse_welt.gd")
const KARTEN: String = "D:/game/gymnastikschuh/einheiten/out/trailer/karten"
const STAMM: Color = Color(0.78, 0.50, 0.05)
## Bildzeit = Clipzeit + VERSATZ
const VERSATZ: float = 7.4
const BREITE: float = 0.62
## Papyrus auf dem Brett von UNTEN bis OBEN (m entlang O ab der Mitte der Unterschrift), darueber hinaus rollt er sich.
const UNTEN: float = -0.19
const OBEN: float = 0.55
const ROLLE: Vector2 = Vector2(0.055, 0.085)
const HAUT: Array[Color] = [Color(1, 1, 1), Color(0.70, 0.62, 0.58), Color(0.94, 0.90, 0.84), Color(0.60, 0.52, 0.48)]
const HAAR: Array[Color] = [Color(1, 1, 1), Color(0.45, 0.42, 0.42), Color(1.5, 0.95, 0.7), Color(0.7, 0.66, 0.62)]
## Techniker in der Strasse: Start (x, z), Richtung (x, z) je Sekunde
const GEHER: Array = [
	[Vector2(3.6, 44), Vector2(0, -1.25)], [Vector2(4.6, 42.6), Vector2(0, -1.25)], [Vector2(-4.4, 64), Vector2(0, 1.25)], [Vector2(-3.2, 70), Vector2(0, -1.25)],
	[Vector2(-19, -14), Vector2(1.2, 0.35)], [Vector2(-9, -20), Vector2(-1.2, 0.1)], [Vector2(-7.6, -21), Vector2(-1.2, 0.1)], [Vector2(12, -19), Vector2(-1.2, -0.2)],
	[Vector2(5.2, 78), Vector2(0, -1.25)], [Vector2(-5.0, 60), Vector2(0, 1.25)], [Vector2(9.5, 24), Vector2(-0.5, -1.15)], [Vector2(10.6, 25), Vector2(-0.5, -1.15)],
	[Vector2(-15, 14), Vector2(0.3, -1.2)], [Vector2(-12, 2), Vector2(-0.4, 1.2)], [Vector2(15, 6), Vector2(-0.2, -1.2)], [Vector2(-3, -26), Vector2(1.25, 0.1)],
]

## Sie faehrt zum Spaeher herum (Bildzeit von, bis; Grad um y); ihr Clip loest dabei die Verdrehung von Hals und Rumpf auf.
const WENDE: Array[float] = [15.45, 16.25, -152.0]
## Im Feuer verschwinden Brett, Halter und Fussgaenger, danach steht der Platz frei.
const FREI: float = 17.36
## Die Halter lassen das Brett fallen und rennen weg.
const FLUCHT: float = 16.22

var _platz: Node3D = Node3D.new()
## Brett, Papyrus und die beiden Halter: weichen zurueck, wenn sie herumfaehrt
var _pult: Node3D = Node3D.new()
## Brett und Papyrus allein: fallen, wenn die Halter loslassen
var _brett: Node3D = Node3D.new()
var _figur: Node3D = null
var _maid: AnimationPlayer = null
var _knochen: Skeleton3D = null
var _u: Vector3
var _o: Vector3
var _n: Vector3
var _mitte: Vector3
var _daten: Dictionary
var _strich: ShaderMaterial = null
var _halter: Array = []
var _geher: Array = []
var _rauch: Array = []
var _glut: OmniLight3D = null
var _boden: Callable
## Groesster Abstand (m) der Handgelenke der Halter von ihrem Ziel.
var _daneben: float = 0.0


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func aufstellen(buehne: Node, stoff: Callable, boden: Callable, nah: bool) -> void:
	_boden = boden
	buehne.add_child(_platz)
	_platz.add_child(_pult)
	_pult.add_child(_brett)
	_platz.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, boden.call(0.0, 0.0), 0))
	_daten = JSON.parse_string(FileAccess.get_file_as_string(KARTEN + "/unterschrift.json"))
	_mitte = _v(_daten["mitte"])
	_u = _v(_daten["u"])
	_o = _v(_daten["o"])
	_n = _v(_daten["n"])
	if not nah:
		return
	var figur: Node3D = Figuren.laden("trailer/modelle/dragon_maid_sign.glb")
	_platz.add_child(figur)
	_figur = figur
	for mi: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 2.0
		for i in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.mesh.surface_get_material(i)
			if mat.resource_name == "koerper_kragen":
				mat.backlight_enabled = true
				mat.backlight = Color(0.30, 0.16, 0.05)
	_maid = Figuren.spieler(figur)
	_knochen = Figuren.skelett(figur)
	_blatt(stoff)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 23
	var vorlage: Node3D = Figuren.laden("nah/techniker.glb")
	for n in ["Hammer", "Hammer_Stiel"]:
		vorlage.find_child(n, true, false).visible = false
	Figuren.hose(vorlage)
	for seite in [1.0, -1.0]:
		var ort: Vector3 = _mitte + _o * 0.21 + _u * seite * (BREITE * 0.5 + 0.40)
		_halter.append(_mann(_pult, vorlage, Transform3D(Basis(Vector3.UP, PI * 0.5 * seite), Vector3(ort.x, 0, ort.z - 0.03)), rng, 1 if seite > 0.0 else 0))
		_halter[-1]["seite"] = seite
	Figuren.stufen(vorlage)
	for g in GEHER:
		var m: Dictionary = _mann(buehne, vorlage, Transform3D(), rng, rng.randi_range(0, 3))
		m["weg"] = g
		_geher.append(m)
	vorlage.free()
	# feiner Rauch von der Kralle
	for i in 12:
		var q: MeshInstance3D = MeshInstance3D.new()
		q.mesh = QuadMesh.new()
		q.material_override = stoff.call("qualm", {"eigen": i * 2.1, "weich": 0.05, "nahtod": 0.1, "ton": Vector3(0.20, 0.16, 0.15), "glut": Vector3(0.35, 0.13, 0.04)})
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.extra_cull_margin = 1.0
		_platz.add_child(q)
		_rauch.append(q)
	_glut = OmniLight3D.new()
	_glut.light_color = Color(1.0, 0.42, 0.10)
	_glut.omni_range = 0.9
	_platz.add_child(_glut)
	# Licht fuer die Nahaufnahme: warm von der Halle links hinten, ein wenig von der Kamera
	for l in [[Vector3(1.7, 2.3, -1.6), Color(1.0, 0.68, 0.46), 1.15, 5.0], [Vector3(-2.4, 2.2, -1.2), Color(1.0, 0.74, 0.58), 1.1, 5.5]]:
		var licht: OmniLight3D = OmniLight3D.new()
		licht.light_color = l[1]
		licht.light_energy = l[2]
		licht.omni_range = l[3]
		licht.light_specular = 0.3
		_platz.add_child(licht)
		licht.position = l[0]


func _mann(eltern: Node, vorlage: Node3D, wo: Transform3D, rng: RandomNumberGenerator, art: int) -> Dictionary:
	var figur: Node3D = vorlage.duplicate()
	eltern.add_child(figur)
	figur.transform = wo
	for mi: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 1.0
		for i in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null or not (mat.resource_name in ["nah_haut", "nah_haar", "nah_stamm"]):
				continue
			var eigen: BaseMaterial3D = mat.duplicate()
			var ton: Color = HAUT[art] if mat.resource_name == "nah_haut" else HAAR[art]
			eigen.albedo_color = STAMM if mat.resource_name == "nah_stamm" else Color(mat.albedo_color.r * ton.r, mat.albedo_color.g * ton.g, mat.albedo_color.b * ton.b)
			mi.set_surface_override_material(i, eigen)
	return {"figur": figur, "spieler": Figuren.spieler(figur), "knochen": Figuren.skelett(figur), "eigen": rng.randf() * 20.0}


func _blatt(stoff: Callable) -> void:
	# Brett darunter
	var holz: StandardMaterial3D = StandardMaterial3D.new()
	holz.albedo_texture = GrosseWelt.bild(KARTEN + "/rinde.png")
	holz.albedo_color = Color(0.62, 0.46, 0.36)
	holz.uv1_triplanar = true
	holz.uv1_scale = Vector3(1.2, 5.0, 1.2)
	holz.roughness = 0.75
	var eisen: StandardMaterial3D = StandardMaterial3D.new()
	eisen.albedo_color = Color(0.16, 0.15, 0.16)
	eisen.metallic = 0.7
	eisen.roughness = 0.45
	var lage: Basis = Basis(-_u, _n, _o)          # x quer, y zu ihr, z auf dem Blatt nach oben
	if lage.determinant() < 0.0:
		lage = Basis(_u, _n, _o)
	var hoch: float = OBEN - UNTEN + 0.03
	for t in [[Vector3(BREITE + 0.10, 0.022, hoch), Vector3(0, -0.014, (OBEN + UNTEN) * 0.5), holz], [Vector3(BREITE + 0.12, 0.030, 0.030), Vector3(0, -0.014, OBEN + 0.01), eisen],
			[Vector3(BREITE + 0.12, 0.030, 0.030), Vector3(0, -0.014, UNTEN - 0.005), eisen]]:
		var kasten: BoxMesh = BoxMesh.new()
		kasten.size = t[0]
		var inst: MeshInstance3D = MeshInstance3D.new()
		inst.mesh = kasten
		inst.material_override = t[2]
		_brett.add_child(inst)
		inst.transform = Transform3D(lage, _mitte + lage * t[1])
	# Papyrus: unten und oben eingerollt
	var linie: Array = []
	var lang: float = OBEN - UNTEN + ROLLE.x + ROLLE.y
	for i in 91:
		var s: float = UNTEN - ROLLE.x + lang * i / 90.0
		var v: float = clampf(s, UNTEN, OBEN)
		var rest: float = s - v
		var r: float = 0.020 if rest < 0.0 else 0.028
		var w: float = absf(rest) / r
		linie.append([v + signf(rest) * r * sin(w), 0.0025 + r * (1.0 - cos(w)), 1.0 - (s - UNTEN + ROLLE.x) / lang])
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const Q: int = 24
	for p in linie:
		for q in Q + 1:
			var a: float = float(q) / Q
			st.set_uv(Vector2(a, p[2]))
			st.add_vertex(_mitte + _u * (a - 0.5) * BREITE + _o * p[0] + _n * (p[1] + 0.012 * pow(absf(a * 2.0 - 1.0), 9.0)))
	for i in linie.size() - 1:
		for q in Q:
			var a: int = i * (Q + 1) + q
			for w in [a, a + Q + 1, a + 1, a + 1, a + Q + 1, a + Q + 2]:
				st.add_index(w)
	st.generate_normals()
	var blatt: MeshInstance3D = MeshInstance3D.new()
	blatt.mesh = st.commit()
	blatt.material_override = stoff.call("papyrus", {"bild": GrosseWelt.bild(KARTEN + "/papyrus.png")})
	_brett.add_child(blatt)
	# der Schriftzug als Band
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zug: Array = _daten["zug"]
	var von: float = _daten["schreibt"]
	var dauer: float = _daten["fertig"] - von
	for i in zug.size():
		var a: Array = zug[maxi(i - 1, 0)]
		var b: Array = zug[mini(i + 1, zug.size() - 1)]
		var quer: Vector2 = Vector2(b[1] - a[1], b[2] - a[2]).normalized().orthogonal()
		var tempo: float = Vector2(b[1] - a[1], b[2] - a[2]).length() / maxf(b[0] - a[0], 0.0005)
		var dick: float = lerpf(0.0105, 0.0060, smoothstep(1.0, 3.0, tempo)) * (1.0 - 0.7 * smoothstep(0.93, 1.0, zug[i][0]))
		for r in [-1.0, 1.0]:
			st.set_uv(Vector2(von + dauer * zug[i][0], 0.5 + 0.5 * r))
			st.add_vertex(_mitte + _u * (zug[i][1] + quer.x * dick * r) + _o * (zug[i][2] + quer.y * dick * r) + _n * (0.0040 + 0.0008 * zug[i][0]))
	for i in zug.size() - 1:
		for w in [0, 1, 2, 1, 3, 2]:
			st.add_index(i * 2 + w)
	_strich = stoff.call("brandschrift")
	var band: MeshInstance3D = MeshInstance3D.new()
	band.mesh = st.commit()
	band.material_override = _strich
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_brett.add_child(band)


## Wo die Kralle zur Clipzeit t auf dem Blatt ist.
func _stelle(t: float) -> Vector3:
	var a: float = clampf((t - _daten["schreibt"]) / (_daten["fertig"] - _daten["schreibt"]), 0.0, 1.0)
	var zug: Array = _daten["zug"]
	var i: int = 0
	while i < zug.size() - 2 and zug[i + 1][0] < a:
		i += 1
	var w: float = clampf(inverse_lerp(zug[i][0], zug[i + 1][0], a), 0.0, 1.0)
	return _mitte + _u * lerpf(zug[i][1], zug[i + 1][1], w) + _o * lerpf(zug[i][2], zug[i + 1][2], w) + _n * 0.004


func stellen(zeit: float) -> void:
	if _maid == null:
		return
	var t: float = zeit - VERSATZ
	_maid.play("unterschrift")
	_maid.seek(clampf(t, 0.9, _maid.current_animation_length - 0.05), true)
	_maid.pause()
	_figur.rotation.y = deg_to_rad(WENDE[2]) * smoothstep(WENDE[0], WENDE[1], zeit)
	_strich.set_shader_parameter("jetzt", t)
	var schreibt: float = smoothstep(_daten["schreibt"] - 0.05, _daten["schreibt"] + 0.1, t) * (1.0 - smoothstep(_daten["fertig"], _daten["fertig"] + 0.5, t))
	_glut.position = _stelle(t) + _n * 0.05
	_glut.light_energy = 0.16 * schreibt * (0.8 + 0.2 * sin(zeit * 31.0))
	for i in _rauch.size():
		var a: float = fposmod(i / float(_rauch.size()) + zeit * 0.55, 1.0)
		var wann: float = t - a / 0.55
		var da: float = smoothstep(_daten["schreibt"], _daten["schreibt"] + 0.15, wann) * (1.0 - smoothstep(_daten["fertig"] - 0.1, _daten["fertig"] + 0.1, wann))
		_rauch[i].position = _stelle(wann) + Vector3(0.05 * a * sin(i * 3.0 + zeit), 0.34 * a, -0.05 * a)
		_rauch[i].scale = Vector3.ONE * (0.03 + 0.20 * a)
		_rauch[i].material_override.set_shader_parameter("kraft", 0.40 * da * pow(1.0 - a, 1.3))
	_pult.position = Vector3(0, 0, 1.5 * smoothstep(15.7, 17.0, zeit))
	_pult.visible = zeit < FREI
	var faellt: float = clampf((zeit - FLUCHT - 0.08) / 0.46, 0.0, 1.0)
	var kipp: Basis = Basis(_u, _n.signed_angle_to(Vector3.UP, _u) * pow(faellt, 1.5))
	_brett.transform = Transform3D(kipp, _mitte - kipp * _mitte + Vector3(0, (0.06 - _mitte.y) * faellt * faellt, 0.35 * faellt))
	for h in _halter:
		_halten(h, zeit)
	for g in _geher:
		g["figur"].visible = zeit < FREI
		var weg: Array = g["weg"]
		var ort: Vector2 = weg[0] + weg[1] * zeit
		g["figur"].transform = Transform3D(Basis(Vector3.UP, atan2(weg[1].x, weg[1].y)), Vector3(ort.x, _boden.call(ort.x, ort.y), ort.y))
		var sp: AnimationPlayer = g["spieler"]
		sp.play("walk")
		sp.seek(fposmod(zeit * 0.62 + g["eigen"], sp.current_animation_length), true)
		sp.pause()


func _halten(h: Dictionary, zeit: float) -> void:
	var k: Skeleton3D = h["knochen"]
	if not h.has("stand"):
		h["stand"] = h["figur"].transform
	h["figur"].transform = h["stand"]
	var sp: AnimationPlayer = h["spieler"]
	var e: float = h["eigen"]
	k.reset_bone_poses()
	sp.play("idle")
	sp.seek(fposmod(zeit * 0.6 + e, sp.current_animation_length), true)
	sp.pause()
	var fertig: float = smoothstep(_daten["fertig"] + 0.1, _daten["fertig"] + 0.7, zeit - VERSATZ)
	# Beide sehen auf die Unterschrift, danach hebt der eine den Blick zu ihr.
	_drehen(k, "spine", 0.0, 0.09, 0.0)
	_drehen(k, "neck", -0.22 * h["seite"], 0.10, 0.0)
	_drehen(k, "head", -0.25 * h["seite"], 0.22 - 0.30 * fertig + 0.02 * sin(zeit * 1.1 + e), 0.03 * sin(zeit * 0.7 + e))
	# Als sie herumfaehrt, schrecken sie zurueck und wenden die Gesichter vom Feuer ab.
	var schreck: float = smoothstep(15.6, 16.3, zeit)
	_drehen(k, "spine", 0.0, -0.20 * schreck, 0.0)
	_drehen(k, "neck", 0.30 * h["seite"] * schreck, -0.14 * schreck, 0.0)
	_drehen(k, "head", 0.35 * h["seite"] * schreck, -0.18 * schreck, -0.18 * h["seite"] * schreck)
	var raum: Transform3D = (h["figur"].transform as Transform3D).affine_inverse()
	# Die Hand naeher an ihr greift tiefer. Bei Blickrichtung zum Blatt ist das je nach Seite die linke oder rechte.
	for hand in [[".R" if h["seite"] < 0.0 else ".L", -0.02], [".L" if h["seite"] < 0.0 else ".R", 0.40]]:
		var rand: Vector3 = _mitte + _o * hand[1] + _u * h["seite"] * (BREITE * 0.5 + 0.045) - _n * 0.012
		_greifen(k, hand[0], raum * rand, raum.basis * _o, raum.basis * (_u * -h["seite"]))
	if zeit > FLUCHT:
		_fliehen(h, zeit)


## Aus dem Halten in den Laufschritt: fort vom Feuer, jeder zu seiner Seite.
func _fliehen(h: Dictionary, zeit: float) -> void:
	var k: Skeleton3D = h["knochen"]
	var vorher: Array[Quaternion] = []
	for i in k.get_bone_count():
		vorher.append(k.get_bone_pose_rotation(i))
	var hueft: Vector3 = k.get_bone_pose_position(k.find_bone("hips"))
	var t: float = zeit - FLUCHT - (0.0 if h["seite"] > 0.0 else 0.09)
	var u: float = clampf(t / 0.55, 0.0, 1.0)
	var weg: Vector2 = Vector2(4.0 * 0.55 * 0.5 * u * u + 4.0 * maxf(t - 0.55, 0.0), 4.0 * u)
	load("res://tools/trailer/kolonne.gd").laufschritt(h, weg, zeit, false)
	var los: float = smoothstep(0.0, 0.32, t)
	for i in vorher.size():
		k.set_bone_pose_rotation(i, vorher[i].slerp(k.get_bone_pose_rotation(i), los))
	k.set_bone_pose_position(k.find_bone("hips"), hueft.lerp(k.get_bone_pose_position(k.find_bone("hips")), los))
	var stand: Transform3D = h["stand"]
	var wohin: Vector3 = (_u * h["seite"] * 0.8 + Vector3(0, 0, 1)).normalized()
	var gier: float = lerp_angle(stand.basis.get_euler().y, atan2(wohin.x, wohin.z), smoothstep(0.0, 0.40, t))
	h["figur"].transform = Transform3D(Basis(Vector3.UP, gier), stand.origin + wohin * weg.x)


## Arm mit zwei Gliedern: die Faust schliesst sich um die Kante bei `ziel`.
func _greifen(k: Skeleton3D, seite: String, ziel: Vector3, kante: Vector3, hinein: Vector3) -> void:
	var so: int = k.find_bone("upper_arm" + seite)
	var ue: int = k.find_bone("forearm" + seite)
	var ha: int = k.find_bone("hand" + seite)
	var s: Vector3 = k.get_bone_global_pose(so).origin
	var l1: float = k.get_bone_rest(ue).origin.length()
	var l2: float = k.get_bone_rest(ha).origin.length()
	var hand: Vector3 = (hinein + Vector3.DOWN * 0.25).normalized()
	var gelenk: Vector3 = ziel - hand * 0.075
	var weg: Vector3 = gelenk - s
	var d: float = minf(weg.length(), (l1 + l2) * 0.995)
	var r: Vector3 = weg.normalized()
	var a: float = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var aussen: float = 1.0 if seite == ".L" else -1.0
	var pol: Vector3 = Vector3(aussen * 0.55, -0.8, -0.25)
	pol = (pol - r * pol.dot(r)).normalized()
	var ellbogen: Vector3 = s + r * a + pol * sqrt(maxf(l1 * l1 - a * a, 0.0))
	_richten(k, "upper_arm" + seite, ellbogen - s)
	_richten(k, "forearm" + seite, gelenk - k.get_bone_global_pose(ue).origin)
	_richten(k, "hand" + seite, hand)
	_daneben = maxf(_daneben, (gelenk - k.get_bone_global_pose(ha).origin).length())


func _drehen(k: Skeleton3D, name: String, gier: float, nick: float, neig: float) -> void:
	var i: int = k.find_bone(name)
	k.set_bone_pose_rotation(i, k.get_bone_pose_rotation(i) * Quaternion(Vector3.UP, gier) * Quaternion(Vector3.RIGHT, nick) * Quaternion(Vector3.BACK, neig))


func _richten(k: Skeleton3D, name: String, ziel: Vector3) -> void:
	var i: int = k.find_bone(name)
	var jetzt: Quaternion = k.get_bone_global_pose(i).basis.get_rotation_quaternion()
	var weg: Quaternion = Quaternion((jetzt * Vector3.UP).normalized(), ziel.normalized())
	var eltern: Quaternion = k.get_bone_global_pose(k.get_bone_parent(i)).basis.get_rotation_quaternion()
	k.set_bone_pose_rotation(i, eltern.inverse() * weg * jetzt)
