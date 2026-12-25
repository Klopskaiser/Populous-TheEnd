extends RefCounted

## Trailer Nr. 6: die Dampfpanzerkolonne. Sie steht nach dem Feuerstoss im Dampf hinter der Drachenmaid bereit, stoesst auf ihren Fingerzeig
## los und rollt an ihr vorbei ueber die Kamera; das Schwarz unter dem ersten Panzer ist das Ende der Einstellung. Modelle aus panzer_nah.py,
## Triebwerk nach tools/fahrzeuge/LIESMICH.md. Alles haengt nur an der Bildzeit: ein Ballen Rauch weiss, wo sein Schornstein bei der Geburt war.

const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const Werkplatz: GDScript = preload("res://tools/trailer/werkplatz.gd")
const DA: float = 17.36
## Anfahren: Beginn, Dauer bis zum vollen Tempo (m/s)
const LOS: float = 18.775
const RUCK: float = 1.1
const TEMPO: float = 4.0
## Ab hier ist das Bild schwarz.
const SCHWARZ: float = LOS + 5.02
const ART: Dictionary = {
	"kanone": {"datei": "tank_cannon_near.glb", "rad": {"Wheel_FL": 0.725, "Wheel_FR": 0.725, "Wheel_RL": 0.725, "Wheel_RR": 0.725}, "antrieb": 0.725, "anteil": 0.5417, "pleuel": 0.28,
		"riemen": 3.5478, "duesen": [Vector3(0.95, 0.95, 0.45), Vector3(-0.95, 0.95, 0.45)], "halb": 1.75},
	"bolzen": {"datei": "tank_crossbow_near.glb", "rad": {"Wheel_FL": 0.90, "Wheel_FR": 0.90, "Wheel_RL": 0.35, "Wheel_RR": 0.35}, "antrieb": 0.90, "anteil": 0.5455, "pleuel": 0.24,
		"riemen": 3.2986, "duesen": [Vector3(-0.90, 0.95, -0.35), Vector3(0.75, 0.50, -0.9)], "halb": 1.5},
	"werfer": {"datei": "bolt_thrower_near.glb", "rad": {"Wheel_FL": 0.28, "Wheel_FR": 0.28, "Wheel_RL": 0.28, "Wheel_RR": 0.28}, "duesen": [], "halb": 1.0},
}
## Art, Bahn x, Mitte z vor dem Anfahren, Verzug beim Anfahren (s)
const PANZER: Array = [
	["kanone", 2.35, -14.75, 0.0], ["bolzen", -3.4, -16.6, 0.10], ["kanone", -7.6, -18.6, 0.22], ["bolzen", 6.8, -19.5, 0.15],
	["bolzen", 2.1, -23.6, 0.30], ["kanone", -3.8, -24.4, 0.35], ["bolzen", -8.4, -27.0, 0.45], ["kanone", 6.4, -27.8, 0.40],
	["werfer", -0.95, -17.3, 0.20], ["werfer", 0.15, -21.6, 0.30],
]
## Techniker im Laufschritt: Bahn x, Anfang z, Verzug, Hautton, schiebt (den Bolzenwerfer davor).
const LAEUFER: Array = [
	[0.55, -16.4, 0.45, 2, false], [4.45, -14.2, 0.12, 2, false], [-5.5, -15.2, 0.12, 1, false], [-5.0, -18.4, 0.36, 3, false],
	[-5.7, -20.6, 0.42, 0, false], [4.6, -17.6, 0.30, 1, false], [-0.65, -19.2, 0.20, 0, true], [-1.25, -19.2, 0.20, 1, true], [0.15, -23.5, 0.30, 2, true],
]
## Laufschritt: Dauer eines Doppelschritts (s), Anteil am Boden, Aufsetzen vor der Huefte (m)
const SCHRITT: float = 0.70
const STAND: float = 0.32
const VORN: float = 0.36

