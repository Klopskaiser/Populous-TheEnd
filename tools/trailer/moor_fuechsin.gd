extends RefCounted

## Trailer Nr. 8: die Fuchsmagierin am Pult vor der Ritualkammer. Sie liest, das Mana des Schreins durchstroemt sie, dann sieht sie reglos in die
## Kamera. Robe in der Stammesfarbe Violett, die Augen werden hinter den geschlossenen Lidern blau.
## Spiel und Lider stehen im Clip `ritual` (gymnastikschuh/einheiten/film_fuchs.py, dort auch DREHUNG und Buch); hier nur Material und Licht.

const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const Zeit: GDScript = preload("res://tools/trailer/moor_zeit.gd")
const STAMM: Color = Color(0.46, 0.17, 0.74)
const ORT: Vector2 = Zeit.FUECHSIN
const DREHUNG: float = Zeit.FUECHSIN_DREHUNG
const CLIP: String = "ritual"
const LICHT: Color = Color(0.58, 0.42, 1.0)
## Mitte der Iris von der Augenmitte aus, Ruhehaltung (fuchs_natur.augen_bauen); ihr linkes Auge, das rechte ist gespiegelt
const IRIS: Vector3 = Vector3(0.345, 0.016, 0.938)
## Achsen der Lidoeffnung ihres linken Auges, Ruhehaltung (moor_auge.gdshaderinc, hier y oben); so weit dreht sich das Oberlid zum Schliessen (Grad)
const QUER: Vector3 = Vector3(0.807576, 0.177657, -0.562370)
const HOCH: Vector3 = Vector3(-0.187426, 0.981427, 0.040893)
const LID_ZU: float = 50.0
## Im Schlussblick ist die Kante der Oberlider gewoelbt (moor_auge.gdshaderinc, lidbogen): Hoehe als Anteil der Oeffnung, sie gehen noch etwas weiter auf
const BOGEN_HOCH: Vector2 = Vector2(0.70, 0.94)
const BOGEN_WEITER: Vector2 = Vector2(13.0, 14.0)

var _figur: Node3D = null
var _spieler: AnimationPlayer = null
var _auge: ShaderMaterial = null
var _pelz: Array[ShaderMaterial] = []
var _lid_pelz: Array[ShaderMaterial] = []
var _schein: Array[OmniLight3D] = []
var _knochen: Skeleton3D = null
var _lichter: Array[OmniLight3D] = []
var _empfang: OmniLight3D = null
var _hell: float = 1.0           # Aufhellung im Lauf der Szene, zum Schluss wird es dunkler


func aufstellen(szene: SceneTree) -> void:
	_figur = Figuren.laden("trailer/modelle/fox_ritual.glb")
	szene._buehne.add_child(_figur)
	Figuren.fell(_figur, 160)             # so viele Schalen, weil die Kamera bis vor das Auge faehrt
	_auge = szene._stoff("moor_auge")
	_auge.resource_name = "fn_auge"
	_figur.position = Vector3(ORT.x, szene._boden(ORT.x, ORT.y) - 0.01, ORT.y)
	_figur.rotation.y = DREHUNG
	for mi: MeshInstance3D in _figur.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 3.0
		mi.layers |= 4
		if mi.name.begins_with("Fuchsfeuer"):
			mi.visible = false
			continue
		for i in mi.mesh.get_surface_count():
			var pelz: ShaderMaterial = mi.get_surface_override_material(i) as ShaderMaterial
			while pelz != null:
				pelz.shader = load("res://tools/trailer/moor_strom_fell.gdshader")
				pelz.set_shader_parameter("ist_lid", 1.0 if mi.name == "Lider" else 0.0)
				_pelz.append(pelz)
				if mi.name == "Lider":
					_lid_pelz.append(pelz)
				pelz = pelz.next_pass
			var mat: BaseMaterial3D = mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null:
				continue
			if mat.resource_name == "tuch":
				mat.albedo_color = STAMM
			elif mat.resource_name == "fn_nase":
				mi.set_surface_override_material(i, szene._stoff("moor_nase"))
			elif mat.resource_name in ["fn_auge", "fn_iris", "fn_iris_rand", "fn_glanz"]:
				mi.set_surface_override_material(i, _auge)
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


## Dreht einen Knochen ohne die Ruhehaltung: Richtungen im Modell -> Richtungen in der Welt.
func _dreht(knochen: String) -> Basis:
	var i: int = _knochen.find_bone(knochen)
	return _figur.basis * _knochen.basis * (_knochen.get_bone_global_pose(i).basis * _knochen.get_bone_global_rest(i).basis.inverse()).orthonormalized()


