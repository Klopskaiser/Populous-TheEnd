extends RefCounted

## Trailer Nr. 7: Feuerkrieger ueben am Wassersaum an Strohpuppen, weit draussen liegt das Floss mit der Panzerattrappe (strand_floss.gd).
## Haltung der Werfer: Grundstellung aus den Clips stand und throw (feuerkrieger.glb), darueber eine weiter ausgeholte Wurfbewegung mit festen
## Fuessen; der Ball loest sich im Bild der groessten Streckung zwischen den Handballen. Alles haengt nur an der Bildzeit: jeder Feuerballen
## weiss, wo Hand oder Ball bei seiner Geburt waren, darum ist jedes Bild fuer sich berechenbar.

const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const Kolonne: GDScript = preload("res://tools/trailer/kolonne.gd")
const Leute: GDScript = preload("res://tools/trailer/leute.gd")
const Zeit: GDScript = preload("res://tools/trailer/strand_zeit.gd")
const Floss: GDScript = preload("res://tools/trailer/strand_floss.gd")
## Stammesfarbe der Lamia
const STAMM: Color = Color(0.16, 0.56, 0.20)
## Seewind (m/s): vom Meer aufs Land und von der Kamera weg
const WIND: Vector3 = Vector3(0.75, 0.0, -0.50)
## x, z, Groesse, Breite, Hautton, Haarton. Die Reihe laeuft leicht schraeg, sonst staenden sie im Bild hintereinander.
const KRIEGER: Array = [
	[1.75, -5.6, 1.00, 1.03, 0, 1], [1.45, -7.0, 0.96, 0.97, 3, 1], [1.30, -8.3, 1.04, 1.02, 1, 0], [1.10, -9.6, 0.98, 1.07, 5, 1],
	[0.98, -11.0, 1.01, 0.96, 0, 3], [0.82, -12.3, 0.95, 1.00, 3, 4], [0.70, -13.7, 1.03, 1.05, 1, 0], [0.55, -15.0, 0.99, 0.98, 5, 1],
]
## x, z, Kopf (0 Eimer, 1 Blechhut, 2 Hoerner), gelbes Tuch, Drehung, Hoehe
const PUPPEN: Array = [
	[-11.5, -6.5, 2, true, 1.05, 1.04], [-5.8, -10.4, 0, true, 1.20, 1.00], [-6.0, -13.3, 1, false, 0.95, 0.97], [-6.8, -11.9, 2, true, 1.10, 1.05],
	[-8.3, -14.4, 0, true, 1.0, 0.98], [-6.6, -14.6, 1, true, 1.25, 1.02], [-7.7, -17.2, 2, false, 0.9, 1.0],
]
## Krieger, Bildzeit des Loslassens, Puppe (-1 = daneben), Treffpunkt im Wasser beim Fehlwurf. Je Krieger mindestens 1,7 s Abstand.
## Zuerst die Salve als Welle vom Nahen zum Fernen auf das Zeichen der Lamia, danach uebt jeder fuer sich weiter.
const WUERFE: Array = [
	[0, 3.10, 0], [1, 3.38, 1], [2, 3.50, 2], [3, 3.68, 3], [4, 3.82, -1, Vector2(-5.6, -12.6)], [5, 4.00, 5], [6, 4.20, 4],
	[2, 5.42, 3], [0, 5.50, 1], [7, 5.55, 6], [4, 5.72, 4], [1, 6.08, -1, Vector2(-7.9, -8.2)], [3, 6.42, 2], [6, 6.80, 5], [0, 7.25, 0], [5, 7.45, 6], [7, 7.90, 4],
	[2, 8.25, 1], [1, 8.70, 2], [4, 9.05, -1, Vector2(-6.4, -14.8)], [0, 9.45, 1], [3, 9.75, 3], [6, 10.20, 5], [2, 10.70, 0], [5, 11.05, 4], [1, 11.40, 1], [7, 11.90, 6],
]
## Wurfhoehe (m) der ersten Salve: sie fliegt ueber ihren Scheitel, der fehlgehende Wurf darunter
const BOGEN: Array[float] = [1.40, 2.10, 2.20, 2.05, 0.77, 2.20, 2.40]
## Feuerballen, die hoechstens gleichzeitig leben
const VIEL: Dictionary = {"flamme": 1500, "rauch": 420, "funke": 900, "schein": 40}
const BALL: float = 0.17
## Sturm: Tempo des Sogs zur Wasserhose hin (m/s), ab wann der Rauch duenner wird, der Regen (s)
const SOG: float = 5.0
const DUENN: float = 10.45
const REGEN: float = 17.25
## Wer den Arm vors Gesicht haelt und wer einen Schritt zurueckweicht
const GEBLENDET: Array[int] = [0, 5]
const WEICHT: int = 2

var _szene: SceneTree = null
var _floss: RefCounted = null
var _leute: Array[Dictionary] = []
var _puppen: Array[Dictionary] = []
var _wuerfe: Array[Dictionary] = []
var _netz: Dictionary = {}
var _sammel: Dictionary = {}
var _stoffe: Dictionary = {}
var _lichter: Array[OmniLight3D] = []
var _licht_nr: int = 0
var _kamera: Vector3 = Vector3.ZERO
## Sturm im Bild: Staerke (bleibt nach dem Hoehepunkt stehen), Sogrichtung und Weg des Sogs je Puppe, 1/4 s weiter zurueck je Eintrag
var _boe: float = 0.0
var _hin: Array[Vector3] = []
var _wege: Array[PackedVector3Array] = []


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	_floss = Floss.new()
	_floss.aufstellen(szene)
	_krieger()
	_strohpuppen()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2, 2)
	var streif: PlaneMesh = PlaneMesh.new()
	streif.size = Vector2(2, 1)
	streif.center_offset = Vector3(0, 0, 0.5)
	var rang: float = 10.0
	for art in ["schein", "rauch", "flamme", "funke"]:
		var m: MultiMesh = MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = true
		m.mesh = streif if art == "schein" else quad
		m.instance_count = VIEL[art]
		var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
		inst.multimesh = m
		inst.material_override = szene._stoff("strand_" + art)
		_stoffe[art] = inst.material_override
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.custom_aabb = AABB(Vector3(-18, -2, -26), Vector3(28, 16, 26))
		inst.sorting_offset = rang
		rang += 10.0
		szene._buehne.add_child(inst)
		_netz[art] = m
	for i in 20:
		var l: OmniLight3D = OmniLight3D.new()
		l.light_color = Color(1.0, 0.50, 0.15)
		l.omni_attenuation = 1.2
		l.light_specular = 0.6
		szene._buehne.add_child(l)
		_lichter.append(l)


