extends RefCounted

## Trailer Nr. 7: der Sturm zerreisst die Attrappe auf dem Floss (strand_floss.gd ruft auf). Die Teile sind zu Koerpern zusammengefasst
## (KOERPER). Jeder hat vier Abschnitte, alle aus der Bildzeit gerechnet:
##   am Floss (samt Ruck, ganz()) | Spirale um die Achse der Wasserhose | nach FAUST Wurfbahn mit Luftwiderstand | Aufschlag und Treiben
## Dazu Schwaerme (Stroh, Bretterstuecke, Strohstaub), Staemme des Flosses, Fontaenen und Stroh nah vor der Kamera.
## Undurchsichtige Teile stehen in der Tiefe, danach richtet sich der Schlauch; nur der Staub muss ueber render_priority davor.

const Zeit: GDScript = preload("res://tools/trailer/strand_zeit.gd")
const Floss: GDScript = preload("res://tools/trailer/strand_floss.gd")
## Ab hier ruckt es am Floss, ab hier sind die Staemme einzeln, bis hier haengt noch etwas zusammen
const RUCK: float = Zeit.RISS - 0.12
const BIRST: float = Zeit.RISS + 0.22
## Vom Schlauch zur Kamera (waagerecht); der Winkel dazu ist 0.925, links im Bild 2.48, rechts -0.67, hinten -2.2
const VORN: Vector3 = Vector3(0.602, 0.0, 0.799)
const MITTE: Vector3 = Vector3(0.0, 1.9, 0.0)
const SCHWER: float = 12.5

## Koerper: Teile | loest sich (s nach RISS) | Halbmesser, Hoehe der Bahn (m) | Tempo (rad/s) | Winkel bei FAUST (99 = wie es kommt) |
## Taumeln (rad/s) | Widerstand waagerecht, senkrecht (1/s) | Achse, die im Wasser nach oben zeigt | Tiefe der Mitte im Wasser
const KOERPER: Array = [
	[["Fahne"], 0.00, 4.6, 14.5, 5.2, 99.0, 7.0, 1.4, 2.6, Vector3(1, 0, 0), 0.02],
	[["Schlot_oben_L"], 0.06, 5.0, 12.5, 5.0, 99.0, 6.5, 0.9, 0.5, Vector3(0, 0, 1), -0.05],
	[["Schlot_oben_R"], 0.13, 3.8, 10.5, 5.4, 99.0, -7.0, 0.9, 0.5, Vector3(0, 0, 1), -0.05],
	[["Ballen_1"], 0.20, 4.2, 13.2, 4.8, 99.0, 5.0, 0.9, 0.7, Vector3(0, 1, 0), 0.03],
	[["Ballen_2"], 0.27, 5.6, 9.5, 4.6, 99.0, -5.5, 0.9, 0.7, Vector3(0, 1, 0), 0.03],
	[["Schlot_unten_L"], 0.27, 5.8, 8.5, 4.6, 99.0, 6.0, 0.9, 0.5, Vector3(0, 0, 1), -0.05],
	[["Gebiss"], 0.30, 5.0, 10.8, 4.5, 2.16, 3.1, 1.2, 1.7, Vector3(0, 0, 1), 0.03],
	[["Schlot_unten_R"], 0.33, 4.4, 11.8, 4.9, 99.0, -5.0, 0.9, 0.5, Vector3(0, 0, 1), -0.05],
	[["Ballen_3"], 0.36, 6.4, 7.0, 4.4, 99.0, 4.5, 0.9, 0.7, Vector3(0, 1, 0), 0.03],
	[["Mast"], 0.38, 5.4, 11.0, 4.6, 99.0, 5.5, 0.9, 0.3, Vector3(0, 0, 1), 0.0],
	[["Kessel"], 0.42, 4.8, 9.0, 4.2, 99.0, 3.5, 0.9, 0.3, Vector3(1, 0, 0), -0.08],
	[["Rohr_1", "Rohr_2", "Rohr_3"], 0.44, 5.0, 8.6, 4.3, 2.78, 2.5, 0.62, 0.1, Vector3(0, 1, 0), 0.02],
	[["Deck"], 0.50, 4.7, 8.0, 4.0, 99.0, 3.2, 1.0, 0.4, Vector3(0, 1, 0), 0.0],
	[["Turm"], 0.52, 4.0, 7.6, 4.2, 99.0, -4.0, 1.0, 0.1, Vector3(0, 1, 0), -0.12],
	[["Rad_VL"], 0.56, 5.8, 9.4, 4.5, 2.62, 5.0, 0.52, 0.1, Vector3(1, 0, 0), 0.03],
	[["Bug"], 0.58, 4.6, 6.4, 4.2, 99.0, 5.0, 1.1, 0.5, Vector3(0, 0, 1), 0.0],
	[["Rad_VR"], 0.62, 4.6, 7.6, 4.4, 2.38, -5.5, 0.85, 0.1, Vector3(1, 0, 0), 0.03],
	[["Seite_L"], 0.64, 6.6, 6.2, 3.9, 99.0, 3.6, 1.1, 0.5, Vector3(1, 0, 0), 0.0],
	[["Heck"], 0.68, 5.2, 9.8, 4.2, 99.0, -4.4, 1.1, 0.5, Vector3(0, 0, 1), 0.0],
	[["Seite_R"], 0.70, 5.0, 11.4, 4.1, 99.0, -4.0, 1.1, 0.5, Vector3(1, 0, 0), 0.0],
	[["Achse_H", "Rad_HL", "Rad_HR"], 0.74, 5.4, 7.2, 4.0, -1.75, 2.8, 0.9, 0.1, Vector3(0, 1, 0), -0.35],
	[["Achse_V"], 0.78, 4.4, 5.6, 4.2, 99.0, 5.2, 0.9, 0.1, Vector3(0, 1, 0), 0.0],
	[["Boden"], 0.82, 5.6, 5.4, 3.8, 99.0, 2.6, 1.0, 0.2, Vector3(0, 1, 0), 0.0],
	[["Stamm_1"], 0.52, 6.0, 5.6, 3.7, -2.6, 2.1, 0.9, 0.1, Vector3(0, 1, 0), 0.0],
	[["Stamm_6"], 0.40, 5.2, 7.8, 4.0, 3.30, -2.4, 0.9, 0.1, Vector3(0, 1, 0), 0.0],
	[["Balken_2"], 0.45, 6.8, 9.0, 4.2, 99.0, 3.4, 0.9, 0.2, Vector3(0, 1, 0), 0.0],
	[["Pfosten_1"], 0.30, 5.2, 8.2, 4.8, 99.0, 6.0, 0.9, 0.3, Vector3(1, 0, 0), 0.0],
	[["Pfosten_3"], 0.36, 6.4, 6.0, 4.6, 99.0, -6.0, 0.9, 0.3, Vector3(1, 0, 0), 0.0],
]
## Diese Teile soll man aus 44 m erkennen: sie werden im Flug etwas groesser
const GROSS: Dictionary = {"Rohr_1": 1.35, "Rad_VL": 1.40, "Rad_VR": 1.45, "Gebiss": 1.35, "Achse_H": 1.25, "Fahne": 1.5}
const HALME: int = 900
const SPLITTER: int = 170
const STAUB: int = 46
const NAH: int = 80
const TROPFEN_JE: int = 26


