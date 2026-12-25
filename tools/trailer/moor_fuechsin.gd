extends RefCounted

## Trailer Nr. 8: die Fuchsmagierin vor der Ritualkammer. Robe in der Stammesfarbe Violett, die Augen leuchten erst nach dem Satz blau auf.
## Spiel und Lider stehen im Clip `ritual` (gymnastikschuh/einheiten/film_fuchs.py, dort auch ORT und DREHUNG); hier nur Material und Licht.

const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const Zeit: GDScript = preload("res://tools/trailer/moor_zeit.gd")
const STAMM: Color = Color(0.46, 0.17, 0.74)
const ORT: Vector2 = Vector2(2.35, 6.7)
const DREHUNG: float = 0.10
const CLIP: String = "ritual"
const BLAU: Color = Color(0.10, 0.45, 1.0)
const LICHT: Color = Color(0.58, 0.42, 1.0)
## Mitte der Iris von der Augenmitte aus, Ruhehaltung (fuchs_natur.augen_bauen); ihr linkes Auge, das rechte ist gespiegelt
const IRIS: Vector3 = Vector3(0.345, 0.016, 0.938)
const GESICHT: Vector3 = Vector3(0.0, -0.045, 0.999)      # hierhin zeigt ihr Gesicht in der Ruhehaltung

var _figur: Node3D = null
var _spieler: AnimationPlayer = null
var _augen: Dictionary = {}
var _schein: Array[OmniLight3D] = []
var _knochen: Skeleton3D = null
var _lichter: Array[OmniLight3D] = []
var _empfang: OmniLight3D = null
var _hell: float = 1.0           # Aufhellung im Lauf der Szene, zum Schluss wird es dunkler
var _szene: SceneTree = null


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	_figur = Figuren.laden("trailer/modelle/fox_ritual.glb")
	szene._buehne.add_child(_figur)
	Figuren.fell(_figur, 22)
	_figur.position = Vector3(ORT.x, szene._boden(ORT.x, ORT.y) - 0.01, ORT.y)
	_figur.rotation.y = DREHUNG
	for mi: MeshInstance3D in _figur.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 3.0
		mi.layers |= 4
		if mi.name.begins_with("Fuchsfeuer"):
			mi.visible = false
			continue
		for i in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null:
				continue
			if mat.resource_name == "tuch":
				mat.albedo_color = STAMM
			elif mat.resource_name in ["fn_auge", "fn_iris", "fn_iris_rand", "fn_glanz"]:
				_augen[mat] = [mat.albedo_color, mat.emission if mat.emission_enabled else Color.BLACK]
				mat.emission_enabled = true
	_spieler = Figuren.spieler(_figur)
	_knochen = Figuren.skelett(_figur)
	# Aufhellung nur fuer sie: die Sonne steht hinter ihr. Warm von vorn, damit das Fell rot bleibt
	for l in [[Vector3(-1.9, 2.3, 3.2), Color(1.0, 0.90, 0.84), 2.3], [Vector3(2.6, 1.6, 1.6), Color(0.66, 0.62, 1.0), 0.9]]:
		var licht: OmniLight3D = _lampe(szene, l[1], 8.0)
		licht.light_specular = 0.3
		licht.set_meta("voll", l[2])
		licht.position = _figur.position + l[0]
		_lichter.append(licht)
	for i in 2:
		_schein.append(_lampe(szene, Color(0.16, 0.42, 1.0), 0.13))
	_empfang = _lampe(szene, LICHT, 1.7)
	_empfang.light_specular = 0.2


func _lampe(szene: SceneTree, farbe: Color, weit: float) -> OmniLight3D:
	var licht: OmniLight3D = OmniLight3D.new()
	licht.light_color = farbe
	licht.omni_range = weit
	licht.light_energy = 0.0
	licht.light_cull_mask = 4
	szene._buehne.add_child(licht)
	return licht


## Ort eines Knochens in der Welt, `dazu` in dessen Koordinaten; gilt fuer die zuletzt gestellte Zeit.
func ort(knochen: String, dazu: Vector3 = Vector3.ZERO) -> Vector3:
	return _figur.transform * _knochen.transform * (_knochen.get_bone_global_pose(_knochen.find_bone(knochen)) * dazu)


## Wohin das Licht der Aufgeloesten zieht: vor ihre Brust.
func ziel() -> Vector3:
	return ort("chest", Vector3(0, 0.10, 0.16))