## Bahnen der Wuerfe. Erst wenn die Figuren im Baum haengen: vorher rechnet das Skelett die Lage der Knochen nicht nach.
func _planen() -> void:
	for w in WUERFE:
		var ab: Vector3 = _mitte(w[0], w[1])
		var ziel: Vector3
		if w[2] >= 0:
			var p: Array = PUPPEN[w[2]]
			ziel = Vector3(p[0], 1.28 * p[5], p[1]) + Vector3(sin(p[4]), 0, cos(p[4])) * 0.22
		else:
			ziel = Vector3(w[3].x, 0.0, w[3].y)
		var weit: float = Vector2(ab.x - ziel.x, ab.z - ziel.z).length()
		_wuerfe.append({"krieger": w[0], "ab": w[1], "von": ab, "nach": ziel, "puppe": w[2], "dauer": clampf(weit / 12.6, 0.60, 0.82), "bogen": BOGEN[_wuerfe.size()] if _wuerfe.size() < BOGEN.size() else 0.45 + 0.05 * weit})
	for w in _wuerfe:
		if w["puppe"] >= 0:
			_puppen[w["puppe"]]["treffer"].append(w["ab"] + w["dauer"])
	for p in _puppen:
		p["treffer"].sort()


static func _zufall(i: int, k: float) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)


# --- Sturm ----------------------------------------------------------------------------------------

## Richtung von `ort` zur Wasserhose; was davon im Bild quer liegt, zaehlt mehr, sonst zeigte manche Flamme nur in die Tiefe.
func _zur_hose(ort: Vector3, t: float) -> Vector3:
	var rechts: Vector3 = _rechts(t)
	var hin: Vector3 = _hin_zu(ort, t)
	return (hin.normalized() * 0.6 + rechts * clampf(_quer(ort, t) * 5.0, -1.0, 1.0) * 0.9).normalized()


static func _hin_zu(ort: Vector3, t: float) -> Vector3:
	var hose: Vector2 = Zeit.hose_ort(t)
	return Vector3(hose.x - ort.x, 0.0, hose.y - ort.z)


func _vorn(t: float) -> Vector3:
	return (((_szene._bahn(t, 2) as Vector3) - (_szene._bahn(t, 1) as Vector3)) * Vector3(1, 0, 1)).normalized()


func _rechts(t: float) -> Vector3:
	return _vorn(t).cross(Vector3.UP)


## So weit steht die Hose im Bild rechts (+) oder links (-) von `ort`
func _quer(ort: Vector3, t: float) -> float:
	var vorn: Vector3 = _vorn(t)
	var rechts: Vector3 = _rechts(t)
	var a: Vector3 = ort - (_szene._bahn(t, 1) as Vector3)
	var b: Vector3 = a + _hin_zu(ort, t)
	return b.dot(rechts) / maxf(b.dot(vorn), 1.0) - a.dot(rechts) / maxf(a.dot(vorn), 1.0)


## Wie weit der Sog in den letzten Sekunden getragen hat, aufsummiert je Puppe. Vor dem Sturm leer.
func _sog_messen(zeit: float) -> void:
	_boe = Zeit.wind(minf(zeit, 17.0))
	_hin.clear()
	_wege.clear()
	for p in _puppen:
		_hin.append(_zur_hose(p["ort"], zeit))
		var weg: PackedVector3Array = PackedVector3Array([Vector3.ZERO])
		if _boe > 0.0:
			for k in 24:
				var t: float = zeit - (k + 0.5) * 0.25
				var stark: float = Zeit.wind(t) * (0.80 + 0.20 * sin(t * 3.1 + p["eigen"]))
				weg.append(weg[-1] + (_zur_hose(p["ort"], t) * SOG * 0.25 * stark if stark > 0.0 else Vector3.ZERO))
		_wege.append(weg)


## Weg des Sogs bei Puppe `nr` fuer etwas, das `s` Sekunden alt ist
func _sog(nr: int, s: float) -> Vector3:
	var weg: PackedVector3Array = _wege[nr]
	if weg.size() < 2:
		return Vector3.ZERO
	var x: float = clampf(s * 4.0, 0.0, weg.size() - 1.001)
	return weg[int(x)].lerp(weg[int(x) + 1], x - int(x))


# --- Feuerkrieger ---------------------------------------------------------------------------------

func _krieger() -> void:
	var nah: Node3D = Figuren.laden("nah/feuerkrieger.glb")
	Figuren.hose(nah)
	# von der Seite sieht man vom Schurz fast nichts: die Hose traegt darum auch das Gruen des Stamms
	for f in nah.find_child("Hose", true, false).mesh.get_surface_count():
		nah.find_child("Hose", true, false).mesh.surface_get_material(f).albedo_color = STAMM.darkened(0.30)
	var fern: Node3D = Kolonne.new()._leicht(nah)
	Figuren.stufen(nah)
	for i in KRIEGER.size():
		var d: Array = KRIEGER[i]
		var figur: Node3D = (nah if i < 2 else fern).duplicate()
		_szene._buehne.add_child(figur)
		var hin: Vector2 = Vector2(-8.0, d[1] - 1.6 - 0.15 * i) - Vector2(d[0], d[1])
		figur.transform = Transform3D(Basis(Vector3.UP, atan2(hin.x, hin.y)).scaled_local(Vector3(d[2] * d[3], d[2], d[2] * d[3])), Vector3(d[0], _szene._boden(d[0], d[1]) - 0.012, d[1]))
		for mi: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
			mi.extra_cull_margin = 1.0
			for f in mi.mesh.get_surface_count():
				var mat: BaseMaterial3D = mi.mesh.surface_get_material(f) as BaseMaterial3D
				if mat == null or not (mat.resource_name in ["nah_haut", "nah_haar", "nah_stamm"]):
					continue
				var eigen: BaseMaterial3D = mat.duplicate()
				var ton: Color = Leute.HAUT[d[4]] if mat.resource_name == "nah_haut" else Leute.HAAR[d[5]]
				eigen.albedo_color = STAMM if mat.resource_name == "nah_stamm" else Color(mat.albedo_color.r * ton.r, mat.albedo_color.g * ton.g, mat.albedo_color.b * ton.b)
				mi.set_surface_override_material(f, eigen)
		var k: Skeleton3D = Figuren.skelett(figur)
		var s: AnimationPlayer = Figuren.spieler(figur)
		var m: Dictionary = {"figur": figur, "raum": figur.transform, "knochen": k, "eigen": 1.7 + i * 2.39, "steht": _haltung(k, s, "stand", 0.0), "stoss": _haltung(k, s, "throw", 0.0), "haende": {}}
		k.reset_bone_poses()
		s.stop()
		s.active = false
		var g: Callable = func(n: String) -> Vector3: return k.get_bone_global_rest(k.find_bone(n)).origin
		m["arm"] = [g.call("upper_arm.L").distance_to(g.call("forearm.L")), g.call("forearm.L").distance_to(g.call("hand.L"))]
		m["bein"] = [g.call("thigh.L").distance_to(g.call("shin.L")), g.call("shin.L").distance_to(g.call("foot.L"))]
		_leute.append(m)
	nah.free()
	fern.free()


## Drehung aller Knochen und Ort der Huefte in einem Clip
static func _haltung(k: Skeleton3D, s: AnimationPlayer, clip: String, zeit: float) -> Dictionary:
	k.reset_bone_poses()
	s.play(clip)
	s.seek(zeit, true)
	s.pause()
	var q: Array[Quaternion] = []
	for b in k.get_bone_count():
		q.append(k.get_bone_pose_rotation(b))
	var h: int = k.find_bone("hips")
	return {"dreh": q, "huefte": k.get_bone_pose_position(h), "fuss": k.get_bone_global_pose(k.find_bone("foot.L")), "hand": k.get_bone_global_pose(k.find_bone("hand.L")).origin}