## Bahn eines Koerpers oder Halms (Weltmeter) ab dem Augenblick, in dem er sich loest
class Bahn:
	var ab: float = 0.0
	var w0: float = 0.0
	var r0: float = 0.0
	var h0: float = 0.0
	var weit: float = 5.0
	var hoch: float = 9.0
	var steigt: float = 0.27     # Zeitmass, in dem Halbmesser und Hoehe erreicht werden
	var dreht: float = 4.0
	var rest: Vector3 = Vector3.ZERO     # gleicht das Tempo beim Loesen an
	var los: float = 0.0
	var p1: Vector3 = Vector3.ZERO
	var v1: Vector3 = Vector3.ZERO
	var kh: float = 1.0
	var kv: float = 0.3
	var treff: float = 99.0
	var p2: Vector3 = Vector3.ZERO
	var v2: Vector3 = Vector3.ZERO


var _szene: SceneTree = null
var _floss: RefCounted = null
var _koerper: Array[Dictionary] = []
var _staemme: Array[Dictionary] = []
var _halme: Array[Dictionary] = []
var _splitter: Array[Dictionary] = []
var _staub: Array[Dictionary] = []
var _nah: Array[Dictionary] = []
var _treffer: Array[Dictionary] = []
var _netze: Dictionary = {}
var _tuecher: Array = []


static func weich(a: float, b: float, t: float) -> float:
	return smoothstep(a, b, t)


## Weg eines Tempos, das in `an` Sekunden von 0 auf 1 waechst
static func _anlauf(s: float, an: float = 0.30) -> float:
	return s * s / (2.0 * an) if s < an else s - an * 0.5


## Achse des Schlauchs in der Hoehe h, wie achse() in wasserhose.gdshader und neigt in wasserhose.gd
static func achse(h: float, zeit: float) -> Vector2:
	var zug: Vector2 = (Zeit.hose_ort(zeit + 0.1) - Zeit.hose_ort(zeit - 0.1)) / 0.2
	var u: float = clampf(h / 24.0, 0.0, 1.0)
	var w: float = (zeit + 20.0) * 1.1
	return Zeit.hose_ort(zeit) + (Vector2(3.0, -4.0) - zug * 0.35) * u * u + Vector2(sin(w - u * 4.6), cos(w * 0.83 - u * 4.0)) * (0.25 + 1.5 * u) * smoothstep(0.0, 0.35, u)


