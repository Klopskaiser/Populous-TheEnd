extends RefCounted

## Trailer Nr. 8: das Mana. Ein Brave zerfaellt beim Gehen (moor_aufloesen.gdshader), sein Licht zieht als kleiner Strom in die Kugel des Schreins, die
## leuchtet auf und speist den einen grossen Strom zur Brust der Fuchsmagierin (moor_strom*.gdshader). Von dort laeuft es unter Robe und Fell weiter bis
## in Finger und Rute, sammelt sich zum Schluss im Kopf und verschwindet hinter den Lidern. Braucht moor_fuechsin (ziel(), ort(), empfangen()) und
## moor_leute (opfer), wird nach beiden gestellt.

const Zeit: GDScript = preload("res://tools/trailer/moor_zeit.gd")
const Kreis: GDScript = preload("res://tools/trailer/moor_kreis.gd")
const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const LICHT: Color = Color(0.62, 0.38, 1.0)
const PUNKTE: int = 64
## Nur fuer die Hauptkamera, nicht im Spiegelbild (wie der Dunst)
const EBENE: int = 2
## Bahn des grossen Stroms, im Bild geplant: ein weiter Bogen von der Kugel links ueber die Koepfe der Schlange und von vorn in ihre Brust. Einheit ist die
## halbe Bildhoehe, (0, 0) die Mitte, rechts und oben +. Zeit, dann fuenf Punkte: der erste zaehlt von der Kugel aus, der letzte von ihrer Brust aus.
const BOGEN: Array = [
	[6.5, Vector2(-0.13, 0.19), Vector2(0.06, 0.62), Vector2(-0.06, 0.44), Vector2(0.05, 0.22), Vector2(-0.24, 0.05)],
	[8.0, Vector2(-0.21, 0.25), Vector2(-0.31, 0.76), Vector2(-0.43, 0.50), Vector2(-0.27, 0.22), Vector2(-0.34, 0.04)],
	[9.5, Vector2(-0.24, 0.25), Vector2(-0.83, 0.81), Vector2(-1.02, 0.49), Vector2(-0.80, 0.16), Vector2(-0.42, 0.03)],
	[10.5, Vector2(-0.25, 0.23), Vector2(-1.17, 0.80), Vector2(-1.36, 0.42), Vector2(-1.10, 0.00), Vector2(-0.50, 0.04)],
	[11.5, Vector2(-0.23, 0.21), Vector2(-1.38, 0.78), Vector2(-1.58, 0.28), Vector2(-1.35, -0.30), Vector2(-0.48, 0.19)],
	[12.5, Vector2(-0.21, 0.16), Vector2(-1.50, 0.70), Vector2(-1.60, 0.20), Vector2(-1.50, -0.50), Vector2(-0.40, 0.80)],
	[13.5, Vector2(-0.25, 0.08), Vector2(-1.35, 0.75), Vector2(-1.50, 0.20), Vector2(-1.45, -0.50), Vector2(-0.40, 1.00)],
]
## Wie weit die fuenf Punkte von der Tiefe der Kugel (0) zu der ihrer Brust (1) sind; der letzte liegt etwas vor ihr
const TIEFE: Array[float] = [0.16, 0.50, 0.74, 0.90, 1.03]
## Laenge der Bahn je halbe Bildhoehe: der Strom ist im Bild ueberall fast gleich dick, seine Falten und sein Tempo auch
const JE_BILD: float = 3.0
## Fliesst weiter mit (Bahnlaenge je s)
const FLUSS: float = 2.4
## Das Licht in ihr zieht sich hinter die Augen zurueck (s); bis die Lider zu sind, ist es fort
const SAMMELN: Vector2 = Vector2(11.1, 12.3)
## Der grosse Strom versiegt (s): sein Ende loest sich von der Kugel und laeuft in ihre Brust, sonst liegt er ab 11.6 laengs auf dem Ruecken des
## naechsten Braves und steht in der Nahaufnahme als Strahl am linken Rand
const VERSIEGT: Vector2 = Vector2(11.2, 12.05)
## Kleiner Strom eines Braves: Spitze loest sich, kommt an, Ende loest sich, kommt an (s seit er sich aufloest)
const KLEIN: Vector4 = Vector4(0.14, 0.62, 0.88, 1.36)