## Wie weit er zur Zeit t ist: x sammelt Feuer zwischen den Haenden, y holt aus, z stoesst, w Groesse des Balls in den Haenden
static func _wurf(nr: int, t: float) -> Vector4:
	var aus: Vector4 = Vector4.ZERO
	for w in WUERFE:
		if w[0] != nr:
			continue
		var d: float = t - w[1]
		if d > -1.6 and d <= 0.0:
			aus.x = maxf(aus.x, smoothstep(-1.30, -0.85, d))
			aus.y = maxf(aus.y, smoothstep(-0.70, -0.32, d) * (1.0 - smoothstep(-0.17, -0.03, d)))
			aus.z = maxf(aus.z, pow(clampf((d + 0.16) / 0.16, 0.0, 1.0), 1.6))
			aus.w = maxf(aus.w, smoothstep(-1.05, -0.30, d))
		elif d > 0.0 and d < 1.2:
			aus.x = maxf(aus.x, 1.0 - smoothstep(0.30, 0.95, d))
			aus.z = maxf(aus.z, 1.0 - smoothstep(0.14, 0.75, d))
	return aus


## Wie weit Krieger `nr` nach seinem letzten Wurf ist: x stemmt sich gegen den Sog, y sieht zur Wasserhose, z jubelt, w ist zurueckgewichen
static func _sturmhaltung(nr: int, t: float) -> Vector4:
	if t < 10.9:
		return Vector4.ZERO
	var ab: float = 11.25 + 0.07 * nr
	for w in WUERFE:
		if w[0] == nr:
			ab = maxf(ab, w[1] + 0.65)
	var da: float = smoothstep(ab, ab + 0.7, t)
	var jubel: float = 18.15 + 0.13 * ((nr * 3) % 5)
	return Vector4(da * (1.0 - smoothstep(17.5, 18.2, t)), da, smoothstep(jubel, jubel + 0.40, t), smoothstep(ab + 0.45, ab + 1.05, t) if nr == WEICHT else 0.0)


## Stellt das Skelett: Huefte und Rumpf holen aus und stossen, die Haende fuehren den Ball, die Fuesse bleiben stehen.
func _stellung(m: Dictionary, nr: int, t: float) -> void:
	var k: Skeleton3D = m["knochen"]
	var z: Vector4 = _wurf(nr, t)
	var e: float = m["eigen"]
	var ruhig: float = 1.0 - maxf(z.x, z.z)
	var beide: float = maxf(z.x, maxf(z.y, z.z))
	var sturm: Vector4 = _sturmhaltung(nr, t)
	var ruck: float = sturm.x * (0.6 * sin(t * 3.7 + e) + 0.4 * sin(t * 8.3 + e * 2.0))
	var huepf: float = sturm.z * absf(sin(t * 6.2 + e))
	var hinten: float = -0.46 * sturm.w
	for b in k.get_bone_count():
		k.set_bone_pose_rotation(b, m["steht"]["dreh"][b].slerp(m["stoss"]["dreh"][b], beide))
	# Rumpf
	var h: int = k.find_bone("hips")
	var wiegt: float = sin(t * (1.1 + 0.13 * (nr % 3)) + e)
	k.set_bone_pose_position(h, m["steht"]["huefte"] + Vector3(0.022 * wiegt * ruhig - 0.03 * z.y, -0.055 - 0.035 * z.x - 0.035 * z.y - 0.045 * z.z + 0.006 * sin(t * 2.1 + e), 0.02 - 0.13 * z.y + 0.17 * z.z)
		+ Vector3(0.0, -0.075 * sturm.x + 0.045 * huepf, -0.10 * sturm.x + 0.025 * ruck + hinten))
	k.set_bone_pose_rotation(h, k.get_bone_rest(h).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.10 * z.z - 0.04 * z.y, -0.42 * z.y + 0.16 * z.z, 0.030 * wiegt * ruhig)))
	var atmet: float = 0.020 * sin(t * 1.9 + e)
	Kolonne._drehen(k, "spine", -0.26 * z.y + 0.06 * z.z, atmet - 0.12 * z.y + 0.10 * z.z)
	Kolonne._drehen(k, "chest", -0.26 * z.y + 0.04 * z.z, atmet - 0.10 * z.y + 0.02 * z.z)
	var blick: float = ruhig * (0.35 * sin(t * 0.52 + e * 1.7) + 0.12 * sin(t * 1.3 + e))
	Kolonne._drehen(k, "neck", 0.38 * z.y - 0.08 * z.z + blick * 0.4, 0.02)
	Kolonne._drehen(k, "head", 0.46 * z.y - 0.10 * z.z + blick * 0.6, 0.12 * z.y - 0.05 * z.z + 0.05 * sin(t * 0.8 + e * 2.0) * ruhig)
	if sturm.y > 0.0:
		# Kopf und Brust zur Wasserhose, Rumpf gegen den Sog zurueckgelehnt
		var hose: Vector2 = Zeit.hose_ort(t)
		var hin: Vector3 = m["raum"].affine_inverse() * Vector3(hose.x, 5.0, hose.y)
		var gier: float = clampf(atan2(hin.x, hin.z) + 0.12 * sin(e * 5.0), -1.4, 1.4) * sturm.y
		Kolonne._drehen(k, "spine", gier * 0.10, -0.13 * sturm.x + 0.05 * ruck - 0.05 * sturm.z)
		Kolonne._drehen(k, "chest", gier * 0.18, -0.06 * sturm.x + 0.04 * ruck - 0.06 * sturm.z)
		Kolonne._drehen(k, "neck", gier * 0.32, 0.10 * sturm.x - 0.05 * sturm.z)
		Kolonne._drehen(k, "head", gier * 0.36, 0.04 * sturm.x - 0.10 * sturm.z)
	# Beine: Knoechel fest am Boden, links vorn
	for s in [1.0, -1.0]:
		var seite: String = ".L" if s > 0.0 else ".R"
		var fuss: Transform3D = m["steht"]["fuss"]
		var knoechel: Vector3 = Vector3(s * 0.135, fuss.origin.y, 0.21 if s > 0.0 else -0.19)
		var huefte: Vector3 = k.get_bone_global_pose(k.find_bone("thigh" + seite)).origin
		var hoch: float = 0.0
		if s < 0.0:       # im Stoss hebt sich die hintere Ferse
			hoch = z.z * 0.05
		if sturm.y > 0.0:
			# breiter Stand; beim Schritt zurueck geht erst der hintere, dann der vordere Fuss
			knoechel.z += s * 0.09 * sturm.x
			knoechel.x += s * 0.03 * sturm.x
			var u: float = smoothstep(0.45, 1.0, sturm.w) if s > 0.0 else smoothstep(0.0, 0.55, sturm.w)
			knoechel += Vector3(0.0, 0.10 * sin(PI * u), -0.46 * u)
			knoechel.y += maxf(huepf - 0.80, 0.0) * 0.12
		knoechel += Vector3(0, hoch, hoch * 0.6)
		var knie: Vector3 = Kolonne._gelenk(huefte, knoechel, m["bein"][0], m["bein"][1], Vector3(s * 0.22, 0.0, 1.0))
		Kolonne._richten(k, "thigh" + seite, knie - huefte)
		Kolonne._richten(k, "shin" + seite, knoechel - k.get_bone_global_pose(k.find_bone("shin" + seite)).origin)
		var i: int = k.find_bone("foot" + seite)
		var soll: Quaternion = fuss.basis.get_rotation_quaternion()
		if s < 0.0:
			soll = Quaternion(Vector3.UP, -0.55) * Quaternion(Vector3.RIGHT, hoch * 6.0) * Quaternion(soll.x, -soll.y, -soll.z, soll.w)
		k.set_bone_pose_rotation(i, k.get_bone_global_pose(k.get_bone_parent(i)).basis.get_rotation_quaternion().inverse() * soll)
	# Arme: im Stand haengen sie, das Feuer weg vom Schenkel; sonst fuehren beide Haende den Ball
	var ziel: Vector3 = Vector3(0.0, 1.05, 0.44).lerp(Vector3(-0.42, 1.10, -0.04), z.y).lerp(Vector3(0.0, 1.36, 1.05), z.z)
	var auf: float = 0.075 + 0.035 * z.w * (1.0 - z.z) + 0.04 * z.z
	for s in [1.0, -1.0]:
		var seite: String = ".L" if s > 0.0 else ".R"
		var schulter: Vector3 = k.get_bone_global_pose(k.find_bone("upper_arm" + seite)).origin
		var haengt: Vector3 = m["steht"]["hand"] * Vector3(s, 1, 1) + Vector3(s * 0.05, 0.05 + 0.02 * sin(t * 1.4 + e + s), 0.10 + 0.03 * sin(t * 0.9 + e * 2.0 + s))
		var hand: Vector3 = haengt.lerp(ziel + Vector3(s * auf, 0, 0), beide)
		var pol: Vector3 = Vector3(s * 0.8, -1.0, -0.35)
		if sturm.y > 0.0:
			# im Sog spreizen sich die Arme zum Halten, einer hebt den Unterarm vors Gesicht, danach Jubel
			hand = hand.lerp(haengt + Vector3(s * 0.16, 0.10 + 0.03 * ruck, 0.02 + 0.05 * ruck + hinten), sturm.x)
			if nr in GEBLENDET and s < 0.0:
				hand = hand.lerp(Vector3(0.10, 1.56 + 0.02 * ruck, 0.14), sturm.x)
				pol = pol.lerp(Vector3(-1.0, 0.1, 0.5), sturm.x)
			var einer: float = 0.25 if nr % 3 == 1 and s > 0.0 else 1.0
			hand = hand.lerp(Vector3(s * (0.30 + 0.05 * sin(e)), 1.93 + 0.09 * sin(t * 12.4 + 2.0 * e), 0.14), sturm.z * einer)
			pol = pol.lerp(Vector3(s, -0.2, -0.3), sturm.z * einer)
		var elle: Vector3 = Kolonne._gelenk(schulter, hand, m["arm"][0], m["arm"][1], pol)
		Kolonne._richten(k, "upper_arm" + seite, elle - schulter)
		Kolonne._richten(k, "forearm" + seite, hand - k.get_bone_global_pose(k.find_bone("forearm" + seite)).origin)
	# Schurz im Seewind
	Kolonne._drehen(k, "flap_front", 0.0, 0.10 * sin(t * 4.3 + e) + 0.06 * sin(t * 7.1 + e * 2.0) + 0.05)
	Kolonne._drehen(k, "flap_back", 0.0, 0.10 * sin(t * 4.0 + e * 1.4) + 0.05 * sin(t * 6.7 + e) - 0.12)
	if sturm.x > 0.0:
		Kolonne._drehen(k, "flap_front", 0.0, sturm.x * (-0.75 + 0.25 * sin(t * 13.0 + e)))
		Kolonne._drehen(k, "flap_back", 0.0, sturm.x * (0.10 * sin(t * 11.0 + e)))