var _szene: SceneTree = null
var _boden: float = 2.0
var _wagen: Array = []
var _leute: Array = []
var _ballen: Array = []
var _lampen: Array = []
var _vorhang: Array = []
var _schleier: Array = []


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	if szene._bilder.max() / szene.FPS < DA:
		return
	_boden = szene._boden(0.0, 0.0)
	var vorlagen: Dictionary = {}
	for art in ART:
		vorlagen[art] = _vorlage("trailer/modelle/" + ART[art]["datei"])
	for i in PANZER.size():
		_wagen.append(_aufbauen(vorlagen[PANZER[i][0]], PANZER[i], i))
	for art in vorlagen:
		vorlagen[art].free()
	var mann: Node3D = Figuren.laden("nah/techniker.glb")
	Figuren.hose(mann)
	var fern: Node3D = _leicht(mann)
	Figuren.stufen(mann)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 61
	for l in LAEUFER:
		var m: Dictionary = Werkplatz.new()._mann(szene._buehne, mann if l == LAEUFER[0] else fern, Transform3D(), rng, l[3])
		m["plan"] = l
		for n in ["Hammer", "Hammer_Stiel"]:
			m["figur"].find_child(n, true, false).visible = not l[4]
		_leute.append(m)
	mann.free()
	fern.free()
	_dampf()


func _vorlage(pfad: String) -> Node3D:
	var v: Node3D = Figuren.laden(pfad)
	Figuren.stufen(v)
	# dunkler als im Spiel: Russ und Teer, dafuer glueht die Feuerung
	for mi: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.mesh.surface_get_material(i)
			if mat.resource_name in ["holz", "holz_glatt", "bohlenscheibe", "rad"]:
				mat.albedo_color = Color(0.50, 0.44, 0.42)
			elif mat.resource_name == "glut":
				mat.emission_texture = null
				mat.emission = Color(1.0, 0.27, 0.03)
				mat.emission_energy_multiplier = 8.0
			elif mat.resource_name in ["eisen", "eisenband", "staebe", "kessel"]:
				mat.roughness = 0.60
				mat.metallic_specular = 0.30
	return v


## Figur mit rund einem Zehntel der Punkte: jedes Netz wird je Bild von den Knochen verformt, auch wenn man es nur klein sieht.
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
					if voll.size() * 0.1 < stufen.get_surface_lod_indices(0, n).size() or a[Mesh.ARRAY_INDEX] == voll:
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


func _aufbauen(vorlage: Node3D, plan: Array, nr: int) -> Dictionary:
	var knoten: Node3D = vorlage.duplicate()
	_szene._buehne.add_child(knoten)
	var art: Dictionary = ART[plan[0]]
	var w: Dictionary = {"knoten": knoten, "art": art, "plan": plan, "eigen": nr * 3.7, "schlote": [], "teile": {}}
	for n in ["Flywheel", "Pulley", "PulleyDrive", "Piston", "ConRod", "Belt", "Flag"]:
		var teil: Node3D = knoten.find_child(n, true, false)
		w["teile"][n] = [teil, teil.transform if teil != null else Transform3D()]
	for n in art["rad"]:
		w["teile"][n] = [knoten.find_child(n, true, false), knoten.find_child(n, true, false).transform]
	for s: Node3D in knoten.find_children("Chimney*", "Node3D", true, false):
		w["schlote"].append(s.position)
	# Schatten nur von den grossen Teilen
	for mi: MeshInstance3D in knoten.find_children("*", "MeshInstance3D", true, false):
		if not (mi.name in ["Body", "TurretBody", "Barrel", "Elevation"] or mi.name.begins_with("Wheel")):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var riemen: BaseMaterial3D = w["teile"]["Belt"][0].mesh.surface_get_material(0).duplicate()
	w["teile"]["Belt"][0].set_surface_override_material(0, riemen)
	w["riemen"] = riemen
	w["fahne"] = _szene._stoff("panzer_fahne", {"farbe": Werkplatz.STAMM, "eigen": nr * 2.1})
	w["teile"]["Flag"][0].material_override = w["fahne"]
	w["teile"]["Flag"][0].extra_cull_margin = 0.5
	if art.has("anteil"):
		# der Boden des Rumpfs ist schwarz
		var platte: BoxMesh = BoxMesh.new()
		platte.size = Vector3(1.20, 0.03, 2.7)
		var teer: StandardMaterial3D = StandardMaterial3D.new()
		teer.albedo_color = Color(0.006, 0.005, 0.005)
		teer.roughness = 1.0
		var inst: MeshInstance3D = MeshInstance3D.new()
		inst.mesh = platte
		inst.material_override = teer
		inst.position = Vector3(0, 0.288 if plan[0] == "kanone" else 0.236, -0.14)
		knoten.add_child(inst)
	return w


