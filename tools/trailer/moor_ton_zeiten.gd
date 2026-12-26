extends "res://tools/trailer/einstellung_8.gd"

## Trailer Nr. 8: misst fuer die Tonspur (ton_8.py), wann und wo jeder Mann die Fuesse aufsetzt (mit Untergrund), wer Krieger ist, wann sich die Opfer
## aufloesen, wo die Kamera steht, wann die Tropfen in den Teich fallen und wann der Wind die Blaetter umschlaegt. Zeichnet nichts; nach jeder Aenderung an
## moor_leute.gd, moor_krieger.gd, moor_pult.gd, moor_zeit.gd oder der Kamerafahrt neu laufen lassen:
##   --headless --path D:/game/Populous-TheEnd -s res://tools/trailer/moor_ton_zeiten.gd -- <ziel.json>

const TAKT: float = 120.0
## Der Fuss steht, wenn er langsamer als LAHM (m/s) ist, und ist in der Luft ueber FLINK
const LAHM: float = 0.42
const FLINK: float = 0.95
## So weit (m) muss der Fuss seit dem letzten Stand gekommen sein
const NEU: float = 0.25
## Ab hier sind die Schritte still (ton_8.py: STILL)
const BIS: float = 12.3
const Moor: GDScript = preload("res://tools/trailer/moor.gd")
const Pult: GDScript = preload("res://tools/trailer/moor_pult.gd")

var _ziel: String = ""
var _n: int = 0
var _gut: bool = false


func _initialize() -> void:
	_ziel = OS.get_cmdline_user_args()[0]
	RenderingServer.global_shader_parameter_add("film_zeit", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	_buehne = SubViewport.new()
	_buehne.own_world_3d = true
	root.add_child(_buehne)
	_kamera = Camera3D.new()
	_buehne.add_child(_kamera)
	for name in ["moor", "moor_leute"]:
		_teile[name] = load("res://tools/trailer/%s.gd" % name).new()
		_teile[name].aufstellen(self)


func _process(_delta: float) -> bool:
	_n += 1
	if _n < 4:
		return false
	var fuesse: Array = []
	for k: Skeleton3D in _buehne.find_children("*", "Skeleton3D", true, false):
		if k.find_bone("toe.L") >= 0:
			for s in ["L", "R"]:
				fuesse.append({"k": k, "mann": k.get_instance_id(), "krieger": _krieger(k), "b": k.find_bone("toe." + s), "s": s, "alt": Vector3.ZERO, "luft": false, "stand": Vector3.INF})
	if fuesse.is_empty():
		push_error("keine Figuren mit toe.L")
		return true
	var maenner: Array = []
	var krieger: Array = []
	var schritte: Array = []
	var kamera: Array = []
	for i in range(-60, int(BIS * TAKT)):
		var zeit: float = i / TAKT
		_teile["moor_leute"].stellen(zeit)
		if i % 12 == 0:
			var c: Vector3 = _bahn(zeit, 1)
			var b: Vector3 = _bahn(zeit, 2)
			kamera.append([snappedf(zeit, 0.001), c.x, c.y, c.z, b.x, b.y, b.z])
		for f in fuesse:
			var k: Skeleton3D = f["k"]
			var ort: Vector3 = _lage(k) * k.get_bone_global_pose(f["b"]).origin
			var alt: Vector3 = f["alt"]
			f["alt"] = ort
			if i > -60:
				var tempo: float = Vector2(ort.x - alt.x, ort.z - alt.z).length() * TAKT
				if tempo > FLINK:
					f["luft"] = true
				elif tempo < LAHM and f["luft"]:
					f["luft"] = false
					if f["stand"] != Vector3.INF and ort.distance_to(f["stand"]) < NEU:      # rollt nur ueber den Ballen ab
						continue
					f["stand"] = ort
					if not maenner.has(f["mann"]):
						maenner.append(f["mann"])
						if f["krieger"]:
							krieger.append(maenner.size() - 1)
					if zeit >= 0.0 and k.is_visible_in_tree():
						schritte.append([snappedf(zeit, 0.001), maenner.find(f["mann"]), f["s"], snappedf(ort.x, 0.01), snappedf(ort.y, 0.01), snappedf(ort.z, 0.01), _grund(ort)])
	var tropfen: Array = []
	for t: Vector4 in _tropfen():
		tropfen.append([t.z, t.x, t.y, t.w])
	var opfer: Array = _teile["moor_leute"].opfer.map(func(o: Dictionary) -> float: return o["beginn"])
	schritte.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var datei: FileAccess = FileAccess.open(_ziel, FileAccess.WRITE)
	datei.store_string(JSON.stringify({"schritte": schritte, "kamera": kamera, "tropfen": tropfen, "krieger": krieger, "opfer": opfer, "blaetter": Pult.WIND}))
	datei.close()
	print(schritte.size(), " Schritte von ", maenner.size(), " Maennern (", krieger.size(), " Krieger), ", opfer.size(), " Opfer, ", tropfen.size(), " Tropfen -> ", _ziel)
	return true


## 0 Bohlen, 1 Stein der Plattform, 2 nasses Gras
static func _grund(ort: Vector3) -> int:
	if Vector2(ort.x, ort.z).length() < 4.45:
		return 1
	return 0 if absf(ort.x - Moor.steg_x(ort.z)) < 0.75 else 2


## Die Figur ueber dem Skelett sagt, ob sie Brave oder Krieger ist.
func _krieger(k: Node) -> bool:
	while k != null and not k.has_meta("art"):
		k = k.get_parent()
	return k != null and k.get_meta("art") == "krieger"


## Lage des Skeletts in der Welt (die Kette der Eltern bis zur Buehne).
static func _lage(k: Node3D) -> Transform3D:
	var t: Transform3D = k.transform
	var e: Node = k.get_parent()
	while e is Node3D:
		t = (e as Node3D).transform * t
		e = e.get_parent()
	return t


## Die Tropfen stehen als Wert am Stoff des Wassers.
func _tropfen() -> PackedVector4Array:
	for mi: MeshInstance3D in _buehne.find_children("*", "MeshInstance3D", true, false):
		var stoff: ShaderMaterial = mi.material_override as ShaderMaterial
		if stoff != null and stoff.get_shader_parameter("tropfen") != null:
			return stoff.get_shader_parameter("tropfen")
	return PackedVector4Array()