## Orte der beiden Handballen (Welt) zur Zeit t, in Stufen von 1/48 s gemerkt
func _haende(nr: int, t: float) -> Array:
	var x: float = t * 48.0
	var i: int = floori(x)
	var merk: Dictionary = _leute[nr]["haende"]
	for j in [i, i + 1]:
		if not merk.has(j):
			var m: Dictionary = _leute[nr]
			_stellung(m, nr, j / 48.0)
			var k: Skeleton3D = m["knochen"]
			var paar: Array[Vector3] = []
			for seite in [".L", ".R"]:
				var b: Transform3D = k.get_bone_global_pose(k.find_bone("hand" + seite))
				paar.append(m["raum"] * (b.origin + b.basis.y.normalized() * 0.085))
			merk[j] = paar
	return [merk[i][0].lerp(merk[i + 1][0], x - i), merk[i][1].lerp(merk[i + 1][1], x - i)]


func _mitte(nr: int, t: float) -> Vector3:
	var h: Array = _haende(nr, t)
	return (h[0] + h[1]) * 0.5 + _leute[nr]["raum"].basis.z.normalized() * 0.07


# --- Strohpuppen ----------------------------------------------------------------------------------

func _strohpuppen() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4711
	var holz: StandardMaterial3D = Floss.holz()
	for i in PUPPEN.size():
		var d: Array = PUPPEN[i]
		var netze: Dictionary = Floss.puppe(rng, d[2], d[3])
		var knoten: Node3D = Node3D.new()
		_szene._buehne.add_child(knoten)
		knoten.transform = Transform3D(Basis(Vector3.UP, d[4]) * Basis(Vector3.BACK, rng.randf_range(-0.05, 0.05)) * Basis(Vector3.RIGHT, rng.randf_range(-0.03, 0.05)) * Basis().scaled(Vector3.ONE * d[5]), Vector3(d[0], 0, d[1]))
		var p: Dictionary = {"knoten": knoten, "ort": knoten.position, "treffer": [], "eigen": i * 4.3, "gross": d[5]}
		p["stroh"] = _szene._stoff("strand_stroh", {"eigen": i * 4.3})
		var holzig: StandardMaterial3D = holz.duplicate()
		p["holz"] = holzig
		for t in [["stroh", p["stroh"]], ["holz", holzig]]:
			var inst: MeshInstance3D = MeshInstance3D.new()
			inst.mesh = netze[t[0]]
			inst.material_override = t[1]
			knoten.add_child(inst)
		if netze["tuch"] != null:
			p["tuch"] = _szene._stoff("strand_tuch", {"eigen": i * 2.7, "schlag": 0.075, "weht": knoten.basis.inverse() * WIND.normalized() * 0.4})
			var inst: MeshInstance3D = MeshInstance3D.new()
			inst.mesh = netze["tuch"]
			inst.material_override = p["tuch"]
			inst.extra_cull_margin = 0.5
			knoten.add_child(inst)
		_puppen.append(p)


## Wie stark eine Puppe zur Zeit t brennt: schlaegt in 0,2 s auf, brennt hell, faellt dann zusammen; jeder weitere Treffer facht sie an.
## Wie hoch die Flammen schlagen: der Sturm drueckt sie nieder. Sonst staende im dunklen Bild das hellste Feuer genau hinter ihrer Hand
func _feuer(p: Dictionary, t: float) -> float:
	return _brennt(p, t) * lerpf(1.0, 0.35, smoothstep(12.6, 13.6, t))