## Weg (m) und Tempo (m/s) nach dem Anfahren.
static func _weg(t: float) -> Vector2:
	var u: float = clampf((t - LOS) / RUCK, 0.0, 1.0)
	return Vector2(TEMPO * RUCK * (u * u * u - 0.5 * u * u * u * u) + TEMPO * maxf(t - LOS - RUCK, 0.0), TEMPO * u * u * (3.0 - 2.0 * u))


## Lage eines Wagens zur Zeit t: er wippt ueber das Pflaster, die Maschine ruettelt, beim Anfahren geht der Bug hoch.
func _lage(w: Dictionary, t: float) -> Transform3D:
	var plan: Array = w["plan"]
	var g: Vector2 = _weg(t - plan[3])
	var e: float = w["eigen"]
	var s: float = g.x
	var fahrt: float = g.y / TEMPO
	var nick: float = 0.0045 * sin(s * 2.1 + e) + 0.0035 * sin(s * 4.7 + e * 2.0) - 0.030 * fahrt * (1.0 - fahrt) * 4.0 * 0.6
	var roll: float = 0.0055 * sin(s * 1.6 + e * 3.0) + 0.0030 * sin(s * 5.3 + e)
	var hoch: float = 0.007 * sin(s * 3.3 + e) * fahrt + 0.004 * sin(s * 7.9 + e * 1.7) * fahrt
	var ruettelt: float = lerpf(0.0011, 0.0020, fahrt)
	nick += ruettelt * sin(t * 61.0 + e)
	roll += ruettelt * sin(t * 47.0 + e * 2.0)
	return Transform3D(Basis.from_euler(Vector3(nick, 0.012 * sin(s * 0.35 + e), roll)), Vector3(plan[1] + 0.05 * sin(s * 0.3 + e), _boden + hoch, plan[2] + s))


func _fahren(w: Dictionary, zeit: float) -> void:
	w["knoten"].transform = _lage(w, zeit)
	var g: Vector2 = _weg(zeit - w["plan"][3])
	var art: Dictionary = w["art"]
	var teile: Dictionary = w["teile"]
	for n in art["rad"]:
		teile[n][0].transform = teile[n][1] * Transform3D(Basis(Vector3.RIGHT, fposmod(g.x / art["rad"][n] + w["eigen"], TAU)), Vector3.ZERO)
	w["fahne"].set_shader_parameter("zug", g.y / TEMPO)
	if not art.has("anteil"):
		return
	var t: float = g.x / art["antrieb"] / art["anteil"] + w["eigen"]
	for n in ["Flywheel", "Pulley", "PulleyDrive"]:
		teile[n][0].transform = teile[n][1] * Transform3D(Basis(Vector3.RIGHT, fposmod(t * (art["anteil"] if n == "PulleyDrive" else 1.0), TAU)), Vector3.ZERO)
	var l: float = art["pleuel"]
	var rs: float = 0.06 * sin(t)
	teile["Piston"][0].position = teile["Piston"][1].origin - Vector3(0, 0, 0.06 * (1.0 - cos(t)) + l - sqrt(l * l - rs * rs))
	teile["ConRod"][0].position = teile["ConRod"][1].origin + Vector3(0, -rs, 0.06 * (cos(t) - 1.0))
	teile["ConRod"][0].rotation.x = -asin(rs / l)
	w["riemen"].uv1_offset = Vector3(0, fposmod(-t / TAU * art["riemen"], 1.0), 0)


