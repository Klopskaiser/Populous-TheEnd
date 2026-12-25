extends RefCounted

## Trailer Nr. 7: die Lamia selbst. Modell und Clip kommen aus gymnastikschuh/einheiten/film_lamia.py (lamia_beach.glb, lamia_spur.json);
## Clipzeit = Bildzeit. Hier nur: laden, je Bild hinstellen, Haut und Haar am Anfang nass, die Klaue fuer die Perlen (strand_sturm.gd).

const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const MODELL: String = "trailer/modelle/lamia_beach.glb"
const SPUR: String = "D:/game/gymnastikschuh/einheiten/out/trailer/karten/lamia_spur.json"
const FPS: float = 24.0
## Nass bis x, trocken ab y (s)
const NASS: Vector2 = Vector2(2.6, 6.0)
## Rauheit nass, trocken
const HAUT: Vector2 = Vector2(0.22, 0.46)
const HAAR: Vector2 = Vector2(0.26, 0.42)

static var _klaue: Array = []

var _szene: SceneTree = null
var _figur: Node3D = null
var _spieler: AnimationPlayer = null
var _haut: Array[BaseMaterial3D] = []
var _haar: Array[BaseMaterial3D] = []


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	_figur = _laden()
	szene.get("_buehne").add_child(_figur)
	for mi: MeshInstance3D in _figur.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 3.0
		for i in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null:
				continue
			if mat.resource_name.begins_with("koerper_haar"):
				if not _haar.has(mat):
					_haar.append(mat)
			elif mat.resource_name.begins_with("koerper") and not _haut.has(mat):
				_haut.append(mat)
	for mat in _haut:
		mat.clearcoat_enabled = true
		mat.clearcoat_roughness = 0.16
	for mat in _haar:
		# die See- und Gegenlichtseite der Straehnen leuchtet etwas durch
		mat.backlight_enabled = true
		mat.backlight = Color(0.05, 0.16, 0.05)
	_spieler = Figuren.spieler(_figur)
	_spieler.play(_spieler.get_animation_list()[0])
	_spieler.pause()


## Wie Figuren.laden (ohne Texturen, das Modell hat keine), aber mit 24 Schluesseln je Sekunde: mit den ueblichen 30 laegen die Bilder
## zwischen den Schluesseln und der Schwanz wuerde auf dem Sand zittern.
static func _laden() -> Node3D:
	var doc: GLTFDocument = GLTFDocument.new()
	var st: GLTFState = GLTFState.new()
	if doc.append_from_file(Figuren.WERKSTATT + MODELL, st) != OK:
		push_error("GLB nicht lesbar: " + MODELL)
		return null
	var figur: Node3D = doc.generate_scene(st, FPS)
	for mi: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat != null and mi.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
				mat.vertex_color_use_as_albedo = true
	return figur


func stellen(zeit: float) -> void:
	_figur.transform = _szene.call("_lamia", zeit)
	_spieler.seek(clampf(zeit, 0.0, _spieler.current_animation_length - 0.001), true)
	var trocken: float = smoothstep(NASS.x, NASS.y, zeit)
	for mat in _haut:
		mat.roughness = lerpf(HAUT.x, HAUT.y, trocken)
		mat.clearcoat = lerpf(0.85, 0.12, trocken)
	for mat in _haar:
		mat.roughness = lerpf(HAAR.x, HAAR.y, trocken)


## Mitte der Schale zwischen den Klauen der rechten Hand in der Welt (dort liegen die Perlen); vorn und hinten bleibt sie stehen.
static func klaue(zeit: float) -> Vector3:
	return _aus_spur(zeit, 0)


## Richtung, in die die rechte Handflaeche zeigt (Welt).
static func handflaeche(zeit: float) -> Vector3:
	return _aus_spur(zeit, 3).normalized()


static func _aus_spur(zeit: float, ab: int) -> Vector3:
	if _klaue.is_empty():
		_klaue = JSON.parse_string(FileAccess.get_file_as_string(SPUR))["klaue"]
	var f: float = clampf(zeit * FPS, 0.0, _klaue.size() - 1.001)
	var a: Array = _klaue[int(f)]
	var b: Array = _klaue[int(f) + 1]
	return Vector3(a[ab], a[ab + 1], a[ab + 2]).lerp(Vector3(b[ab], b[ab + 1], b[ab + 2]), f - int(f))