func _brennt(p: Dictionary, t: float) -> float:
	if p["treffer"].is_empty() or t < p["treffer"][0]:
		return 0.0
	var seit: float = t - p["treffer"][0]
	var b: float = smoothstep(0.0, 0.20, seit) * lerpf(1.0, 0.42, smoothstep(4.5, 11.0, seit)) * lerpf(1.0, 0.45, smoothstep(12.0, 20.0, seit))
	for h: float in p["treffer"]:
		if t > h:
			b += 0.55 * smoothstep(0.0, 0.10, t - h) * exp(-(t - h) * 2.2)
	# der Regen loescht sie, eine nach der anderen
	var aus: float = REGEN + 0.018 * p["eigen"]
	return b * (1.0 - smoothstep(aus, aus + 0.75, t)) if t > REGEN else b


# --- Sammeln und Schreiben der Ballen -------------------------------------------------------------

func _dazu(art: String, ort: Vector3, x: Vector3, g: float, eigen: Color, farbe: Color) -> void:
	_sammel[art].append([ort.distance_squared_to(_kamera), ort, x, g, eigen, farbe])


func _flamme(ort: Vector3, zug: Vector3, g: float, alt: float, nr: int, streck: float, heiss: float = 1.0, deckt: float = 1.0) -> void:
	if ort.y < 0.02:        # im Wasser erlischt es
		return
	_dazu("flamme", ort, zug.normalized(), g, Color(alt, _zufall(nr, 5.0), streck, (_zufall(nr, 6.0) - 0.5) * 1.6), Color(heiss, deckt, 0, 1))


func _rauch(ort: Vector3, g: float, kraft: float, nr: int, dreh: float, glut: float, ton: Color) -> void:
	_dazu("rauch", ort, Vector3.RIGHT, g, Color(kraft, _zufall(nr, 5.0), dreh, glut), ton)


## Strich: `lang` samt Richtung (m), d = halbe Dicke
func _strich(ort: Vector3, lang: Vector3, d: float, farbe: Color) -> void:
	_dazu("funke", ort, lang, d, Color(0, 0, 0, 0), farbe)


## Weicher Lichthof um ein Feuer
func _hof(ort: Vector3, g: float, hell: float) -> void:
	_dazu("funke", ort, Vector3.ZERO, g, Color(1, 0, 0, 0), Color(0.80 * hell, 0.30 * hell, 0.05 * hell, 0.42 * hell))


## Widerschein auf dem Wasser fuer ein Feuer bei `ort`
func _widerschein(ort: Vector3, breit: float, kraft: float, eigen: float, zeit: float) -> void:
	if ort.x > -0.3:
		return
	var hin: Vector3 = (_kamera - ort) * Vector3(1, 0, 1)
	var weit: float = hin.length()
	hin /= weit
	# der Spiegelpunkt liegt um so naeher am Feuer, je flacher es ueber dem Wasser steht
	var spiegel: float = weit * ort.y / (ort.y + maxf(_kamera.y, 0.2))
	var lang: float = minf(maxf(spiegel * 1.7, 1.5), weit * 0.96)
	var ab: Vector3 = ort + hin * minf(spiegel * 0.15, 1.0)
	_sammel["schein"].append([0.0, Vector3(ab.x, _szene._wasser(ab.x, ab.z, zeit) + 0.02, ab.z), hin * lang, breit, Color(kraft, eigen, 0, 0), Color.WHITE])


func _licht(ort: Vector3, weit: float, staerke: float) -> void:
	if _licht_nr >= _lichter.size() or staerke < 0.02:
		return
	var l: OmniLight3D = _lichter[_licht_nr]
	_licht_nr += 1
	l.visible = true
	l.position = ort
	l.omni_range = weit
	l.light_energy = staerke


func _schreiben() -> void:
	for art in _netz:
		var m: MultiMesh = _netz[art]
		var liste: Array = _sammel[art]
		if liste.size() > m.instance_count:
			push_warning("Zu viele Ballen: %s %d" % [art, liste.size()])
			liste.resize(m.instance_count)
		liste.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		m.visible_instance_count = liste.size()
		for i in liste.size():
			var b: Array = liste[i]
			var x: Vector3 = b[2]
			var lage: Basis
			if art == "schein":
				lage = Basis(Vector3.UP.cross(x).normalized() * b[3], Vector3.UP, x)
			else:
				var y: Vector3 = (x.cross(Vector3.UP) if absf(x.normalized().y) < 0.99 else Vector3.RIGHT).normalized()
				if x == Vector3.ZERO:
					y = Vector3.UP
				lage = Basis(x, y * b[3], x.normalized().cross(y) * b[3])
			m.set_instance_transform(i, Transform3D(lage, b[1]))
			m.set_instance_custom_data(i, b[4])
			m.set_instance_color(i, b[5])


# --- Bild -----------------------------------------------------------------------------------------

func stellen(zeit: float) -> void:
	if not _leute[0]["knochen"].is_inside_tree():
		return
	if _wuerfe.is_empty():
		_planen()
	_kamera = _szene._kamera.position
	for art in _netz:
		_sammel[art] = []
	_licht_nr = 0
	_sog_messen(zeit)
	var trueb: float = Zeit.dunkel(zeit)
	_stoffe["rauch"].set_shader_parameter("tag", 1.0 - 0.42 * trueb)
	_stoffe["rauch"].set_shader_parameter("riss", _boe)
	_stoffe["rauch"].set_shader_parameter("sonne", Vector3(0.34, 0.33, 0.34).lerp(Vector3(0.25, 0.30, 0.37), trueb))
	_stoffe["flamme"].set_shader_parameter("riss", _boe)
	_floss.stellen(zeit)
	for nr in _leute.size():
		_handfeuer(nr, zeit)
	for i in _wuerfe.size():
		_flug(_wuerfe[i], zeit, i)
	for i in _puppen.size():
		_brand(_puppen[i], i, zeit)
	for nr in _leute.size():
		_stellung(_leute[nr], nr, zeit)
	for i in range(_licht_nr, _lichter.size()):
		_lichter[i].visible = false
	_schreiben()