var _szene: SceneTree = null
var _gross: Dictionary = {}
var _klein: Array = []
var _altar: OmniLight3D = null
var _schein: MeshInstance3D = null
var _eintritt: MeshInstance3D = null
var _lampen: Array[OmniLight3D] = []
var _perlen: MultiMesh = null
var _durchlaeuft: bool = false


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	_altar = _lampe(Kreis.KUGEL + Vector3(0, -0.25, 0.45), 9.0)
	_schein = _tafel(Kreis.KUGEL, 3.4)
	_eintritt = _tafel(Vector3.ZERO, 0.9)
	_gross = _strom(340, false)
	_gross["stoffe"][0].set_shader_parameter("vor_grund", 3.5)          # sein Schein endet sonst mit einer Kante an Koepfen, die er streift
	for i in 2:
		_lampen.append(_lampe(Vector3.ZERO, [3.2, 4.0][i]))
	_lampen[0].light_cull_mask = 0xFFFFF & ~4          # nicht das Papier des Buchs (nur auf Ebene 4): dicht davor wird es sonst reinweiss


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
	var inst: MeshInstance3D = _szene._setzen(q, _szene._stoff("moor_strom_schein"), ort)
	inst.material_override.render_priority = 101
	inst.extra_cull_margin = 4.0
	inst.layers = EBENE
	return inst


## Ein Strom: Schlauch und Funken, noch ohne Bahn.
func _strom(funken: int, vom_leib: bool) -> Dictionary:
	var aus: Dictionary = {"stoffe": [], "netze": [], "lang": 0.0}
	for art in [["moor_strom", _schlauch(90 if not vom_leib else 40, 20), 103], ["moor_strom_funken", _ecken(funken), 104]]:
		var mat: ShaderMaterial = _szene._stoff(art[0])
		mat.render_priority = art[2]
		var inst: MeshInstance3D = _szene._setzen(art[1], mat, Vector3.ZERO)
		inst.custom_aabb = AABB(Vector3(-8, 0, -6), Vector3(16, 8, 24))
		inst.layers = EBENE
		aus["stoffe"].append(mat)
		aus["netze"].append(inst)
	return aus


static func _netz(orte: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, farben: PackedColorArray, ecken: PackedInt32Array) -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = orte
	a[Mesh.ARRAY_TEX_UV] = uv
	if not farben.is_empty():
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_COLOR] = farben
	a[Mesh.ARRAY_INDEX] = ecken
	var netz: ArrayMesh = ArrayMesh.new()
	netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return netz


## UV.x laengs, UV.y ringsum; den Ort macht der Shader.
static func _schlauch(laengs: int, rund: int) -> ArrayMesh:
	var orte: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var ecken: PackedInt32Array = PackedInt32Array()
	for j in laengs + 1:
		for i in rund + 1:
			orte.append(Vector3(j, i, 0))
			uv.append(Vector2(float(j) / laengs, float(i) / rund))
			if j < laengs and i < rund:
				var q: int = j * (rund + 1) + i
				ecken.append_array([q, q + rund + 1, q + 1, q + 1, q + rund + 1, q + rund + 2])
	return _netz(orte, uv, PackedVector2Array(), PackedColorArray(), ecken)


static func _ecken(anzahl: int) -> ArrayMesh:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 6
	var orte: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()
	var farben: PackedColorArray = PackedColorArray()
	var ecken: PackedInt32Array = PackedInt32Array()
	for i in anzahl:
		var z: Color = Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		var stelle: Vector2 = Vector2(rng.randf(), rng.randf())
		for e in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			orte.append(Vector3.ZERO)
			uv.append(e)
			uv2.append(stelle)
			farben.append(z)
		ecken.append_array([i * 4, i * 4 + 1, i * 4 + 2, i * 4 + 1, i * 4 + 3, i * 4 + 2])
	return _netz(orte, uv, uv2, farben, ecken)