func aufstellen(szene: SceneTree, floss: RefCounted) -> void:
	_szene = szene
	_floss = floss
	var stroh: ShaderMaterial = szene._stoff("strand_stroh", {"wind": 0.0})
	var halm: SurfaceTool = Floss.neu()
	# Straehne: vier fast gleichlaufende Halme, gegeneinander verschoben
	for i in 4:
		var t: Transform3D = Transform3D(Basis.from_euler(Vector3(i * 0.8, (i - 1.5) * 0.10, (i % 2) * 0.16 - 0.08)), Vector3([0.0, 0.17, -0.20, 0.06][i], 0.022 * (i - 1.5), 0.02 * (i % 2)))
		Floss.brett(halm, Vector3([0.62, 0.44, 0.38, 0.50][i], 0.026, 0.022), t, Color(1, 1, 1, 0))
	_netz("halme", halm, stroh, HALME)
	var span: SurfaceTool = Floss.neu()
	Floss.brett(span, Vector3(1.0, 0.16, 0.045), Transform3D(), Color.WHITE)
	Floss.brett(span, Vector3(0.62, 0.09, 0.045), Transform3D(Basis(Vector3.BACK, 0.05), Vector3(0.40, 0.09, 0.01)), Color.WHITE)
	# ohne Rindenkarte: so klein flimmert sie nur
	var bruch: StandardMaterial3D = StandardMaterial3D.new()
	bruch.vertex_color_use_as_albedo = true
	bruch.albedo_color = Color(0.52, 0.42, 0.34)
	bruch.roughness = 0.9
	_netz("splitter", span, bruch, SPLITTER)
	# Einzelner Halm, leicht geknickt, fuer das Stroh nah vor der Kamera
	var fein: SurfaceTool = Floss.neu()
	Floss.rohr(fein, [Vector3(-0.09, 0, 0), Vector3(-0.01, 0.005, 0), Vector3(0.05, 0.002, 0.004), Vector3(0.09, -0.010, 0.01)], [0.0013, 0.0016, 0.0014, 0.0009], Color(1, 1, 1, 0), 5)
	_netz("nah", fein, stroh, NAH)
	# Verschiedene Raenge: bei gleichem wechselt die Reihenfolge zwischen zwei Laeufen
	_tafel("staub", "strand_truemmer_staub", STAUB, 8)
	_tafel("fontaene", "strand_truemmer_gischt", 48, 9)
	_tafel("ring", "strand_truemmer_ring", 48, 6)
	_tafel("tropfen", "strandtropfen", 48 * TROPFEN_JE, 10)
	(_netze["tropfen"].multimesh.mesh as QuadMesh).size = Vector2(2, 2)


func _netz(name: String, st: SurfaceTool, mat: Material, anzahl: int) -> void:
	st.index()
	_schwarm(name, st.commit(), mat, anzahl, false)


func _tafel(name: String, stoff: String, anzahl: int, rang: int) -> void:
	var mat: ShaderMaterial = _szene._stoff(stoff)
	mat.render_priority = rang
	_schwarm(name, QuadMesh.new(), mat, anzahl, true)
	_netze[name].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _schwarm(name: String, netz: Mesh, mat: Material, anzahl: int, eigen: bool) -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not eigen
	mm.use_custom_data = eigen
	mm.mesh = netz
	mm.instance_count = anzahl
	mm.visible_instance_count = 0
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = mat
	inst.custom_aabb = AABB(Vector3(-75, -5, -80), Vector3(100, 45, 110))
	inst.visible = false
	_szene._buehne.add_child(inst)
	_netze[name] = inst


# --- Am Floss -------------------------------------------------------------------------------------

## Bewegung der ganzen Attrappe gegen das Floss (Welt): erst ein Ruck, die Seile halten noch, dann reisst sie hoch und zur Seite
func ganz(zeit: float) -> Transform3D:
	if zeit <= RUCK:
		return Transform3D()
	var t: float = zeit - Zeit.RISS
	var m: Vector3 = _floss.lage(zeit) * MITTE
	var weg: Vector3 = Vector3.UP * (0.75 * weich(-0.12, 0.0, t) - 0.25 * weich(0.0, 0.12, t) + 4.6 * weich(0.08, 0.72, t)) + VORN * 4.4 * weich(-0.05, 0.70, t)
	var kipp: Basis = Basis(Vector3(VORN.z, 0.0, -VORN.x), -0.20 * weich(-0.12, 0.02, t) - 0.35 * weich(0.10, 0.8, t)) * Basis(VORN, 0.40 * weich(0.05, 0.75, t)) * Basis(Vector3.UP, -0.9 * weich(0.05, 0.85, t))
	return Transform3D(kipp, m + weg - kipp * m)


## Lage eines Koerpers (Mitte c im Floss), solange er noch festsitzt
func _fest(k: Dictionary, zeit: float) -> Transform3D:
	var c: Vector3 = k["mitte"]
	var nah: float = weich(14.2, 15.4, zeit) * k["lose"]
	var i: float = k["nr"]
	var ruettelt: Basis = Basis.from_euler(Vector3(sin(zeit * 17.0 + i * 1.7), sin(zeit * 13.0 + i * 2.9) * 0.6, sin(zeit * 15.0 + i * 0.8)) * 0.055 * nah)
	var am_floss: Transform3D = _floss.lage(zeit) * Transform3D(ruettelt, c)
	return am_floss if k["stamm"] else ganz(zeit) * am_floss


# --- Bahnen ---------------------------------------------------------------------------------------