## Augapfel (moor_auge.gdshader) und Lidstrich im Fell nach der Haltung von Augen und Lidern.
func _augen_stellen(zeit: float, blau: float, auf: float) -> void:
	var mitte: PackedVector3Array = PackedVector3Array()
	var iris: PackedVector3Array = PackedVector3Array()
	var hoch: PackedVector3Array = PackedVector3Array()
	var lid_quer: PackedVector3Array = PackedVector3Array()
	var lid_hoch: PackedVector3Array = PackedVector3Array()
	var kopf: Basis = _dreht("head")
	for s in "LR":
		var spiegel: Vector3 = Vector3(1.0 if s == "L" else -1.0, 1, 1)
		mitte.append(ort("auge." + s))
		iris.append(_iris(s))
		hoch.append((_dreht("auge." + s) * Vector3.UP).normalized())
		lid_quer.append(kopf * (QUER * spiegel))
		lid_hoch.append(kopf * (HOCH * spiegel))
	# wie weit das Oberlid zu ist, steht in seinem Knochen
	var n: Vector3 = QUER.cross(HOCH)
	var lid: Basis = kopf.inverse() * _dreht("lid.L")
	var faellt: float = rad_to_deg(asin(clampf(-(lid * n).dot(HOCH), -1.0, 1.0)))
	_auge.set_shader_parameter("mitte", mitte)
	_auge.set_shader_parameter("iris_vorn", iris)
	_auge.set_shader_parameter("iris_hoch", hoch)
	_auge.set_shader_parameter("lid_quer", lid_quer)
	_auge.set_shader_parameter("lid_hoch", lid_hoch)
	_auge.set_shader_parameter("lid_auf", LID_ZU - faellt)
	_auge.set_shader_parameter("schraeg", asin(clampf((lid * QUER).dot(HOCH), -1.0, 1.0)))
	_auge.set_shader_parameter("blau", blau)
	_auge.set_shader_parameter("kraft", auf)
	var zu: float = smoothstep(0.50, 0.97, faellt / LID_ZU)
	var bogen: float = smoothstep(0.98, 0.45, faellt / LID_ZU) if zeit > Zeit.LIDER_AUF.x else 0.0
	var bogen_hoch: float = lerpf(BOGEN_HOCH.x, BOGEN_HOCH.y, smoothstep(BOGEN_WEITER.x, BOGEN_WEITER.y, zeit))
	_auge.set_shader_parameter("woelbt", bogen)
	_auge.set_shader_parameter("bogen_hoch", bogen_hoch)
	for p in _pelz:
		p.set_shader_parameter("lider_zu", zu)
	for p in _lid_pelz:
		p.set_shader_parameter("auge_mitte", mitte)
		p.set_shader_parameter("lid_quer", lid_quer)
		p.set_shader_parameter("lid_hoch", lid_hoch)
		p.set_shader_parameter("woelbt", bogen)
		p.set_shader_parameter("bogen_hoch", bogen_hoch)


## Sanftes violettes Licht auf ihr, wenn das Licht eines Aufgeloesten ankommt (0 .. 1). moor_licht.gd ruft es je Bild nach stellen() auf.
func empfangen(staerke: float) -> void:
	_empfang.position = ziel() + _figur.basis * Vector3(0.0, 0.0, 0.42)
	_empfang.light_energy = 0.55 * _hell * maxf(staerke, 0.0)


func stellen(zeit: float) -> void:
	_spieler.play(CLIP)
	_spieler.seek(clampf(zeit, 0.0, _spieler.current_animation_length - 0.001), true)
	_spieler.pause()
	var auf: float = smoothstep(Zeit.LEUCHTEN.x, Zeit.LEUCHTEN.y, zeit)
	# die Farbe wechselt ganz hinter den geschlossenen Lidern, danach steigt nur noch die Kraft
	var blau: float = smoothstep(Zeit.LEUCHTEN.x, Zeit.LIDER_AUF.x, zeit)
	_augen_stellen(zeit, blau, auf)
	_hell = lerpf(1.0, 0.42, Zeit.dunkel(zeit))
	for l in _lichter:
		l.light_energy = l.get_meta("voll") * _hell
	# Schein der Augen auf Lid und Wange; hinter den geschlossenen Lidern nur eine Ahnung davon
	var offen: float = smoothstep(Zeit.LIDER_AUF.x, Zeit.LIDER_AUF.y, zeit)
	for i in 2:
		var s: String = "LR"[i]
		_schein[i].position = ort("auge." + s) + _iris(s) * 0.045
		_schein[i].light_energy = auf * lerpf(0.03, 0.10, offen)
	empfangen(0.0)