## Alle Ballen: Rauch aus den Schornsteinen und Dampf, den die Zylinder seitlich ueber den Boden stossen.
func _dampf() -> void:
	for nr in _wagen.size():
		var w: Dictionary = _wagen[nr]
		var schlote: Array = w["schlote"]
		var gross: bool = w["art"].has("anteil")
		var zahl: int = 18 if gross else 8
		for i in zahl:
			_ballen.append({"inst": _quad(nr * 5.3 + i * 1.31, 0.9, 1.2, {}), "wagen": w, "ort": schlote[i % schlote.size()], "teil": float(i) / zahl, "lebt": 4.0, "art": 0,
				"eigen": nr * 7.1 + i, "kraft": 1.0 if gross else 0.6})
		for i in 8 * w["art"]["duesen"].size():
			var d: Vector3 = w["art"]["duesen"][i % 2]
			_ballen.append({"inst": _quad(nr * 3.9 + i * 2.17, 0.35, 0.6, {"ton": Vector3(0.011, 0.008, 0.008), "glut": Vector3(0.085, 0.024, 0.007), "saum": Vector3(0.022, 0.030, 0.060)}), "wagen": w, "ort": d,
				"teil": i / 16.0, "lebt": 2.6, "art": 1, "eigen": nr * 5.7 + i * 1.9, "kraft": 1.0})
		if gross:       # quillt unter dem Bug hervor und rollt vor dem Panzer her
			for i in 18:
				_ballen.append({"inst": _quad(nr * 2.3 + i * 1.77, 0.15 if nr == 0 else 0.30, 0.26 if nr == 0 else 0.45, {"ton": Vector3(0.010, 0.007, 0.007), "glut": Vector3(0.115, 0.034, 0.010), "saum": Vector3(0.034, 0.046, 0.085)}), "wagen": w,
					"ort": Vector3(sin(i * 2.4 + nr) * 1.45, 0.18, w["art"]["halb"] - 0.3), "teil": fposmod(i * 0.618, 1.0), "lebt": 1.7, "art": 2, "eigen": nr * 4.3 + i * 2.3, "kraft": 1.0})
	# Rauch vor dem Lavafall am Berg: er stuende sonst als Flamme an ihrer Huefte
	for i in 4:
		_schleier.append(_szene._setzen(QuadMesh.new(), _szene._stoff("qualm", {"eigen": 50.0 + i * 3.3, "weich": 2.0, "nahtod": 3.0, "kraft": 0.95, "dreh": i * 1.7}), Vector3.ZERO))
		_schleier[i].extra_cull_margin = 10.0
	# zuletzt huellt der Dampf unter dem ersten Panzer die Kamera ein
	for i in 5:
		_vorhang.append(_quad(i * 4.4, 0.05, 0.12, {"ton": Vector3(0.0012, 0.0010, 0.0010), "glut": Vector3.ZERO, "saum": Vector3.ZERO}))
	var deckt: StandardMaterial3D = StandardMaterial3D.new()
	deckt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	deckt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	deckt.no_depth_test = true
	deckt.disable_fog = true
	deckt.render_priority = 100
	_vorhang.append(_szene._setzen(QuadMesh.new(), deckt, Vector3.ZERO))


func _quad(eigen: float, weich: float, nahtod: float, werte: Dictionary) -> MeshInstance3D:
	werte.merge({"eigen": eigen, "weich": weich, "nahtod": nahtod})
	var b: MeshInstance3D = _szene._setzen(QuadMesh.new(), _szene._stoff("panzer_qualm", werte), Vector3.ZERO)
	b.extra_cull_margin = 8.0
	return b