func _spirale(b: Bahn, zeit: float) -> Vector3:
	var s: float = zeit - b.ab
	var u: float = 1.0 - (1.0 + s / b.steigt) * exp(-s / b.steigt)
	var h: float = lerpf(b.h0, b.hoch, u)
	var r: float = lerpf(b.r0, b.weit, u)
	var w: float = b.w0 - b.dreht * _anlauf(s)
	var a: Vector2 = achse(h, zeit)
	return Vector3(a.x + cos(w) * r, h, a.y + sin(w) * r) + b.rest * s * exp(-s / 0.22)


func _wurf(b: Bahn, zeit: float) -> Vector3:
	var s: float = zeit - b.los
	var e: float = (1.0 - exp(-b.kh * s)) / b.kh
	var f: float = (1.0 - exp(-b.kv * s)) / b.kv
	var end: float = SCHWER / b.kv
	return Vector3(b.p1.x + b.v1.x * e, b.p1.y + (b.v1.y + end) * f - end * s, b.p1.z + b.v1.z * e)


## Ort auf der Bahn bis zum Aufschlag
func _flug(b: Bahn, zeit: float) -> Vector3:
	return _spirale(b, zeit) if zeit < b.los else _wurf(b, zeit)


## Bahn ab dem Ort p0 mit dem Tempo v0. winkel: wo er bei FAUST steht (99 = frei); auftrieb: Tempo nach oben beim Loslassen begrenzt
func _bahn(ab: float, p0: Vector3, v0: Vector3, weit: float, hoch: float, dreht: float, winkel: float, los: float, kh: float, kv: float, steigt: float = 0.27) -> Bahn:
	var b: Bahn = Bahn.new()
	b.ab = ab
	b.weit = weit
	b.hoch = hoch
	b.steigt = steigt
	b.los = maxf(los, ab + 0.02)
	b.kh = kh
	b.kv = kv
	b.h0 = p0.y
	var o: Vector2 = Vector2(p0.x, p0.z) - achse(p0.y, ab)
	b.r0 = o.length()
	b.w0 = o.angle()
	b.dreht = dreht
	if winkel < 90.0:
		var lauf: float = _anlauf(b.los - ab)
		var um: float = b.w0 - winkel
		b.dreht = (um + TAU * roundf((dreht * lauf - um) / TAU)) / lauf
	b.rest = v0 - (_spirale(b, ab + 0.004) - _spirale(b, ab)) / 0.004
	b.p1 = _spirale(b, b.los)
	b.v1 = (b.p1 - _spirale(b, b.los - 0.02)) / 0.02
	b.v1.y = clampf(b.v1.y, -2.5, 0.8)
	return b


## Sucht den Aufschlag auf dem Wasser
func _aufschlag(b: Bahn, schritt: float = 0.03) -> void:
	var t: float = b.los
	while t < 26.0 and _wurf(b, t).y > _szene._wasser(_wurf(b, t).x, _wurf(b, t).z, t):
		t += schritt
	var a: float = t - schritt
	for i in 6:
		var m: float = (a + t) * 0.5
		var p: Vector3 = _wurf(b, m)
		if p.y > _szene._wasser(p.x, p.z, m):
			a = m
		else:
			t = m
	b.treff = t
	b.p2 = _wurf(b, t)
	b.v2 = (b.p2 - _wurf(b, t - 0.01)) / 0.01


## Treiben nach dem Aufschlag: taucht ein, federt hoch und schwimmt mit den Wellen
func _treibt(b: Bahn, zeit: float, tief: float) -> Vector3:
	var s: float = zeit - b.treff
	var e: float = (1.0 - exp(-2.6 * s)) / 2.6 * 0.45
	var x: float = b.p2.x + b.v2.x * e + 0.10 * s
	var z: float = b.p2.z + b.v2.z * e + 0.06 * s
	var taucht: float = maxf(b.v2.y, -13.0) * 0.8 / 4.6 * exp(-2.9 * s) * sin(4.6 * s)
	return Vector3(x, _szene._wasser(x, z, zeit) + taucht + tief * weich(0.0, 0.5, s), z)


# --- Einrichten (beim ersten Bild, das es braucht) ------------------------------------------------