## Glatte Kurve durch die Punkte, in jedem Stueck 24 Schritte.
static func _kurve(durch: Array[Vector3]) -> PackedVector3Array:
	var fein: PackedVector3Array = PackedVector3Array()
	var n: int = durch.size()
	for i in n - 1:
		var vor: Vector3 = durch[i - 1] if i > 0 else durch[0] * 2.0 - durch[1]
		var nach: Vector3 = durch[i + 2] if i + 2 < n else durch[n - 1] * 2.0 - durch[n - 2]
		var l: float = durch[i].distance_to(durch[i + 1])
		var la: float = maxf(vor.distance_to(durch[i]), 0.01)
		var lb: float = maxf(nach.distance_to(durch[i + 1]), 0.01)
		for k in 24:
			fein.append(durch[i].cubic_interpolate_in_time(durch[i + 1], vor, nach, k / 24.0, l, -la, l + lb))
	fein.append(durch[n - 1])
	return fein


## Nimmt der Kurve die engen Stellen: gleitendes Mittel, zu den Enden hin schmaler, damit sie liegen bleiben.
static func _glatt(fein: PackedVector3Array) -> PackedVector3Array:
	for lauf in 2:
		var alt: PackedVector3Array = fein.duplicate()
		for i in fein.size():
			var b: int = mini(mini(i, fein.size() - 1 - i) / 2, 20)
			var summe: Vector3 = Vector3.ZERO
			for k in range(-b, b + 1):
				summe += alt[i + k]
			fein[i] = summe / (2.0 * b + 1.0)
	return fein


## Weg bis zu jedem Punkt; flach: im Bild gemessen, ohne die Tiefe
static func _wege(fein: PackedVector3Array, flach: bool) -> PackedFloat32Array:
	var weit: PackedFloat32Array = PackedFloat32Array([0.0])
	for i in range(1, fein.size()):
		var d: Vector3 = fein[i] - fein[i - 1]
		weit.append(weit[i - 1] + (Vector2(d.x, d.y).length() + 1e-4 if flach else d.length()))
	return weit


## Verteilt PUNKTE in gleichen Abstaenden (nach weit) auf den Linienzug und gibt sie dem Shader. dicke: Dicke (m) ueber 0..1 und Ort.
static func _legen(strom: Dictionary, fein: PackedVector3Array, weit: PackedFloat32Array, dicke: Callable) -> void:
	var lang: float = weit[-1]
	var bahn: PackedVector4Array = PackedVector4Array()
	var j: int = 0
	for i in PUNKTE:
		var s: float = lang * i / (PUNKTE - 1.0)
		while j < fein.size() - 2 and weit[j + 1] < s:
			j += 1
		var p: Vector3 = fein[j].lerp(fein[j + 1], clampf((s - weit[j]) / maxf(weit[j + 1] - weit[j], 1e-5), 0.0, 1.0))
		bahn.append(Vector4(p.x, p.y, p.z, dicke.call(i / (PUNKTE - 1.0), p)))
	var quer: PackedVector3Array = PackedVector3Array()
	var q: Vector3 = Vector3.UP
	for i in PUNKTE:
		var a: Vector4 = bahn[mini(i + 1, PUNKTE - 1)] - bahn[maxi(i - 1, 0)]
		var r: Vector3 = Vector3(a.x, a.y, a.z).normalized()
		q = (q - r * q.dot(r)).normalized()
		quer.append(q)
	strom["bahn"] = bahn
	strom["lang"] = lang
	for mat: ShaderMaterial in strom["stoffe"]:
		mat.set_shader_parameter("bahn", bahn)
		mat.set_shader_parameter("quer", quer)
		mat.set_shader_parameter("lang", lang)


static func _werte(strom: Dictionary, werte: Dictionary) -> void:
	for mat: ShaderMaterial in strom["stoffe"]:
		for k in werte:
			mat.set_shader_parameter(k, werte[k])


static func _stelle(strom: Dictionary, anteil: float) -> Vector3:
	var p: Vector4 = strom["bahn"][int(clampf(anteil, 0.0, 1.0) * (PUNKTE - 1))]
	return Vector3(p.x, p.y, p.z)