## Mitte ihres linken Auges in der Welt.
func auge() -> Vector3:
	return ort("auge.L")


## Wohin ihr linkes Auge blickt (Mitte der Iris, Laenge 1).
func auge_blick() -> Vector3:
	return _iris("L")


func _iris(seite: String) -> Vector3:
	var i: int = _knochen.find_bone("auge." + seite)
	var dreht: Basis = _knochen.get_bone_global_pose(i).basis * _knochen.get_bone_global_rest(i).basis.inverse()
	return (_figur.basis * _knochen.basis * dreht * (IRIS if seite == "L" else IRIS * Vector3(-1, 1, 1))).normalized()


## Sanftes violettes Licht auf ihr, wenn das Licht eines Aufgeloesten ankommt (0 .. 1). moor_licht.gd ruft es je Bild nach stellen() auf.
func empfangen(staerke: float) -> void:
	_empfang.position = ziel() + _figur.basis * Vector3(0.0, 0.0, 0.42)
	_empfang.light_energy = 0.55 * _hell * maxf(staerke, 0.0)


## Der Clip sieht schon zur Kamera; aendert sich die Fahrt, dreht hier der Kopf (zu zwei Fuenfteln der Hals) den Rest nach.
func _ansehen(anteil: float) -> void:
	if anteil <= 0.0:
		return
	var zurueck: Transform3D = (_figur.transform * _knochen.transform).affine_inverse()
	var kopf: int = _knochen.find_bone("head")
	for i in [_knochen.find_bone("neck"), kopf]:
		var lage: Transform3D = _knochen.get_bone_global_pose(kopf)
		var blick: Vector3 = (lage.basis * _knochen.get_bone_global_rest(kopf).basis.inverse() * GESICHT).normalized()
		var augen: Vector3 = (_knochen.get_bone_global_pose(_knochen.find_bone("auge.L")).origin + _knochen.get_bone_global_pose(_knochen.find_bone("auge.R")).origin) * 0.5
		var soll: Vector3 = (zurueck * _szene._kamera.position - augen).normalized()
		var dreht: Quaternion = Quaternion.IDENTITY.slerp(Quaternion(blick, soll), anteil * (1.0 if i == kopf else 0.4))
		var welt: Quaternion = _knochen.get_bone_global_pose(i).basis.get_rotation_quaternion()
		var eltern: Quaternion = _knochen.get_bone_global_pose(_knochen.get_bone_parent(i)).basis.get_rotation_quaternion()
		_knochen.set_bone_pose_rotation(i, eltern.inverse() * dreht * welt)


func stellen(zeit: float) -> void:
	_spieler.play(CLIP)
	_spieler.seek(clampf(zeit, 0.0, _spieler.current_animation_length - 0.001), true)
	_spieler.pause()
	_ansehen(smoothstep(6.2, 7.3, zeit))
	var auf: float = smoothstep(Zeit.LEUCHTEN.x, Zeit.LEUCHTEN.y, zeit)
	# die Farbe wechselt ganz hinter den geschlossenen Lidern, danach steigt nur noch die Kraft
	var blau: float = smoothstep(Zeit.LEUCHTEN.x, Zeit.LIDER_AUF.x, zeit)
	var kraft: Dictionary = {"fn_auge": 0.25, "fn_iris": 3.6, "fn_iris_rand": 2.0, "fn_glanz": 2.0}
	for mat: BaseMaterial3D in _augen:
		mat.albedo_color = _augen[mat][0].lerp(Color(0.02, 0.06, 0.14), blau)
		mat.emission = _augen[mat][1].lerp(BLAU if mat.resource_name != "fn_glanz" else Color(0.75, 0.92, 1.0), blau)
		mat.emission_energy_multiplier = lerpf(1.0, kraft[mat.resource_name], auf)
	_hell = lerpf(1.0, 0.42, smoothstep(8.8, 10.2, zeit))
	for l in _lichter:
		l.light_energy = l.get_meta("voll") * _hell
	# Schein der Augen auf Lid und Wange; hinter den geschlossenen Lidern nur eine Ahnung davon
	var offen: float = smoothstep(Zeit.LIDER_AUF.x, Zeit.LIDER_AUF.y, zeit)
	for i in 2:
		var s: String = "LR"[i]
		_schein[i].position = ort("auge." + s) + _iris(s) * 0.045
		_schein[i].light_energy = auf * lerpf(0.03, 0.10, offen)
	empfangen(0.0)