func _rauchen(zeit: float) -> void:
	for b in _ballen:
		var lebt: float = b["lebt"]
		var a: float = fposmod(b["teil"] + zeit / lebt, 1.0)
		var geboren: float = zeit - a * lebt
		var w: Dictionary = b["wagen"]
		var lage: Transform3D = _lage(w, geboren)
		var e: float = b["eigen"]
		var fahrt: float = _weg(geboren - w["plan"][3]).y / TEMPO
		# auf den Fingerzeig stossen alle los
		var stoss: float = smoothstep(LOS - 0.35, LOS - 0.05, geboren) * (1.0 - smoothstep(LOS + 0.8, LOS + 2.2, geboren))
		var inst: MeshInstance3D = b["inst"]
		var g: float
		var kraft: float
		if b["art"] == 0:
			var s: float = (0.95 + 0.45 * fahrt + 0.85 * stoss) * b["kraft"] * (0.85 + 0.15 * sin(e * 7.0))
			var alter: float = a * lebt
			inst.position = lage * b["ort"] + Vector3(1.15 * pow(alter, 1.35) + 0.35 * sin(e * 5.0) * alter, (1.9 + 1.5 * stoss) * pow(alter, 0.72) + 0.25 * sin(e * 3.0) * alter, 0.35 * alter)
			g = (0.55 + 1.70 * pow(alter, 0.80)) * s
			kraft = 0.98 * smoothstep(0.0, 0.02, a) * pow(1.0 - a, 0.55) * smoothstep(DA - 0.05, DA + 0.5, zeit)     # der Rauch springt nicht vor den Mond
			# frisch aus dem Schlot ist er noch von der Feuerung durchgluht
			inst.material_override.set_shader_parameter("glut", Vector3(0.034, 0.009, 0.003) + Vector3(0.65, 0.14, 0.020) * exp(-alter * 3.6) * (0.35 + 0.65 * maxf(fahrt, stoss)))
		elif b["art"] == 2:
			var alter: float = a * lebt
			inst.position = lage * b["ort"] + Vector3(0.45 * alter + 0.25 * sin(e * 4.0) * alter, 0.10 * alter + 0.12 * alter * alter, (1.2 + 6.2 * fahrt + 1.0 * stoss) * (1.0 - exp(-alter * 1.1)) / 1.1)
			g = (0.60 + 0.95 * pow(alter, 0.7)) * (0.75 + 0.25 * fahrt + 0.5 * stoss)
			kraft = 0.86 * smoothstep(0.0, 0.10, a) * pow(1.0 - a, 0.9)
			if is_same(w, _wagen[0]):       # dicht vor der Linse schwarz statt neblig
				var hell: float = 1.0 - 0.68 * smoothstep(LOS + 3.75, LOS + 4.2, zeit)
				kraft *= 1.0 - 0.95 * smoothstep(LOS + 3.8, LOS + 4.35, zeit)       # weg, bevor der Bug hindurchstoesst
				inst.material_override.set_shader_parameter("glut", Vector3(0.115, 0.034, 0.010) * hell)
				inst.material_override.set_shader_parameter("saum", Vector3(0.034, 0.046, 0.085) * hell)
				inst.material_override.set_shader_parameter("ton", Vector3(0.010, 0.007, 0.007) * hell)
		else:
			var quer: float = signf(b["ort"].x)
			var alter: float = a * lebt
			var s: float = 0.95 + 0.30 * fahrt + 0.7 * stoss
			inst.position = lage * b["ort"] + Vector3(quer * 1.35 * (1.0 - exp(-alter * 2.2)) * (0.6 + 0.5 * s) + 0.35 * alter, -0.45 * (1.0 - exp(-alter * 3.0)) + 0.16 * alter * alter, 0.9 * alter * (0.3 + s) + 0.3 * sin(e * 4.0) * alter)
			g = (0.35 + 1.35 * pow(alter, 0.7)) * s
			kraft = 0.93 * smoothstep(0.0, 0.06, a) * pow(1.0 - a, 1.1)
		# In der Gasse zwischen den beiden vorderen Panzern bleibt der Bolzenwerfer zu sehen
		if b["art"] > 0 and ((is_same(w, _wagen[0]) and b["ort"].x < 0.0) or (is_same(w, _wagen[1]) and b["ort"].x > 0.0)):
			kraft *= 0.45
		inst.scale = Vector3(g * 1.1, g, 1.0)
		var m: ShaderMaterial = inst.material_override
		m.set_shader_parameter("kraft", kraft)
		m.set_shader_parameter("dreh", e + a * 2.0 * signf(sin(e * 9.0)))


## Der letzte Vorhang haengt vor der Kamera: erst ziehen Ballen herein, dann ist es schwarz.
func _verhuellen(zeit: float) -> void:
	var k: Transform3D = _szene._kamera.transform
	for i in _vorhang.size():
		var q: MeshInstance3D = _vorhang[i]
		q.visible = zeit > LOS + 4.5
		if i < _vorhang.size() - 1:
			var von: float = LOS + 4.53 + 0.09 * i
			var a: float = clampf((zeit - von) / 0.42, 0.0, 1.0)
			var g: float = lerpf(0.35, 1.5, a)
			q.position = k * Vector3([-0.34, 0.36, -0.10, 0.18, 0.0][i] * (1.0 - 0.7 * a), lerpf(-0.42, [-0.05, 0.0, 0.10, -0.04, 0.02][i], a), -0.62 - 0.02 * i)
			q.scale = Vector3(g * 1.3, g, 1.0)
			q.material_override.set_shader_parameter("kraft", 0.7 * smoothstep(0.0, 0.5, a))
			q.material_override.set_shader_parameter("dreh", i * 2.0 + a)
		else:
			q.transform = Transform3D(k.basis.scaled_local(Vector3(2, 2, 1)), k * Vector3(0, 0, -0.3))
			q.material_override.albedo_color = Color(0, 0, 0, smoothstep(LOS + 4.72, SCHWARZ, zeit))