## Flammen an beiden Haenden und der Ball, der zwischen ihnen waechst
func _handfeuer(nr: int, zeit: float) -> void:
	const VIELE: int = 11
	var z: Vector4 = _wurf(nr, zeit)
	var sog: Vector3 = _zur_hose(_leute[nr]["raum"].origin, zeit) * _boe * (1.0 - smoothstep(17.2, 18.4, zeit))
	# der Regen drueckt das Feuer in den Haenden klein, im Jubel flammt es wieder auf
	var klein: float = (1.0 - 0.25 * sog.length()) * (1.0 - 0.75 * smoothstep(REGEN, REGEN + 0.6, zeit) + 0.80 * smoothstep(18.3, 18.9, zeit))
	for hand in 2:
		for i in VIELE:
			var lebt: float = 0.40 + 0.14 * _zufall(i + nr * 31 + hand * 977, 1.0)
			var takt: float = zeit / lebt + float(i) / VIELE
			var a: float = fposmod(takt, 1.0)
			var id: int = i + VIELE * (floori(takt) % 512) + nr * 7001 + hand * 3301
			var s: float = a * lebt
			var ab: Vector3 = _haende(nr, zeit - s)[hand]
			var streu: Vector3 = Vector3(_zufall(id, 2.0) - 0.5, (_zufall(id, 3.0) - 0.5) * 0.7, _zufall(id, 4.0) - 0.5) * 0.11
			var ort: Vector3 = ab + streu * (1.0 - 0.4 * a) + Vector3.UP * (0.42 * s + 1.1 * s * s) + WIND * 0.35 * s + sog * (0.9 * s + 2.4 * s * s)
			var g: float = (0.105 + 0.045 * _zufall(id, 7.0)) * (1.0 - 0.60 * a) * (0.95 + 0.20 * z.x)
			_flamme(ort, Vector3.UP + WIND * 0.25 + sog * 1.6, g * klein, a, id, 0.75 + 0.5 * sog.length())
		var mitte: Vector3 = _haende(nr, zeit)[hand]
		_hof(mitte + Vector3.UP * 0.06, 0.34, 0.42 * minf(klein, 1.0))
		for i in 3:
			var a: float = fposmod(zeit * 1.1 + i / 3.0 + nr * 0.17, 1.0)
			var id: int = i + 3 * floori(zeit * 1.1 + i / 3.0 + nr * 0.17) + nr * 811 + hand * 97
			var ab: Vector3 = _haende(nr, zeit - a / 1.1)[hand]
			var tanz: Vector3 = Vector3(sin(a * 7.0 + id) * 0.05, 0.10 + 0.75 * a, cos(a * 6.0 + id) * 0.05) + WIND * 0.4 * a + sog * 1.6 * a
			_strich(ab + tanz, Vector3(0, 0.016, 0), 0.006, Color(3.0, 0.9, 0.09, 0.8) * (1.0 - a * a))
	var h: Array = _haende(nr, zeit)
	var mitte: Vector3 = _mitte(nr, zeit)
	if z.w > 0.02:
		_ball(mitte, Vector3.UP, BALL * z.w, zeit, nr * 53, 0.35)
		_hof(mitte, 0.75 * z.w, 0.55 * z.w)
	var flackert: float = 0.85 + 0.15 * sin(zeit * 31.0 + nr * 2.0) * sin(zeit * 17.0 + nr)
	_licht((h[0] + h[1]) * 0.5 + Vector3(0, 0.12, 0) + _leute[nr]["raum"].basis.z * 0.15, 2.2, (0.5 + 0.9 * z.w) * flackert * klein)


## Kern eines Feuerballs: Ballen, die sich umeinander waelzen
func _ball(ort: Vector3, zug: Vector3, r: float, zeit: float, nr: int, streck: float) -> void:
	for i in 9:
		var w: float = zeit * (9.0 + 3.0 * _zufall(i, 1.0)) + i * 2.4 + nr
		var ab: Vector3 = Vector3(sin(w), cos(w * 0.83 + i), sin(w * 0.71 + i * 1.7)) * r * (0.45 if i < 6 else 0.10)
		_flamme(ort + ab, zug, r * (1.15 if i < 6 else 1.0), 0.10 if i >= 6 else 0.22, nr * 17 + i, streck, 1.0 if i < 6 else 1.6)


static func _bahn(w: Dictionary, s: float) -> Vector3:
	var u: float = s / w["dauer"]
	return w["von"].lerp(w["nach"], u) + Vector3.UP * w["bogen"] * 4.0 * u * (1.0 - u)


## Ein Wurf: Ball, Schweif, Funken und Rauch entlang der Bahn, danach der Einschlag
func _flug(w: Dictionary, zeit: float, nr: int) -> void:
	var s: float = zeit - w["ab"]
	var d: float = w["dauer"]
	if s < 0.0 or s > d + 3.0:
		return
	if s < d:
		var ort: Vector3 = _bahn(w, s)
		var zug: Vector3 = _bahn(w, s + 0.01) - _bahn(w, s - 0.01)
		_ball(ort, zug, BALL * 1.15, zeit, nr * 71, 0.9)
		_hof(ort, 1.15, 0.85)
		_widerschein(ort, 0.42, 0.62, nr * 1.7, zeit)
		_licht(ort, 4.5, 2.0)
	# Schweif
	const SCHRITT: float = 0.0085
	const LEBT: float = 0.24
	for k in range(maxi(0, ceili((s - LEBT) / SCHRITT)), floori(minf(s, d) / SCHRITT) + 1):
		var a: float = (s - k * SCHRITT) / LEBT
		var id: int = nr * 1301 + k
		var ab: Vector3 = _bahn(w, k * SCHRITT)
		var zug: Vector3 = _bahn(w, k * SCHRITT + 0.01) - _bahn(w, k * SCHRITT - 0.01)
		var raus: Vector3 = Vector3(_zufall(id, 1.0) - 0.5, _zufall(id, 2.0) - 0.5, _zufall(id, 3.0) - 0.5)
		var ort: Vector3 = ab + raus * (0.10 + 0.34 * a) + zug * 50.0 * 0.12 * a + Vector3.UP * 0.30 * a * a + WIND * 0.3 * a
		_flamme(ort, zug, BALL * (1.05 - 0.62 * a) * (0.75 + 0.5 * _zufall(id, 4.0)), 0.15 + 0.85 * a, id, 1.5, 1.0 - 0.25 * a)
	# Funken, die aus dem Schweif fallen
	for k in range(maxi(0, ceili((s - 0.75) / 0.022)), floori(minf(s, d) / 0.022) + 1):
		var a: float = s - k * 0.022
		var id: int = nr * 907 + k * 3
		var v: Vector3 = (_bahn(w, k * 0.022 + 0.01) - _bahn(w, k * 0.022 - 0.01)) * 50.0 * 0.22 + Vector3(_zufall(id, 1.0) - 0.5, _zufall(id, 2.0) - 0.2, _zufall(id, 3.0) - 0.5) * 2.2
		var fall: Vector3 = v + Vector3.DOWN * 4.0 * a
		var ort: Vector3 = _bahn(w, k * 0.022) + v * a + Vector3.DOWN * 2.0 * a * a
		if ort.y > 0.02:
			_strich(ort, fall * 0.018, 0.011, Color(3.2, 1.0, 0.10, 0.9) * (1.0 - smoothstep(0.35, 0.75, a)))
	for k in range(maxi(0, ceili((s - 1.5) / 0.045)), floori(minf(s, d) / 0.045) + 1):
		var a: float = (s - k * 0.045) / 1.5
		var id: int = nr * 503 + k
		_rauch(_bahn(w, k * 0.045) + WIND * a * 0.9 + Vector3.UP * (0.35 * a) + Vector3(0, 0.12 * sin(id * 2.0), 0), 0.12 + 0.42 * sqrt(a), 0.30 * smoothstep(0.08, 0.25, a) * pow(1.0 - a, 1.3), id, id * 1.3 + a, 0.0, Color(0.20, 0.18, 0.17))
	if s >= d:
		if w["puppe"] >= 0:
			_einschlag(w["nach"], s - d, nr)
		else:
			_platscht(w["nach"], s - d, nr, zeit)


