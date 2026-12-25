extends RefCounted

## Trailer Nr. 6: der Feueratem der Drachenmaid (streift die Kamera nur), Rauch aus ihrem Maul danach, der Aufschlag der Kamera und
## die versengte Linse samt Schwarz am Ende (linse.gdshader). Alles haengt nur an der Bildzeit.

const VERSATZ: float = 7.4
const TEMPO: float = 11.5
const LEBT: float = 0.62
const BALLEN: int = 230
const AUFSCHLAG: float = 17.62
## Schwarz am Ende (Bildzeit von, bis)
const SCHWARZ: Array[float] = [23.725, 24.125]

var _szene: SceneTree = null
var _wolke: MultiMesh = null
var _inst: MultiMeshInstance3D = null
## Je 1/48 s: Maul (Welt), Richtung des Strahls und der Schnauze
var _maul: Array[Vector3] = []
var _weg: Array[Vector3] = []
var _vorn: Array[Vector3] = []
var _von: float = 16.4
var _bis: float = 17.7
var _licht: Array[OmniLight3D] = []
var _rauch: Array = []
var _staub: Array = []
var _linse: ShaderMaterial = null


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2, 2)
	_wolke = MultiMesh.new()
	_wolke.transform_format = MultiMesh.TRANSFORM_3D
	_wolke.use_custom_data = true
	_wolke.mesh = quad
	_wolke.instance_count = BALLEN
	_inst = MultiMeshInstance3D.new()
	_inst.multimesh = _wolke
	_inst.material_override = szene._stoff("feuer")
	_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_inst.custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 20, 40))
	_inst.sorting_offset = 40.0
	szene._buehne.add_child(_inst)
	for i in 3:
		var l: OmniLight3D = OmniLight3D.new()
		l.light_color = Color(1.0, 0.46, 0.13)
		l.omni_range = 9.0
		l.omni_attenuation = 1.1
		l.shadow_enabled = i == 1
		l.visible = false
		szene._buehne.add_child(l)
		_licht.append(l)
	for i in 16:
		_rauch.append(_ballen(i, {"weich": 0.1, "nahtod": 0.3, "ton": Vector3(0.045, 0.038, 0.038), "glut": Vector3(0.10, 0.030, 0.010)}))
	for i in 12:
		_staub.append(_ballen(i + 40, {"weich": 0.2, "nahtod": 0.12, "ton": Vector3(0.10, 0.075, 0.075), "glut": Vector3(0.05, 0.02, 0.01)}))
	var decke: CanvasLayer = CanvasLayer.new()
	szene._buehne.add_child(decke)
	var flaeche: ColorRect = ColorRect.new()
	flaeche.size = Vector2(szene.GROESSE)
	_linse = ShaderMaterial.new()
	_linse.shader = load("res://tools/trailer/linse.gdshader")
	flaeche.material = _linse
	decke.add_child(flaeche)
	var daten: Dictionary = szene._werkplatz._daten
	if daten.has("feuer"):
		_von = daten["feuer"][0] + VERSATZ
		_bis = daten["feuer"][1] + VERSATZ


## Weg des Mauls und des Strahls aus dem Clip abtasten; geht erst, wenn die Figur im Baum haengt.
func _abtasten(jetzt: float) -> void:
	var platz: RefCounted = _szene._werkplatz
	if platz._knochen == null or not platz._knochen.is_inside_tree():
		return
	var daten: Dictionary = platz._daten
	var lage: Vector3 = platz._v(daten["maul"]) if daten.has("maul") else Vector3(0, -0.045, 0.145)
	var blas: Vector3 = platz._v(daten["blas"]) if daten.has("blas") else Vector3(0, -0.12, 1.0)
	var kopf: int = platz._knochen.find_bone("head")
	var schief: Array[float] = []
	for i in int((_bis + 2.2 - _von) * 48.0) + 1:
		var zeit: float = _von + i / 48.0
		platz.stellen(zeit)
		var raum: Transform3D = platz._knochen.global_transform * platz._knochen.get_bone_global_pose(kopf)
		_maul.append(raum * lage)
		var vorn: Vector3 = (raum.basis * blas).normalized()
		_vorn.append(vorn)
		# Ziel: neben der Kamera vorbei, der Strahl wandert von links heran
		var kam: Vector3 = _szene._bahn(minf(zeit, 17.05), 1)
		var rechts: Vector3 = (kam - _maul[-1]).normalized().cross(Vector3.UP).normalized()
		var ziel: Vector3 = kam + rechts * lerpf(1.15, 0.34, smoothstep(_von, _von + 0.65, zeit)) + Vector3.UP * -0.10
		_weg.append((ziel - _maul[-1]).normalized())
		if zeit < _bis and i % 12 == 0:
			schief.append(roundf(rad_to_deg(vorn.angle_to(_weg[-1]))))
	print("Feueratem: Strahl weicht je 0,25 s so viele Grad von der Schnauze ab: ", schief)
	platz.stellen(jetzt)


func _ballen(i: int, werte: Dictionary) -> MeshInstance3D:
	werte["eigen"] = i * 1.93
	var b: MeshInstance3D = _szene._setzen(QuadMesh.new(), _szene._stoff("qualm", werte), Vector3.ZERO)
	b.extra_cull_margin = 3.0
	b.sorting_offset = 5.0
	b.visible = false
	return b


static func _zufall(i: int, k: float) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)


func _bei(liste: Array[Vector3], zeit: float) -> Vector3:
	var x: float = clampf((zeit - _von) * 48.0, 0.0, liste.size() - 1.001)
	return liste[int(x)].lerp(liste[int(x) + 1], x - int(x))