## Erst beim ersten Stellen, dann sind die Figuren im Baum: wo geht jeder Brave, waehrend er sich aufloest? Danach ist er unsichtbar.
func _braves(leute: RefCounted, zeit: float) -> void:
	for o: Dictionary in leute.opfer:
		var orte: Array[Transform3D] = []
		for k in 5:
			leute.stellen(o["beginn"] + Zeit.AUFLOESEN * 0.24 * k)
			orte.append(o["figur"].transform)
		var strom: Dictionary = _strom(110, true)
		strom.merge({"beginn": o["beginn"], "orte": orte, "lampe": _lampe(Vector3.ZERO, 3.6), "haut": _haut(o["figur"])})
		_klein.append(strom)
	leute.stellen(zeit)


## Die Stoffe eines Braves, die zerfallen koennen
static func _haut(figur: Node3D) -> Array[ShaderMaterial]:
	var aus: Array[ShaderMaterial] = []
	for mi: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
		for f in mi.mesh.get_surface_count():
			var mat: ShaderMaterial = mi.get_surface_override_material(f) as ShaderMaterial
			if mat != null and mat.shader.resource_path.contains("moor_aufloesen"):
				aus.append(mat)
	return aus


## 0 -> 1 -> 0: steigt von a bis b, faellt von c bis d.
static func _welle(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(c, d, t))


## Weg des Inhalts im grossen Strom (m): zoegernd los, ziehend, ab der Ankunft gleichmaessig.
static func _gezogen(zeit: float, lang: float) -> float:
	var dauer: float = Zeit.STROM.y - Zeit.STROM.x
	var x: float = (zeit - Zeit.STROM.x) / dauer
	if x >= 1.0:
		return lang + FLUSS * (zeit - Zeit.STROM.y)
	if x <= 0.0:
		return FLUSS * 0.5 * x * dauer
	return lang * x * x * (3.0 - 2.0 * x) + FLUSS * dauer * (0.5 * x * (1.0 - x) * (1.0 - x) + x * x * (x - 1.0))


func stellen(zeit: float) -> void:
	var fuechsin: RefCounted = _szene._teile.get("moor_fuechsin")
	var leute: RefCounted = _szene._teile.get("moor_leute")
	if leute != null and leute.bereit and _klein.is_empty() and not leute.opfer.is_empty():
		_braves(leute, zeit)
	var am_altar: float = 0.0
	var stoesse: PackedFloat32Array = PackedFloat32Array()
	stoesse.resize(12)
	stoesse.fill(-50.0)
	for i in _klein.size():
		am_altar += _brave(_klein[i], zeit)
		var an: float = _klein[i]["beginn"] + KLEIN.y + 0.25
		if i < 12 and an > Zeit.STROM.x and zeit > an:
			stoesse[i] = _gezogen(zeit, _gross["lang"]) - _gezogen(an, _gross["lang"])
	am_altar = 1.0 - exp(-1.2 * am_altar)
	var laeuft: float = smoothstep(Zeit.STROM.x - 0.5, Zeit.STROM.x + 0.2, zeit)
	_altar.light_energy = 1.0 * laeuft + 3.0 * am_altar
	_schein.material_override.set_shader_parameter("kraft", 0.12 * laeuft + 0.42 * am_altar)
	if _szene._teile.has("moor_kreis"):
		var kugel: MeshInstance3D = _szene._teile["moor_kreis"]._kugel
		kugel.material_override.set_shader_parameter("kraft", clampf(0.25 * laeuft + am_altar, 0.0, 1.0))
	if fuechsin != null:
		_zu_ihr(fuechsin, zeit, stoesse)
		_durch_sie(fuechsin, zeit)