## Der Ball zerplatzt an der Puppe
func _einschlag(ort: Vector3, s: float, nr: int) -> void:
	_licht(ort + Vector3(0.6, 0.3, 0.4), 6.5, 4.0 * exp(-s * 5.0) if s < 0.8 else 0.0)
	if s < 0.55:
		for i in 34:
			var id: int = nr * 401 + i
			var lebt: float = 0.26 + 0.28 * _zufall(id, 1.0)
			var a: float = s / lebt
			if a >= 1.0:
				continue
			var w: float = _zufall(id, 2.0) * TAU
			var y: float = _zufall(id, 3.0) * 1.7 - 0.6
			var raus: Vector3 = Vector3(cos(w) * 0.8 - 0.25, y, sin(w)).normalized()
			_flamme(ort + raus * (1.05 * (1.0 - exp(-3.2 * a)) * (0.5 + 0.7 * _zufall(id, 4.0))) + Vector3.UP * 0.5 * a * a, raus, 0.18 + 0.20 * a + 0.10 * _zufall(id, 5.0), 0.08 + 0.92 * a, id, 0.7, 1.25)
		_hof(ort, 2.0 + s * 2.0, 1.5 * pow(1.0 - s / 0.55, 2.0))
	if s < 1.0:
		for i in 26:
			var id: int = nr * 613 + i
			var v: Vector3 = Vector3(_zufall(id, 1.0) - 0.6, _zufall(id, 2.0) * 1.1, _zufall(id, 3.0) - 0.5) * 5.5
			var p: Vector3 = ort + v * (1.0 - exp(-2.0 * s)) / 2.0 + Vector3.DOWN * 2.2 * s * s
			if p.y > 0.02:
				_strich(p, (v * exp(-2.0 * s) + Vector3.DOWN * 4.4 * s) * 0.016, 0.013, Color(3.4, 1.1, 0.12, 0.9) * (1.0 - smoothstep(0.4, 1.0, s)))


## Fehlwurf: Wassersaeule, Tropfen, Dampf
func _platscht(ort: Vector3, s: float, nr: int, zeit: float) -> void:
	var spiegel: float = _szene._wasser(ort.x, ort.z, zeit)
	if s < 1.3:
		for i in 110:
			var id: int = nr * 733 + i
			var w: float = _zufall(id, 1.0) * TAU
			var innen: float = _zufall(id, 2.0)
			var v: Vector3 = Vector3(cos(w) * (0.4 + 1.3 * innen), 5.4 - 3.4 * innen + 0.9 * _zufall(id, 3.0), sin(w) * (0.4 + 1.3 * innen)) * (0.65 + 0.4 * _zufall(id, 4.0))
			var p: Vector3 = Vector3(ort.x, spiegel, ort.z) + v * s + Vector3.DOWN * 4.9 * s * s
			if p.y > spiegel - 0.03:
				_strich(p, (v + Vector3.DOWN * 9.8 * s) * 0.030, 0.012 + 0.018 * _zufall(id, 5.0), Color(0.80, 0.93, 0.96, 0.85) * (1.0 - smoothstep(0.8, 1.3, s)))
	if s < 0.13:
		for i in 7:
			var id: int = nr * 211 + i
			_flamme(ort + Vector3(_zufall(id, 1.0) - 0.5, 0.25 + 0.6 * _zufall(id, 2.0), _zufall(id, 3.0) - 0.5) * (0.4 + 2.0 * s), Vector3.UP, 0.20, 0.1 + s * 4.0, id, 0.6)
	if s < 2.4:
		for i in 9:
			var id: int = nr * 97 + i
			var a: float = s / (1.5 + 0.9 * _zufall(id, 1.0))
			if a < 1.0:
				var w: float = _zufall(id, 2.0) * TAU
				_rauch(Vector3(ort.x, spiegel + 0.15, ort.z) + Vector3(cos(w) * 0.5, 1.1, sin(w) * 0.5) * sqrt(a) + WIND * s * 0.6, 0.25 + 0.75 * sqrt(a), 0.62 * smoothstep(0.0, 0.08, a) * pow(1.0 - a, 1.2), id, w + a, 0.0, Color(0.50, 0.53, 0.56))