func stellen(zeit: float) -> void:
	if _wagen.is_empty():
		return
	var da: bool = zeit >= DA
	for w in _wagen:
		w["knoten"].visible = da
		if da:
			_fahren(w, zeit)
	for m in _leute:
		m["figur"].visible = da
		if da:
			_laufen(m, zeit)
	for b in _ballen:
		b["inst"].visible = da
	for i in _schleier.size():
		_schleier[i].visible = da
		_schleier[i].position = Vector3(-17.5 + 1.2 * i, 7.0 + 2.6 * i, -31.0) + Vector3(0.45, 0.30, 0.0) * (zeit - DA - 3.0)
		_schleier[i].scale = Vector3(8.5, 7.5, 1.0)
	if da:
		_rauchen(zeit)
	_verhuellen(zeit)


## Laufschritt aus Fusswegen: am Boden bleibt der Ballen liegen, waehrend der Koerper darueber wegzieht; dazwischen schwingt das Bein durch.
func _laufen(m: Dictionary, zeit: float) -> void:
	var plan: Array = m["plan"]
	var g: Vector2 = _weg(zeit - plan[2])
	m["figur"].position = Vector3(plan[0], _boden, plan[1] + g.x)
	laufschritt(m, g, zeit, plan[4])


## Haltung nach der Strecke g.x (m) beim Tempo g.y (m/s); aus dem Stand waechst sie in den Lauf.
static func laufschritt(m: Dictionary, g: Vector2, zeit: float, schiebt: bool) -> void:
	var lauf: float = smoothstep(0.0, 0.7, g.y / TEMPO)
	var k: Skeleton3D = m["knochen"]
	var sp: AnimationPlayer = m["spieler"]
	k.reset_bone_poses()
	sp.play("idle")
	sp.seek(fposmod(zeit * 0.7 + m["eigen"], sp.current_animation_length), true)
	sp.pause()
	if lauf <= 0.0:
		return
	var weite: float = TEMPO * SCHRITT
	var p: float = fposmod(g.x / weite + m["eigen"], 1.0)
	# Koerper: am tiefsten in der Mitte des Stands, am hoechsten im Flug
	var tief: float = cos((p - STAND * 0.55) * 2.0 * TAU)
	var h: int = k.find_bone("hips")
	k.set_bone_pose_position(h, k.get_bone_rest(h).origin + Vector3(0.012 * sin(p * TAU), -0.055 - 0.032 * tief, 0.0) * lauf)
	var dreh: float = cos((p - 0.02) * TAU)
	k.set_bone_pose_rotation(h, k.get_bone_rest(h).basis.get_rotation_quaternion() * Quaternion.from_euler(Vector3(0.13, 0.11 * dreh, 0.035 * sin(p * TAU)) * lauf))
	_drehen(k, "spine", -0.12 * dreh * lauf, 0.05 * lauf)
	_drehen(k, "chest", -0.16 * dreh * lauf, 0.05 * lauf)
	_drehen(k, "neck", 0.08 * dreh * lauf, -0.10 * lauf)
	_drehen(k, "head", 0.08 * dreh * lauf, -0.08 * lauf)
	var vorn: float = 0.0
	var hinten: float = 0.0
	for s in [1.0, -1.0]:
		var seite: String = ".L" if s > 0.0 else ".R"
		var f: Array = _fuss(fposmod(p + (0.0 if s > 0.0 else 0.5), 1.0))
		var knoechel: Vector3 = Vector3(s * 0.075, f[0].y, f[0].x)
		var huefte: Vector3 = k.get_bone_global_pose(k.find_bone("thigh" + seite)).origin
		knoechel = Vector3(huefte.x, 0.08, 0.0).lerp(knoechel, lauf)
		var knie: Vector3 = _gelenk(huefte, knoechel, 0.415, 0.419, Vector3(s * 0.10, 0.0, 1.0))
		_richten(k, "thigh" + seite, knie - huefte)
		_richten(k, "shin" + seite, knoechel - k.get_bone_global_pose(k.find_bone("shin" + seite)).origin)
		var w: float = f[1] * lauf
		var fuss: Vector2 = Vector2(0.112, -0.075).rotated(-w)
		_richten(k, "foot" + seite, Vector3(s * 0.02, fuss.y, fuss.x))
		if f[2]:
			_richten(k, "toe" + seite, Vector3(s * 0.05, -0.02, 1.0))
		var ober: float = atan2(knie.z - huefte.z, huefte.y - knie.y)
		vorn = maxf(vorn, ober)
		hinten = minf(hinten, ober)
		# Arme gegengleich, angewinkelt; wer schiebt, stemmt sich gegen den Wagen
		var aus: float = -cos((p - 0.06 + (0.0 if s > 0.0 else 0.5)) * TAU)
		var a: float = lerpf(-0.12, 0.55 * aus - 0.14, lauf)
		var beuge: float = lerpf(0.3, 1.22 + 0.06 * aus, lauf)
		if s < 0.0:
			beuge -= 0.25
			a *= 0.7
		var quer: float = 0.24
		if schiebt:
			a = lerpf(0.2, 0.85, lauf)
			beuge = 0.65
			quer = 0.10
		_richten(k, "upper_arm" + seite, Vector3(s * quer, -cos(a), sin(a)))
		_richten(k, "forearm" + seite, Vector3(s * (quer - 0.30 * clampf(a + 0.4, 0.0, 1.0)), -cos(a + beuge), sin(a + beuge)))
	_richten(k, "flap_front", Vector3(0, -cos(vorn * 0.92 * lauf + 0.1), sin(vorn * 0.92 * lauf + 0.1)))
	_richten(k, "flap_back", Vector3(0, -cos(hinten * 0.8 * lauf - 0.1), sin(hinten * 0.8 * lauf - 0.1)))