## Kleiner Strom vom Leib eines Braves in die Kugel; zurueck kommt, wie stark sie gerade aufleuchtet.
func _brave(s: Dictionary, zeit: float) -> float:
	var t: float = zeit - s["beginn"]
	var da: bool = t > 0.0 and t < KLEIN.w + 0.1
	for inst: MeshInstance3D in s["netze"]:
		inst.visible = da
	var hell: float = _welle(t, 0.05, 0.5, 0.75, 1.25)
	s["lampe"].light_energy = 1.4 * hell
	s["lampe"].visible = hell > 0.0
	if da:
		var u: float = clampf(t / (Zeit.AUFLOESEN * 0.24), 0.0, 3.999)
		var lage: Transform3D = s["orte"][int(u)].interpolate_with(s["orte"][int(u) + 1], u - int(u))
		# die Quelle steigt mit dem Rest von ihm herauf
		var von: Vector3 = lage.origin + Vector3(0, lerpf(0.85, 1.42, smoothstep(0.1, 0.95, t)), 0)
		var hin: Vector3 = Kreis.KUGEL - von
		var weh: Vector3 = Vector3(sin(zeit * 2.3 + s["beginn"]), 0.0, cos(zeit * 1.9 + s["beginn"] * 2.0)) * 0.06
		var fein: PackedVector3Array = _kurve([von, von + hin * 0.30 + Vector3(-0.10, 0.42, 0.0) + weh, von + hin * 0.70 + Vector3(-0.06, 0.40, 0.0) - weh, Kreis.KUGEL])
		_legen(s, fein, _wege(fein, false), func(x: float, _p: Vector3) -> float: return lerpf(0.110, 0.050, smoothstep(0.0, 0.55, x)))
		var lang: float = s["lang"]
		var vorn: float = clampf((t - KLEIN.x) / (KLEIN.y - KLEIN.x), 0.0, 1.0)
		var hinten: float = clampf((t - KLEIN.z) / (KLEIN.w - KLEIN.z), 0.0, 1.0)
		_werte(s, {"kopf": lang * (vorn * vorn * (1.7 - 0.7 * vorn)) + 0.01, "ende": lang * hinten * hinten, "fluss": t * 3.4 + s["beginn"],
			"koerper": Vector4(lage.origin.x, lage.origin.y, lage.origin.z, 1.0), "alter": t, "kraft": 1.35})
		s["lampe"].position = von + Vector3(0, 0.1, 0.45)
		var zug: Vector3 = lage.basis.inverse() * hin.normalized()
		for mat: ShaderMaterial in s["haut"]:
			mat.set_shader_parameter("zug", zug)
	return _welle(t, KLEIN.y - 0.10, KLEIN.y + 0.10, KLEIN.y + 0.16, KLEIN.w + 0.10)


## Punkt k (1..5) von BOGEN zur Zeit, ohne Knicke
static func _bogen(zeit: float, k: int) -> Vector2:
	var n: int = BOGEN.size()
	var t: float = clampf(zeit, BOGEN[0][0], BOGEN[n - 1][0])
	var i: int = 0
	while i < n - 2 and t > BOGEN[i + 1][0]:
		i += 1
	var vor: int = maxi(i - 1, 0)
	var nach: int = mini(i + 2, n - 1)
	var d: float = BOGEN[i + 1][0] - BOGEN[i][0]
	return BOGEN[i][k].cubic_interpolate_in_time(BOGEN[i + 1][k], BOGEN[vor][k], BOGEN[nach][k], (t - BOGEN[i][0]) / d, d, BOGEN[vor][0] - BOGEN[i][0], BOGEN[nach][0] - BOGEN[i][0])


## Welt -> (Ort im Bild, Logarithmus der Tiefe) und zurueck
func _ins_bild(p: Vector3) -> Vector3:
	var v: Vector3 = _szene._kamera.transform.affine_inverse() * p
	var tief: float = maxf(-v.z, 0.05)
	return Vector3(v.x / (tief * _halb()), v.y / (tief * _halb()), log(tief))


func _in_die_welt(b: Vector3) -> Vector3:
	var tief: float = exp(b.z)
	return _szene._kamera.transform * Vector3(b.x * tief * _halb(), b.y * tief * _halb(), -tief)


func _halb() -> float:
	return tan(deg_to_rad(_szene._kamera.fov) * 0.5)