## Brennende Puppe: Verkohlen, Flammen, Rauchfahne, Funken, Licht
func _brand(p: Dictionary, nr: int, zeit: float) -> void:
	var stark: float = _brennt(p, zeit)
	var seit: float = zeit - p["treffer"][0] if not p["treffer"].is_empty() else -1.0
	var kohle: float = clampf(0.10 * smoothstep(0.0, 0.25, seit) + 0.90 * smoothstep(0.05, 3.2, seit), 0.0, 1.0) if seit > 0.0 else 0.0
	p["stroh"].set_shader_parameter("brand", kohle)
	p["stroh"].set_shader_parameter("glut", clampf(stark, 0.0, 1.3))
	p["holz"].albedo_color = Color(2.5, 2.4, 2.3).lerp(Color(0.40, 0.34, 0.31), smoothstep(0.2, 2.6, seit))
	var hin: Vector3 = _hin[nr]
	var boe: float = Zeit.wind(zeit)
	p["stroh"].set_shader_parameter("wind", 1.0 + 3.0 * boe)
	p["stroh"].set_shader_parameter("nass", smoothstep(REGEN + 0.2, REGEN + 1.2, zeit))
	if p.has("tuch"):
		p["tuch"].set_shader_parameter("brand", smoothstep(0.05, 2.6, seit))
		p["tuch"].set_shader_parameter("weht", p["knoten"].basis.inverse() * (WIND.normalized() * 0.4).lerp(hin * 3.5, boe))
	if seit <= 0.0:
		return
	var fuss: Vector3 = p["ort"]
	var quer: Vector3 = p["knoten"].basis.x.normalized()
	var vorn: Vector3 = p["knoten"].basis.z.normalized()
	const VIELE: int = 44
	var hell: float = _feuer(p, zeit)
	# Steht die Hose genau dahinter, schlagen die Flammen hoch, statt hinter der Puppe zu verschwinden
	var vorbei: float = 1.0 - absf(clampf(_quer(p["ort"], zeit) * 5.0, -1.0, 1.0)) if _boe > 0.0 else 0.0
	var zieht: float = 1.0 - 0.7 * vorbei
	for i in VIELE:
		var lebt: float = 0.50 + 0.32 * _zufall(i + nr * 211, 1.0)
		var takt: float = zeit / lebt + i * 0.618
		var a: float = fposmod(takt, 1.0)
		var id: int = i + VIELE * (floori(takt) % 512) + nr * 9973
		var s: float = a * lebt
		var geboren: float = _feuer(p, zeit - s)
		if geboren < 0.05 or _zufall(id, 9.0) > geboren * 1.1:
			continue
		# der Sturm reisst Luecken in das Feuer und einzelne Fetzen weit hinaus
		var fetzen: float = _boe * (1.0 if _zufall(id, 12.0) < 0.22 else 0.0)
		if _boe > 0.0 and _zufall(id, 11.0) < 0.30 * _boe * (0.5 + 0.5 * sin((zeit - s) * 9.0 + nr * 2.0)):
			continue
		var y: float = 0.40 + 1.45 * pow(_zufall(id, 2.0), 0.8)
		var breit: float = 0.62 if y > 1.30 and y < 1.62 else 0.20
		var ab: Vector3 = fuss + (quer * (_zufall(id, 3.0) * 2.0 - 1.0) * breit + vorn * (_zufall(id, 4.0) * 0.34 - 0.07) + Vector3.UP * (y - 0.18 * kohle * y)) * p["gross"]
		var ort: Vector3 = ab + Vector3.UP * (0.75 * s + 1.5 * s * s) * (1.0 - 0.60 * _boe * (1.0 - vorbei)) + WIND * (0.55 * s + 0.6 * s * s) * (1.0 - _boe)
		ort += _sog(nr, s) * (0.22 + 0.62 * s + 0.35 * fetzen) * zieht
		var g: float = (0.15 + 0.13 * _zufall(id, 7.0)) * (1.0 - 0.55 * a) * lerpf(0.65, 1.0, clampf(geboren, 0.0, 1.4))
		_flamme(ort, Vector3.UP + WIND * 0.45 * (1.0 - _boe) + hin * 2.8 * _boe * zieht, g * (1.0 + 0.12 * _boe), a, id, 1.05 + 1.1 * _boe, 1.12)
	_dampf(p, nr, zeit)
	# Rauchfahne: steigt, dann nimmt sie der Seewind mit; der Sturm zerreisst sie, der Regen waescht sie aus
	var duenn: float = lerpf(1.0, 0.36, smoothstep(DUENN, 12.6, zeit)) * (1.0 - smoothstep(REGEN + 0.05, REGEN + 1.3, zeit))
	for i in 20:
		var takt: float = zeit / 6.0 + i / 20.0
		var a: float = fposmod(takt, 1.0)
		var s: float = a * 6.0
		var geboren: float = _brennt(p, zeit - s)
		if geboren < 0.1:
			continue
		var id: int = i + 20 * (floori(takt) % 64) + nr * 331
		var ort: Vector3 = fuss + Vector3(0, 1.9, 0) + Vector3.UP * (2.2 * pow(s, 0.74)) * (1.0 - 0.42 * _boe) + WIND * (0.35 * s + 0.16 * s * s) * (1.0 - _boe) + Vector3(sin(id * 3.1) * 0.12, 0, cos(id * 2.3) * 0.12) * (1.0 + s)
		ort += _sog(nr, s) * lerpf(0.55, 1.15, smoothstep(0.0, 2.5, s)) + Vector3(0, 0.30 * sin(s * 2.6 + id * 1.3), 0) * _boe
		_rauch(ort, 0.30 + 0.50 * pow(s, 0.70), 0.90 * duenn * clampf(geboren, 0.0, 1.0) * smoothstep(0.0, 0.05, a) * pow(1.0 - a, 1.25), id, id * 1.7 + a * 1.6, 0.9 * exp(-s * 5.0), Color(0.075, 0.066, 0.066))
	# im Sturm zusaetzlich junge, schnelle Schwaden, damit die Fahne an der Puppe haengt
	for i in 22 if _boe > 0.0 else 0:
		var takt: float = zeit / 1.9 + i / 22.0
		var a: float = fposmod(takt, 1.0)
		var s: float = a * 1.9
		var id: int = i + 22 * (floori(takt) % 256) + nr * 1187
		var ort: Vector3 = fuss + Vector3(0, 1.35 + 0.6 * _zufall(id, 2.0), 0) + Vector3.UP * (1.1 * s) + _sog(nr, s) * (0.45 + 0.30 * s) + Vector3(0, 0.25 * sin(s * 4.0 + id * 1.3), 0)
		_rauch(ort, 0.26 + 0.42 * a, 0.55 * _boe * duenn * clampf(_brennt(p, zeit - s), 0.0, 1.0) * smoothstep(0.0, 0.12, a) * pow(1.0 - a, 0.9), id, id * 1.7 + a * 2.0, 0.9 * exp(-s * 4.0), Color(0.075, 0.068, 0.070))
	for i in 12:
		var takt: float = zeit / 1.5 + i / 12.0
		var a: float = fposmod(takt, 1.0)
		if _brennt(p, zeit - a * 1.5) < 0.3:
			continue
		var id: int = i + 12 * (floori(takt) % 128) + nr * 577
		var ort: Vector3 = fuss + Vector3((_zufall(id, 1.0) - 0.5) * 0.8, 1.2 + 0.6 * _zufall(id, 2.0) + 2.3 * a, (_zufall(id, 3.0) - 0.5) * 0.8) + WIND * 1.5 * a * (1.0 - _boe) + Vector3(sin(a * 9.0 + id), 0, cos(a * 8.0 + id)) * 0.14 * a
		ort += _sog(nr, a * 1.5) * 1.1 + Vector3.DOWN * 0.9 * a * _boe
		_strich(ort, Vector3(0.012 * sin(a * 9.0 + id), 0.034, 0) + hin * 0.10 * boe, 0.011, Color(3.0, 0.9, 0.09, 0.9) * (1.0 - a))
	var flackert: float = 0.82 + 0.18 * sin(zeit * 23.0 + nr * 5.0) * sin(zeit * 13.0 + nr)
	_hof(fuss + Vector3(0, 1.35, 0), 1.7, 0.50 * hell * flackert)
	_widerschein(fuss + Vector3(0, 1.2, 0), 0.75, clampf(0.95 * hell, 0.0, 1.0) * flackert, nr * 2.9, zeit)
	_licht(fuss + Vector3(0, 1.5, 0) + vorn * 0.8, 7.0, 2.2 * hell * flackert)


## Im Regen zischt das nasse, verkohlte Stroh: weisser Dampf steigt senkrecht auf
func _dampf(p: Dictionary, nr: int, zeit: float) -> void:
	const VIELE: int = 15
	const LEBT: float = 2.0
	if zeit < REGEN:
		return
	for i in VIELE:
		var takt: float = zeit / LEBT + i * 0.618
		var a: float = fposmod(takt, 1.0)
		var s: float = a * LEBT
		var da: float = smoothstep(REGEN + 0.1, REGEN + 0.6, zeit - s) * (1.0 - 0.65 * smoothstep(REGEN + 1.2, REGEN + 2.8, zeit - s))
		if da < 0.02:
			continue
		var id: int = i + VIELE * (floori(takt) % 512) + nr * 617
		var ort: Vector3 = p["ort"] + Vector3((_zufall(id, 1.0) - 0.5) * 0.9, 0.7 + 1.0 * _zufall(id, 2.0), (_zufall(id, 3.0) - 0.5) * 0.7)
		ort += Vector3.UP * (1.35 * s - 0.12 * s * s) + WIND * 0.35 * s + _sog(nr, s) * 0.25
		_rauch(ort, 0.24 + 0.50 * sqrt(a), 0.52 * da * smoothstep(0.0, 0.12, a) * pow(1.0 - a, 1.1), id, id * 1.7 + a, 0.0, Color(0.52, 0.56, 0.60))