func _planen() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4711
	var nach_name: Dictionary = {}
	for teil in _floss.teile:
		var n: String = teil["name"]
		if n == "Ballen":
			n = "Ballen_%d" % (int(nach_name.has("Ballen_1")) + int(nach_name.has("Ballen_2")) + 1)
		nach_name[n] = teil
	for teil in _floss.staemme:
		nach_name[teil["name"]] = teil
	for zeile in KOERPER:
		var k: Dictionary = {"nr": float(_koerper.size()), "teile": [], "stamm": (zeile[0][0] as String).get_slice("_", 0) in ["Stamm", "Balken", "Pfosten"]}
		var mitte: Vector3 = Vector3.ZERO
		var masse: float = 0.0
		for n in zeile[0]:
			var teil: Dictionary = nach_name[n]
			mitte += (teil["ruhe"] as Transform3D) * (teil["mitte"] as Vector3) * float(teil["masse"])
			masse += teil["masse"]
			k["teile"].append(teil)
			teil["vergeben"] = true
		k["mitte"] = mitte / masse
		k["masse"] = masse
		k["lose"] = 1.0 if masse < 13.0 else 0.35
		var ab: float = Zeit.RISS + zeile[1]
		var fest: Transform3D = _fest(k, ab)
		var los: float = Zeit.FAUST + 0.02 + 0.16 * rng.randf()
		# Ohne festen Winkel verteilt sich das Tempo, damit sie nicht im Pulk kreisen
		var dreht: float = zeile[4] + (0.0 if zeile[5] < 90.0 else 3.0 * (fposmod(k["nr"] * 0.618, 1.0) - 0.5))
		var weit: float = zeile[2] + 0.7 + 0.35 * maxf(zeile[3] - 10.0, 0.0)
		var bahn: Bahn = _bahn(ab, fest.origin, (_fest(k, ab).origin - _fest(k, ab - 0.01).origin) / 0.01, weit, zeile[3], dreht, zeile[5], los, zeile[7], zeile[8], rng.randf_range(0.17, 0.33))
		_aufschlag(bahn)
		k["bahn"] = bahn
		k["basis"] = fest.basis
		k["taumel"] = zeile[6]
		k["um"] = Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 0.5), rng.randf_range(-1, 1)).normalized()
		if zeile[0][0] == "Rohr_1":     # dreht sich so, dass man es meist von der Seite sieht
			k["um"] = Vector3(-0.64, 0.6, 0.48).normalized()
		k["tief"] = zeile[10]
		k["gross"] = GROSS.get(zeile[0][0], 1.0)
		# Endlage im Wasser: die Achse `oben` auf dem kuerzesten Weg aufrichten
		var ende: Basis = _taumelt(k, 1000.0)
		var oben: Vector3 = (ende * (zeile[9] as Vector3)).normalized()
		k["auf"] = Quaternion(oben, (Vector3.UP * (1.0 if oben.y >= 0.0 else -1.0) + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.14).normalized())
		if zeile[0][0] == "Rohr_1":     # treibt quer zum Blick
			var laengs: Vector3 = Basis(k["auf"]) * ende * Vector3(0, 0, 1)
			k["auf"] = Quaternion(Vector3.UP, wrapf(atan2(-VORN.z, VORN.x) + 0.35 + PI * 0.5 - atan2(-laengs.z, laengs.x), -PI, PI)) * k["auf"]
		_koerper.append(k)
		if masse > 2.0:
			_treffer.append({"zeit": bahn.treff, "ort": bahn.p2, "gross": clampf(pow(masse / 45.0, 0.36), 0.42, 1.45), "nr": _treffer.size(), "rad": 1.0 if (zeile[0][0] as String).begins_with("Rad_") else 0.0})
	# Staemme, die im Wasser bleiben und auseinandertreiben
	for teil in _floss.staemme:
		if not teil.has("vergeben"):
			var i: int = _staemme.size()
			teil["weit"] = rng.randf_range(2.6, 6.5)
			teil["quer"] = Vector2(teil["mitte"].x + rng.randf_range(-0.5, 0.5), teil["mitte"].z * 0.6 + rng.randf_range(-1.6, 1.6)).normalized()
			teil["gier"] = rng.randf_range(0.5, 1.3) * (1.0 if i % 2 == 0 else -0.7)
			teil["baeumt"] = rng.randf_range(0.25, 0.75) * (1.0 if i % 3 > 0 else -1.0)
			_staemme.append(teil)
	_schwaerme(rng)