func _zu_ihr(fuechsin: RefCounted, zeit: float, stoesse: PackedFloat32Array) -> void:
	var brust: Vector3 = fuechsin.ziel()
	var sie: Basis = fuechsin._figur.basis.orthonormalized()
	var von: Vector3 = _ins_bild(Kreis.KUGEL)
	var bis: Vector3 = _ins_bild(brust)
	var durch: Array[Vector3] = [von]
	for i in 5:
		var p: Vector2 = _bogen(zeit, i + 1)
		if i == 0:
			p += Vector2(von.x, von.y)
		elif i == 4:
			p += Vector2(bis.x, bis.y)
		p += Vector2(sin(zeit * 0.9 + i * 1.7), sin(zeit * 1.15 + i * 2.3)) * [0.012, 0.022, 0.022, 0.018, 0.006][i]
		durch.append(Vector3(p.x, p.y, lerpf(von.z, bis.z, TIEFE[i])))
	durch.append(bis)
	durch.append(_ins_bild(brust - sie.z * 0.10))
	var fein: PackedVector3Array = _glatt(_kurve(durch))
	var weit: PackedFloat32Array = _wege(fein, true)
	var ganz: float = weit[-1] * JE_BILD
	var zieht: float = _gezogen(zeit, 8.0) * 0.55
	var woge: float = lerpf(0.036, 0.020, smoothstep(10.2, 11.4, zeit))
	for i in fein.size():
		var s: float = weit[i] * JE_BILD
		weit[i] = s
		# Wellen, die mit dem Fluss entlangziehen; an der Kugel und an ihr liegt er fest
		var f: float = s - zieht
		var a: float = woge * smoothstep(0.0, 1.6, s) * smoothstep(0.1, 2.2, ganz - s)
		fein[i] = _in_die_welt(fein[i] + Vector3(0.8 * sin(f * 1.5 + 1.0) + 0.10 * sin(f * 3.7), sin(f * 1.9) + 0.12 * sin(f * 4.1 + 2.0), 0.0) * a)
	var kam: Transform3D = _szene._kamera.transform.affine_inverse()
	var halb: float = _halb() * lerpf(1.0, 1.7, smoothstep(11.2, 12.6, zeit))          # zum Schluss nur noch ein weicher Schleier
	_legen(_gross, fein, weit, func(x: float, p: Vector3) -> float:
		return (0.014 + 0.007 * smoothstep(0.05, 0.45, x) - 0.004 * smoothstep(0.6, 1.0, x)) * maxf(-(kam * p).z, 0.05) * halb)
	var lang: float = _gross["lang"]
	var fluss: float = _gezogen(zeit, lang)
	var da: bool = fluss > 0.0
	for inst: MeshInstance3D in _gross["netze"]:
		inst.visible = da
	var schwach: float = lerpf(1.0, 0.70, smoothstep(9.4, 10.6, zeit)) * lerpf(1.0, 0.36, smoothstep(11.0, 12.3, zeit))
	# waehrend sich die Lider schliessen, versiegt er: sein Ende zieht von der Kugel her nach, der Rest wird zuletzt blass
	var zug: float = smoothstep(VERSIEGT.x, VERSIEGT.y, zeit)
	var bleibt: float = 1.0 - smoothstep(VERSIEGT.x + 0.3, VERSIEGT.y, zeit)
	for inst: MeshInstance3D in _gross["netze"]:
		inst.visible = da and bleibt > 0.0
	_werte(_gross, {"kopf": minf(fluss, lang + 0.8), "ende": lerpf(-0.6, lang, zug), "fluss": fluss, "kraft": schwach * bleibt, "stoss": stoesse,
		"schlaengeln": lerpf(0.55, 0.15, smoothstep(10.2, 11.6, zeit))})
	var an: float = smoothstep(Zeit.STROM.y - 0.08, Zeit.STROM.y + 0.35, zeit)
	_eintritt.position = brust + sie.z * 0.06
	_eintritt.scale = Vector3.ONE * clampf(exp(bis.z) * _halb() / 1.1, 0.05, 1.0)       # im Bild nie groesser als von fern
	_eintritt.material_override.set_shader_parameter("kraft", an * (0.34 + 0.05 * sin(zeit * 5.0)) * schwach * bleibt)
	# eine Lampe reist mit der Spitze bis vor sie, die andere bleibt ueber der Rampe
	var spitze: float = clampf(fluss / lang, 0.0, 0.90)
	_lampen[0].position = _stelle(_gross, spitze) + Vector3(-0.10, 0.12, 0.15)
	_lampen[0].light_energy = (1.5 if da else 0.0) * schwach * smoothstep(0.0, 0.5, fluss)
	_lampen[1].position = _stelle(_gross, 0.55) + Vector3(0, -0.15, 0)
	_lampen[1].light_energy = 0.8 * schwach * smoothstep(lang * 0.4, lang * 0.7, fluss)