## Wie stark sie zur Zeit t blaest (0..1).
func _blaest(t: float) -> float:
	return smoothstep(_von - 0.02, _von + 0.10, t) * (1.0 - smoothstep(_bis - 0.22, _bis, t))


func stellen(zeit: float) -> void:
	_linse.set_shader_parameter("hitze", 0.85 * smoothstep(_von + 0.25, _von + 0.7, zeit) * (1.0 - smoothstep(AUFSCHLAG - 0.1, AUFSCHLAG + 0.35, zeit)))
	_linse.set_shader_parameter("russ", smoothstep(_von + 0.45, _von + 1.1, zeit) * (1.0 - 0.42 * smoothstep(17.9, 19.0, zeit)))
	_linse.set_shader_parameter("glimmt", smoothstep(_von + 0.5, _von + 1.0, zeit) * (1.0 - smoothstep(17.9, 20.2, zeit)))
	# Eine Flamme schlaegt ueber die Linse: dahinter gehen Halter und Fussgaenger, und die Kolonne kommt (FREI, DA)
	_linse.set_shader_parameter("blitz", smoothstep(17.14, 17.30, zeit) * (1.0 - smoothstep(17.42, 17.62, zeit)))
	_linse.set_shader_parameter("schwarz", smoothstep(SCHWARZ[0], SCHWARZ[1], zeit))
	if zeit < _von - 0.05:
		_inst.visible = false
		return
	if _maul.is_empty():
		_abtasten(zeit)
	if _maul.is_empty():
		return
	var an: bool = zeit > _von - 0.05 and zeit < _bis + LEBT + 0.6
	_inst.visible = an
	for l in _licht:
		l.visible = an
	if an:
		# aeltere zuerst: sie liegen hinten im Bild bzw. werden von jungen ueberdeckt
		var dauer: float = LEBT
		for i in BALLEN:
			var takt: float = float(i) / BALLEN
			var alt: float = fposmod(zeit / dauer + takt, 1.0)
			var j: int = BALLEN - 1 - i
			var geboren: float = zeit - alt * dauer
			var nr: int = i + BALLEN * int(floor(zeit / dauer + takt))
			var kraft: float = _blaest(geboren)
			if kraft <= 0.01:
				_wolke.set_instance_transform(j, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
				continue
			var weg: Vector3 = _bei(_weg, geboren)
			var quer: Vector3 = weg.cross(Vector3.UP).normalized()
			var hoch: Vector3 = quer.cross(weg)
			var w: float = _zufall(nr, 1.0) * TAU
			var streu: float = sqrt(_zufall(nr, 2.0)) * 0.105
			var s: float = alt * dauer
			var lauf: float = TEMPO * (1.0 - exp(-1.55 * s)) / 1.55 * (0.86 + 0.28 * _zufall(nr, 3.0)) * lerpf(0.75, 1.0, kraft)
			var ort: Vector3 = _bei(_maul, geboren) + weg * (0.03 + lauf) + (quer * cos(w) + hoch * sin(w)) * streu * lauf + Vector3.UP * (1.1 * s * s)
			var g: float = (0.045 + 0.125 * lauf) * (0.75 + 0.55 * _zufall(nr, 4.0)) * lerpf(0.7, 1.0, kraft)
			_wolke.set_instance_transform(j, Transform3D(Basis(weg, hoch, quer).scaled_local(Vector3.ONE * g), ort))
			_wolke.set_instance_custom_data(j, Color(alt, _zufall(nr, 5.0), lerpf(1.7, 0.5, alt), w))
		var hell: float = _blaest(zeit) * (0.85 + 0.15 * sin(zeit * 47.0) * sin(zeit * 31.0))
		for i in 3:
			var weit: float = [0.25, 1.1, 2.6][i]
			_licht[i].position = _bei(_maul, zeit) + _bei(_weg, zeit) * weit
			_licht[i].light_energy = [1.0, 2.4, 2.6][i] * hell * smoothstep(_von + weit * 0.08, _von + weit * 0.08 + 0.1, zeit)
	# Rauch, der ihr nach dem Stoss aus dem Maul steigt
	for i in _rauch.size():
		var geboren: float = _bis - 0.05 + 1.5 * i / _rauch.size()
		var a: float = (zeit - geboren) / 1.5
		_rauch[i].visible = a > 0.0 and a < 1.0
		if _rauch[i].visible:
			_rauch[i].position = _bei(_maul, geboren) + _bei(_vorn, geboren) * (0.10 + 0.26 * sqrt(a)) + Vector3(0.10 * a + 0.05 * sin(i * 4.0 + a * 4.0), 0.50 * a, 0.03 * sin(i * 7.0))
			_rauch[i].scale = Vector3.ONE * lerpf(0.05, 0.44, a)
			_rauch[i].material_override.set_shader_parameter("kraft", 0.60 * smoothstep(0.0, 0.12, a) * pow(1.0 - a, 1.3) * (1.0 - 0.6 * i / _rauch.size()))
	for i in _staub.size():
		var a: float = (zeit - AUFSCHLAG) / (0.9 + 0.5 * _zufall(i, 7.0))
		_staub[i].visible = a > 0.0 and a < 1.0
		if _staub[i].visible:
			var w: float = TAU * i / _staub.size()
			var r: float = 0.35 + 1.0 * sqrt(a)
			_staub[i].position = Vector3(2.0, 2.02, 3.0) + Vector3(cos(w) * r, 0.08 + 0.28 * a, sin(w) * r - 0.5)
			_staub[i].scale = Vector3.ONE * lerpf(0.25, 0.9, a)
			_staub[i].material_override.set_shader_parameter("kraft", 0.5 * pow(1.0 - a, 1.5))