func _schwaerme(rng: RandomNumberGenerator) -> void:
	var ballen: Array = _koerper.filter(func(k: Dictionary) -> bool: return (k["teile"][0]["name"] as String) in ["Ballen", "Kessel"])
	for i in HALME:
		# Ein paar loesen sich, solange die Hose naeher kommt; der Schwall kommt beim Bersten, danach verlieren die Ballen weiter Stroh
		var art: float = float(i) / HALME
		var ab: float = Zeit.RISS + (-0.05 - 1.15 * pow(rng.randf(), 1.4) if art < 0.20 else (rng.randf_range(0.0, 0.55) if art < 0.72 else rng.randf_range(0.5, 1.45)))
		var quelle: Dictionary = ballen[rng.randi_range(0, ballen.size() - 1)]
		var streu: Vector3 = Vector3(rng.randfn(0, 0.45), rng.randfn(0, 0.35), rng.randfn(0, 0.45))
		var ort: Vector3 = (_ort(quelle, ab) if art < 0.20 or art >= 0.72 else ganz(ab) * _floss.lage(ab) * (MITTE + Vector3(rng.randfn(0, 0.8), rng.randfn(0.3, 0.7), rng.randfn(0, 1.1)))) + streu
		var h: float = 3.0 + 15.0 * pow(rng.randf(), 1.3)
		var weit: float = rng.randf_range(1.8, 4.6) + 0.16 * h + (2.5 * rng.randf() if art > 0.5 else 0.0)
		var b: Bahn = _bahn(ab, ort, Vector3(rng.randf_range(-2, 2), rng.randf_range(0, 4), rng.randf_range(-2, 2)), weit, h, rng.randf_range(3.6, 5.8), 99.0,
			Zeit.FAUST + 0.25 * rng.randf(), rng.randf_range(0.9, 1.9), rng.randf_range(2.2, 5.5), rng.randf_range(0.40, 0.60) if art < 0.20 else rng.randf_range(0.22, 0.42))
		var g: float = rng.randf_range(0.8, 1.5) * (1.35 if art < 0.20 else 1.0)
		if i % 3 == 0:     # mit dem letzten Schwung zum Strand geschleudert
			b.v1 = VORN.rotated(Vector3.UP, rng.randf_range(-0.55, 0.75)) * rng.randf_range(12.0, 34.0) + Vector3.UP * rng.randf_range(0.0, 4.0)
			g *= 0.62
		_halme.append({"bahn": b, "um": _richtung(rng), "taumel": rng.randf_range(4.0, 9.0), "phase": rng.randf() * TAU,
			"gross": Vector3(rng.randf_range(0.55, 1.35), rng.randf_range(0.7, 1.3), 1.0) * g, "farbe": Color(Floss.STROH[rng.randi_range(0, 4)], 0.0)})
	for i in SPLITTER:
		var ab: float = Zeit.RISS + 0.02 + 0.85 * rng.randf()
		var ort: Vector3 = ganz(ab) * _floss.lage(ab) * (MITTE + Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.9, 1.9)))
		var b: Bahn = _bahn(ab, ort, Vector3(rng.randf_range(-6, 6), rng.randf_range(0, 7), rng.randf_range(-6, 6)), rng.randf_range(2.8, 8.0), rng.randf_range(3.5, 14.0), rng.randf_range(3.4, 5.4), 99.0,
			Zeit.FAUST + 0.15 * rng.randf(), rng.randf_range(0.7, 1.3), rng.randf_range(0.3, 0.9))
		_aufschlag(b, 0.08)
		var fern: float = lerpf(0.45, 1.0, weich(12.0, 32.0, b.p2.distance_to(Vector3(0.06, 1.45, 5.4))))
		_splitter.append({"bahn": b, "um": _richtung(rng), "taumel": rng.randf_range(5.0, 11.0), "phase": rng.randf() * TAU,
			"gross": Vector3(rng.randf_range(0.4, 1.5), rng.randf_range(0.6, 1.9), rng.randf_range(0.8, 1.5)) * fern, "farbe": Floss.HOLZ[rng.randi_range(0, 3)]})
	for i in STAUB:
		var ab: float = Zeit.RISS + 0.02 + 0.75 * rng.randf()
		var ort: Vector3 = ganz(ab) * _floss.lage(ab) * (MITTE + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.0, 1.2), rng.randf_range(-1.2, 1.2)))
		_staub.append({"bahn": _bahn(ab, ort, Vector3.UP * 2.0, rng.randf_range(2.0, 7.5), rng.randf_range(2.5, 14.0), rng.randf_range(2.6, 6.0), 99.0, Zeit.FAUST + 0.1, 1.6, 7.0), "eigen": rng.randf(), "gross": rng.randf_range(1.5, 2.6)})
	# Stroh nah vor der Kamera (um 18,5 s bei (0.06, 1.45, 5.4), Blick nach (-1.41, 0.15, -1.95)); rechts steht sie, dort faellt nichts
	var blick: Vector3 = Vector3(-0.586, 0.0, -0.810)
	var quer: Vector3 = Vector3(0.810, 0.0, -0.586)
	for i in NAH:
		var d: float = 1.3 + 8.0 * pow(rng.randf(), 1.5)
		var x: float = rng.randf_range(-0.64, 0.10) * d
		var p: Vector3 = Vector3(0.06, 1.45 + 0.46 * d + 0.15, 5.4) + blick * d + quer * x
		_nah.append({"ab": rng.randf_range(17.55, 19.4) - 0.09 * d, "ort": p, "sinkt": rng.randf_range(0.95, 1.7) + 0.10 * d, "um": _richtung(rng), "taumel": rng.randf_range(1.5, 5.0),
			"phase": rng.randf() * TAU, "gross": rng.randf_range(0.8, 1.35) * (1.0 + 0.10 * d), "farbe": Color(Floss.STROH[rng.randi_range(0, 3)], 0.0)})


static func _richtung(rng: RandomNumberGenerator) -> Vector3:
	return Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()


# --- Bild -----------------------------------------------------------------------------------------

func stellen(zeit: float) -> void:
	_tuch(zeit)
	var an: bool = zeit > 14.0
	for name in _netze:
		_netze[name].visible = an
	var einzeln: bool = zeit > BIRST
	_floss.rumpf.visible = not einzeln
	for teil in _floss.staemme:
		teil["knoten"].visible = einzeln
	if not an:
		for teil in _floss.teile:
			teil["knoten"].transform = teil["ruhe"]
		return
	if _koerper.is_empty():
		_planen()
	var heim: Transform3D = _floss.floss.transform.affine_inverse()
	for k in _koerper:
		var lage: Transform3D = heim * _lage(k, zeit) * Transform3D(Basis(), -(k["mitte"] as Vector3))
		for teil in k["teile"]:
			teil["knoten"].transform = lage * teil["ruhe"]
	if einzeln:
		for teil in _staemme:
			teil["knoten"].transform = heim * _stamm(teil, zeit)
	_schwarm_stellen("halme", _halme, zeit)
	_schwarm_stellen("splitter", _splitter, zeit)
	_staub_stellen(zeit)
	_nah_stellen(zeit)
	_wasser_stellen(zeit)