## Knoechel (z vor der Huefte, y), Fussneigung (rad, + = Ferse hoch) und ob die Zehen am Boden sind; p = 0 beim Aufsetzen.
static func _fuss(p: float) -> Array:
	const BALLEN: Vector2 = Vector2(0.112, -0.075)
	if p < STAND:
		var u: float = p / STAND
		var ferse: float = lerpf(-0.10, 0.0, smoothstep(0.0, 0.2, u)) + 0.95 * smoothstep(0.42, 1.0, u) * smoothstep(0.42, 1.0, u)
		var ballen: Vector2 = Vector2(VORN + 0.09 - TEMPO * SCHRITT * p, 0.022)
		return [ballen - BALLEN.rotated(-ferse), ferse, true]
	var a: Array = _fuss(STAND - 0.0001)
	var b: Array = _fuss(0.0)
	var weg: Array = [[a[0], a[1]], [Vector2(-0.54, 0.35), 1.25], [Vector2(-0.24, 0.42), 1.15], [Vector2(0.17, 0.25), 0.50], [Vector2(0.43, 0.15), 0.0], [b[0], b[1]]]
	var v: float = (p - STAND) / (1.0 - STAND) * 5.0
	var i: int = mini(int(v), 4)
	v -= i
	var q: Array = []
	for j in [i - 1, i, i + 1, i + 2]:
		if j < 0:        # vor dem Abheben zieht der Boden den Fuss nach hinten
			q.append([weg[0][0] + Vector2(0.36, -0.08), weg[0][1] - 0.4])
		elif j > 5:
			q.append([weg[5][0] - Vector2(0.38, 0.0), weg[5][1]])
		else:
			q.append(weg[j])
	return [q[1][0].cubic_interpolate(q[2][0], q[0][0], q[3][0], v), cubic_interpolate(q[1][1], q[2][1], q[0][1], q[3][1], v), false]


static func _gelenk(s: Vector3, ziel: Vector3, l1: float, l2: float, pol: Vector3) -> Vector3:
	var weg: Vector3 = ziel - s
	var d: float = minf(weg.length(), (l1 + l2) * 0.998)
	var r: Vector3 = weg.normalized()
	var a: float = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	pol = (pol - r * pol.dot(r)).normalized()
	return s + r * a + pol * sqrt(maxf(l1 * l1 - a * a, 0.0))


static func _drehen(k: Skeleton3D, name: String, gier: float, nick: float) -> void:
	var i: int = k.find_bone(name)
	k.set_bone_pose_rotation(i, k.get_bone_pose_rotation(i) * Quaternion(Vector3.UP, gier) * Quaternion(Vector3.RIGHT, nick))


static func _richten(k: Skeleton3D, name: String, ziel: Vector3) -> void:
	var i: int = k.find_bone(name)
	var jetzt: Quaternion = k.get_bone_global_pose(i).basis.get_rotation_quaternion()
	var weg: Quaternion = Quaternion((jetzt * Vector3.UP).normalized(), ziel.normalized())
	var eltern: Quaternion = k.get_bone_global_pose(k.get_bone_parent(i)).basis.get_rotation_quaternion()
	k.set_bone_pose_rotation(i, eltern.inverse() * weg * jetzt)