## Legt beim ersten Mal das Licht in Fell und Robe; danach die Funken an Fingern, Ohren und Rute.
func _durch_sie(fuechsin: RefCounted, zeit: float) -> void:
	if not _durchlaeuft:
		_durchlaeuft = true
		_koerper(fuechsin._figur)
	var da: float = _welle(zeit, Zeit.DURCH.x, Zeit.DURCH.x + 0.8, Zeit.DURCH.z - 0.2, Zeit.LIDER_ZU.y)
	fuechsin.empfangen(da * (0.80 + 0.20 * sin(zeit * 4.2)))
	const SPITZEN: Array = [["finger1b.", 0.028], ["finger2b.", 0.031], ["finger3b.", 0.030], ["finger4b.", 0.024], ["ohr.", 0.115]]
	for i in _perlen.instance_count:
		var z: float = fposmod(i * 0.618034, 1.0)
		var takt: float = 1.0 + 0.7 * fposmod(i * 0.754878, 1.0)
		var lauf: float = zeit / takt + z
		var alter: float = fposmod(lauf, 1.0)
		var geboren: float = zeit - alter * takt
		var spitze: Array = SPITZEN[i % SPITZEN.size()]
		var ab: float = Zeit.DURCH.x + (0.95 if i % SPITZEN.size() < 4 else 0.55)
		var kraft: float = 0.0
		var p: Vector3 = Vector3.ZERO
		if geboren > ab and geboren < Zeit.DURCH.z - 0.1:
			p = fuechsin.ort(spitze[0] + ("L" if (i / SPITZEN.size()) % 2 == 0 else "R"), Vector3(0, spitze[1], 0))
			var w: float = floorf(lauf) * 2.4 + i * 1.9
			p += Vector3(cos(w), 0.0, sin(w)) * (0.01 + 0.10 * alter) + Vector3(0, 0.05 * alter + 0.20 * alter * alter, 0)
			kraft = smoothstep(0.0, 0.10, alter) * (1.0 - smoothstep(0.35, 1.0, alter)) * (0.55 + 0.45 * sin(zeit * (9.0 + 7.0 * z) + i))
		_perlen.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
		_perlen.set_instance_color(i, Color(0.0045 + 0.004 * z, 0, 0, kraft))