## Fahne und Gebiss: im Wind weiter und schneller (die Phase ist der aufsummierte Wind)
func _tuch(zeit: float) -> void:
	if _tuecher.is_empty():
		for teil in _floss.teile:
			if teil["name"] in ["Fahne", "Gebiss"]:
				_tuecher.append([teil["knoten"].material_override, 0.16 if teil["name"] == "Fahne" else 0.07, 3.0 if teil["name"] == "Fahne" else 0.0, 0.26 if teil["name"] == "Fahne" else 0.20])
	var u: float = clampf((zeit - 11.3) / 2.7, 0.0, 1.0)
	var summe: float = 2.7 * (u * u * u - 0.5 * u * u * u * u) + maxf(zeit - 14.0, 0.0)
	var stark: float = 0.6 * weich(11.3, 14.0, zeit) + 0.4 * weich(14.2, 15.4, zeit)
	stark *= 1.0 - 0.7 * weich(18.0, 19.0, zeit)
	for t in _tuecher:
		t[0].set_shader_parameter("schlag", t[1] + t[3] * stark)
		t[0].set_shader_parameter("eigen", t[2] + 7.5 * summe)


func _ort(k: Dictionary, zeit: float) -> Vector3:
	var b: Bahn = k["bahn"]
	if zeit < b.ab:
		return _fest(k, zeit).origin
	return _flug(b, zeit) if zeit < b.treff else _treibt(b, zeit, k["tief"])


## Drehung im Flug; im Wasser laeuft sie aus
func _taumelt(k: Dictionary, zeit: float) -> Basis:
	var b: Bahn = k["bahn"]
	var s: float = _anlauf(minf(zeit, b.treff) - b.ab)
	if zeit > b.treff:
		s += (1.0 - exp(-5.0 * (zeit - b.treff))) / 5.0
	return Basis(k["um"], k["taumel"] * s) * (k["basis"] as Basis)


func _lage(k: Dictionary, zeit: float) -> Transform3D:
	var b: Bahn = k["bahn"]
	if zeit < b.ab:
		return _fest(k, zeit)
	var dreh: Basis = _taumelt(k, zeit)
	if zeit > b.treff:
		var s: float = zeit - b.treff
		var i: float = k["nr"]
		dreh = Basis(Quaternion.IDENTITY.slerp(k["auf"], weich(0.0, 0.9, s))) * dreh
		dreh = Basis.from_euler(Vector3(sin(zeit * 2.1 + i), 0.25 * s, sin(zeit * 1.7 + i * 2.0)) * 0.09 * weich(0.3, 1.2, s)) * dreh
	return Transform3D(dreh.scaled(Vector3.ONE * lerpf(1.0, k["gross"], weich(0.0, 0.7, zeit - b.ab))), _ort(k, zeit))


## Stamm im Wasser: treibt vom Bersten an nach aussen, baeumt sich einmal auf und legt sich schraeg
func _stamm(teil: Dictionary, zeit: float) -> Transform3D:
	var s: float = zeit - BIRST
	var c: Vector3 = teil["mitte"]
	var jetzt: Transform3D = _floss.lage(zeit)
	var weg: float = 1.0 - (1.0 + s / 0.55) * exp(-s / 0.55)
	var ort: Vector3 = jetzt * (c + Vector3(teil["quer"].x, 0, teil["quer"].y) * teil["weit"] * weg)
	ort.y = lerpf(ort.y, _szene._wasser(ort.x, ort.z, zeit) + 0.02, weich(0.0, 0.6, s)) + 0.9 * absf(teil["baeumt"]) * sin(minf(s / 1.3, 1.0) * PI)
	var kippt: float = teil["baeumt"] * sin(minf(s / 1.5, 1.0) * PI) + 0.05 * sin(zeit * 1.9 + c.x * 3.0) * weich(1.0, 2.0, s)
	return Transform3D(Basis(Vector3.UP, teil["gier"] * weg) * jetzt.basis * Basis(Vector3.RIGHT, kippt), ort) * Transform3D(Basis(), -c)


func _schwarm_stellen(name: String, liste: Array[Dictionary], zeit: float) -> void:
	var mm: MultiMesh = _netze[name].multimesh
	var n: int = 0
	for h in liste:
		var b: Bahn = h["bahn"]
		if zeit <= b.ab:
			continue
		var p: Vector3 = _flug(b, minf(zeit, b.treff))
		var spiegel: float = _szene._wasser(p.x, p.z, zeit) + 0.02 if p.y < 0.4 else -1.0
		var g: float = maxf(weich(0.0, 0.12, zeit - b.ab), 0.01)
		var um: Vector3 = h["um"]
		var dreh: Basis = Basis(um, h["phase"] + h["taumel"] * zeit) if p.y > spiegel else Basis(Vector3.UP, h["phase"]) * Basis(Vector3.RIGHT, 1.45)
		mm.set_instance_transform(n, Transform3D(dreh.scaled_local((h["gross"] as Vector3) * g), Vector3(p.x, maxf(p.y, spiegel), p.z)))
		mm.set_instance_color(n, h["farbe"])
		n += 1
	mm.visible_instance_count = n


func _staub_stellen(zeit: float) -> void:
	var mm: MultiMesh = _netze["staub"].multimesh
	var n: int = 0
	for h in _staub:
		var b: Bahn = h["bahn"]
		var s: float = zeit - b.ab
		if s <= 0.0 or zeit > Zeit.FAUST + 1.2:
			continue
		var p: Vector3 = _flug(b, zeit)
		var a: Vector2 = achse(p.y, zeit)
		var davor: float = weich(-1.5, 1.5, Vector3(p.x - a.x, 0, p.z - a.y).dot(VORN))
		var da: float = weich(0.0, 0.15, s) * (1.0 - weich(0.5, 1.5, s)) * (1.0 - weich(0.1, 1.1, zeit - Zeit.FAUST)) * davor
		mm.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * h["gross"] * (1.0 + 1.3 * s)), p))
		mm.set_instance_custom_data(n, Color(da, h["eigen"], s, lerpf(1.0, 0.55, Zeit.dunkel(zeit))))
		n += 1
	mm.visible_instance_count = n


func _nah_stellen(zeit: float) -> void:
	var mm: MultiMesh = _netze["nah"].multimesh
	var n: int = 0
	for h in _nah:
		var s: float = zeit - h["ab"]
		if s <= 0.0:
			continue
		var w: float = h["phase"] + zeit * 2.6
		var p: Vector3 = h["ort"] + Vector3(0.09 * sin(w) - 0.10 * s, -h["sinkt"] * s + 0.03 * sin(w * 2.0), 0.08 * cos(w * 0.8) + 0.16 * s)
		if p.y < -0.05:
			continue
		var dreh: Basis = Basis(h["um"], h["phase"] + h["taumel"] * zeit + 0.6 * sin(w))
		mm.set_instance_transform(n, Transform3D(dreh.scaled(Vector3.ONE * h["gross"]), p))
		mm.set_instance_color(n, h["farbe"])
		n += 1
	mm.visible_instance_count = n


## Fontaenen, Schaumringe und Tropfen der Aufschlaege
func _wasser_stellen(zeit: float) -> void:
	var saeule: MultiMesh = _netze["fontaene"].multimesh
	var ring: MultiMesh = _netze["ring"].multimesh
	var tropfen: MultiMesh = _netze["tropfen"].multimesh
	var hell: float = lerpf(1.0, 0.62, Zeit.dunkel(zeit))
	var a: int = 0
	var r: int = 0
	var t: int = 0
	for f in _treffer:
		var s: float = zeit - f["zeit"] + 0.07     # die Unterkante trifft vor der Mitte auf
		if s <= 0.0:
			continue
		var g: float = f["gross"]
		var wo: Vector3 = f["ort"]
		wo.y = _szene._wasser(wo.x, wo.z, zeit)
		var dauer: float = 0.85 + 0.45 * g
		if s < dauer:
			saeule.set_instance_transform(a, Transform3D(Basis().scaled(Vector3(3.4 * g * lerpf(1.0, 1.7, f["rad"]), 5.2 * g, 1.0)), wo))
			saeule.set_instance_custom_data(a, Color(s / dauer, fposmod(f["nr"] * 0.618, 1.0), hell, f["rad"]))
			a += 1
		var halb: float = g * (0.8 + 3.2 * (1.0 - exp(-s * 1.4)))
		ring.set_instance_transform(r, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3(2.0 * halb, 1.0, 2.0 * halb)), wo + Vector3.UP * 0.05))
		ring.set_instance_custom_data(r, Color(s, fposmod(f["nr"] * 0.618, 1.0), hell, f["rad"] * weich(0.30, 0.45, s)))
		r += 1
		if s < 1.5:
			for i in TROPFEN_JE:
				var nr: int = int(f["nr"]) * TROPFEN_JE + i
				var w: float = TAU * _zufall(nr, 1.0)
				var v: Vector3 = Vector3(cos(w), 0, sin(w)) * lerpf(0.8, 4.2, _zufall(nr, 2.0)) * sqrt(g) + Vector3.UP * lerpf(4.0, 9.5, _zufall(nr, 3.0)) * sqrt(g)
				var p: Vector3 = wo + v * s + Vector3.DOWN * 0.5 * SCHWER * s * s
				if p.y < wo.y:
					continue
				var lauf: Vector3 = (v + Vector3.DOWN * SCHWER * s).normalized()
				var quer: Vector3 = lauf.cross(Vector3.UP if absf(lauf.y) < 0.98 else Vector3.RIGHT).normalized()
				tropfen.set_instance_transform(t, Transform3D(Basis(lauf, quer.cross(lauf), quer).scaled_local(Vector3.ONE * lerpf(0.022, 0.075, pow(_zufall(nr, 4.0), 2.0)) * g), p))
				tropfen.set_instance_custom_data(t, Color(2.6, 0.85 * hell, 0.0, 0.85))
				t += 1
	saeule.visible_instance_count = a
	ring.visible_instance_count = r
	tropfen.visible_instance_count = t


static func _zufall(i: int, k: float) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)