## Jeder Punkt bekommt den Weg des Lichts laengs des Koerpers (CUSTOM0: von der Brust, bis zu den Augen) und seinen Ort in der Ruhehaltung (CUSTOM1).
## Der zweite Wert daempft auch: ab etwa 1.0 wird das Licht schwaecher, bei 1.7 ist es weg. So bleibt das Fell im Gesicht orange, und zum Schluss zieht
## es sich erst aus dem Koerper, dann aus dem Gesicht bis an die Lider zusammen.
func _koerper(figur: Node3D) -> void:
	var k: Skeleton3D = Figuren.skelett(figur)
	var ruhe: Array[Vector3] = []
	for b in k.get_bone_count():
		ruhe.append(k.get_bone_global_rest(b).origin)
	var brust: int = k.find_bone("chest")
	var augen: Array[Vector3] = [ruhe[k.find_bone("auge.L")], ruhe[k.find_bone("auge.R")]]
	var ein: Vector3 = ruhe[brust] + Vector3(0, 0.10, 0.13)
	# je Knochen: Weg am Anfang und Richtung, in der er weitergeht (von der Brust weg)
	var weg: PackedFloat32Array = PackedFloat32Array()
	var hin: PackedVector3Array = PackedVector3Array()
	var art: PackedInt32Array = PackedInt32Array()        # 0 Brust, 1 Kopf und Hals, 2 alles andere
	weg.resize(k.get_bone_count())
	hin.resize(k.get_bone_count())
	for b in k.get_bone_count():
		var name: String = k.get_bone_name(b)
		var kopf: bool = name in ["neck", "head", "jaw"] or name.contains("lid.") or name.begins_with("auge") or name.begins_with("ohr")
		art.append(0 if b == brust else (1 if kopf else 2))
		var eltern: int = k.get_bone_parent(b)
		if name in ["spine", "hips"]:
			weg[b] = ein.distance_to(ruhe[b])
			hin[b] = Vector3.DOWN
			continue
		weg[b] = ein.distance_to(ruhe[b]) if eltern in [-1, brust] else weg[eltern] + ruhe[eltern].distance_to(ruhe[b])
		hin[b] = k.get_bone_global_rest(b).basis.y.normalized()
	for mi: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null or not mi.visible:
			continue
		var knochen: PackedInt32Array = PackedInt32Array()
		for b in mi.skin.get_bind_count():
			var i: int = mi.skin.get_bind_bone(b)
			knochen.append(i if i >= 0 else k.find_bone(mi.skin.get_bind_name(b)))
		var netz: ArrayMesh = ArrayMesh.new()
		for f in mi.mesh.get_surface_count():
			var a: Array = mi.mesh.surface_get_arrays(f)
			var orte: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var je: int = a[Mesh.ARRAY_BONES].size() / orte.size()
			var lauf: PackedFloat32Array = PackedFloat32Array()
			var still: PackedFloat32Array = PackedFloat32Array()
			for e in orte.size():
				var p: Vector3 = orte[e]
				var auge: float = minf(p.distance_to(augen[0]), p.distance_to(augen[1]))
				var d: float = 0.0
				var bis: float = 0.0
				for i in je:
					var g: float = a[Mesh.ARRAY_WEIGHTS][e * je + i]
					if g <= 0.0:
						continue
					var b: int = knochen[a[Mesh.ARRAY_BONES][e * je + i]]
					var hier: float = p.distance_to(ein) if art[b] == 0 else weg[b] + maxf((p - ruhe[b]).dot(hin[b]), -0.05)
					d += g * hier
					bis += g * ([0.95, 0.5 + 0.95 * (1.0 - exp(-maxf(auge - 0.017, 0.0) / 0.028)), 0.95 + 0.25 * hier][art[b]])
				lauf.append_array([d, bis])
				still.append_array([p.x, p.y, p.z])
			a[Mesh.ARRAY_CUSTOM0] = lauf
			a[Mesh.ARRAY_CUSTOM1] = still
			netz.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (mi.mesh.surface_get_format(f) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
				| (Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
			netz.surface_set_material(f, mi.mesh.surface_get_material(f))
		mi.mesh = netz
		for f in netz.get_surface_count():
			_leuchtend(mi, f)
	_perlen = MultiMesh.new()
	_perlen.transform_format = MultiMesh.TRANSFORM_3D
	_perlen.use_colors = true
	_perlen.mesh = QuadMesh.new()
	_perlen.mesh.size = Vector2(2, 2)
	_perlen.instance_count = 60
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.multimesh = _perlen
	inst.material_override = _szene._stoff("moor_strom_perle")
	inst.material_override.render_priority = 104
	inst.custom_aabb = AABB(Vector3(-8, 0, -6), Vector3(16, 8, 24))
	inst.layers = EBENE
	_szene._buehne.add_child(inst)


## Fell bekommt denselben Shader mit Licht darin, alles andere (ausser Augen, Nase, Zaehnen) eine Zusatzlage.
func _leuchtend(mi: MeshInstance3D, f: int) -> void:
	var mat: Material = mi.get_active_material(f)
	if mat is ShaderMaterial and mat.shader.resource_path.contains("campaign_fur"):
		var glimmt: Shader = load("res://tools/trailer/moor_strom_fell.gdshader")
		while mat != null:
			mat.shader = glimmt
			mat.set_shader_parameter("sammeln", SAMMELN)
			mat = mat.next_pass
	elif mat != null and (mat.resource_name.begins_with("fx_") or mat.resource_name in ["tuch", "fn_kralle"]) and mat.next_pass == null:
		mat.next_pass = _szene._stoff("moor_strom_robe", {"sammeln": SAMMELN, "staerke": 1.0 if mat.resource_name == "tuch" else 0.55})
