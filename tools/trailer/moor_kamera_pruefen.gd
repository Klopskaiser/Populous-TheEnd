extends "res://tools/trailer/einstellung_8.gd"

## Trailer Nr. 8, Messlauf der Kamera: je Bild Ort, Abstand zu Boden, Steg, Leuten, Halmen und Pult und wo Augen, Haende, Altar und Leute im Bild
## stehen. Schreibt kamera.json (Karte des Gelaendes und Fahrt) in den Ordner. Aufruf wie einstellung_8.gd, die Bilder werden nicht gerendert.

var _lauf: int = 0


func _process(_delta: float) -> bool:
	_lauf += 1
	_warm = 6
	if _lauf < 6:
		return false
	var fuchs: RefCounted = _teile["moor_fuechsin"]
	var schilf: Array = []
	for inst: MultiMeshInstance3D in _buehne.find_children("*", "MultiMeshInstance3D", false, false):
		var hoch: float = inst.multimesh.mesh.get_aabb().size.y
		for i in inst.multimesh.instance_count:
			var lage: Transform3D = inst.multimesh.get_instance_transform(i)
			var o: Vector3 = lage.origin
			schilf.append([snappedf(o.x, 0.01), snappedf(o.y, 0.01), snappedf(o.z, 0.01), snappedf(hoch * lage.basis.y.length(), 0.01)])
	var reihen: Array = []
	for bild in int(DAUER * FPS):
		_stellen(bild)
		var zeit: float = bild / FPS
		var o: Vector3 = _kamera.position
		var moor: RefCounted = _teile["moor"]
		var auge: Vector3 = _pupille()
		var leute: float = 99.0
		var orte: Array = []
		if _teile.has("moor_leute"):
			for figur: Node3D in _buehne.find_children("*", "Node3D", false, false):
				if figur != fuchs._figur and figur.visible and not figur.find_children("*", "AnimationPlayer", true, false).is_empty():
					orte.append(_im_bild(figur.position + Vector3(0, 1, 0)))
					leute = minf(leute, Vector2(figur.position.x - o.x, figur.position.z - o.z).length())
		var gras: float = 99.0
		for g in schilf:
			if o.y < g[1] + g[3] + 0.05:
				gras = minf(gras, Vector2(g[0] - o.x, g[2] - o.z).length())
		var buch: Vector3 = fuchs._figur.transform * Zeit.BUCH
		reihen.append({"t": zeit, "o": [o.x, o.y, o.z], "boden": _boden(o.x, o.z), "steg": absf(o.x - moor.steg_x(o.z)) - moor.STEG_HALB if o.z > 5.6 else 9.0,
			"leute": leute, "gras": gras, "buch": buch.distance_to(o), "fov": _kamera.fov, "d_auge": auge.distance_to(o),
			"bild_l": _im_bild(auge), "bild_r": _im_bild(fuchs.ort("auge.R") + fuchs._iris("R") * AUGAPFEL), "bild_kugel": _im_bild(Vector3(0, 2.95, 0)),
			"bild_stoss": _im_bild(Vector3(1.6, 1.2, 10.5)), "bild_haende": [_im_bild(fuchs.ort("hand.L")), _im_bild(fuchs.ort("hand.R"))], "bild_leute": orte,
			"blick": [-_kamera.basis.z.x, -_kamera.basis.z.y, -_kamera.basis.z.z]})
	var karte: Array = []
	for j in 200:
		for i in 200:
			karte.append(snappedf(_boden((i + 0.5) * 0.2 - 10.0, (j + 0.5) * 0.2 - 6.0), 0.01))
	var datei: FileAccess = FileAccess.open(_ordner + "/kamera.json", FileAccess.WRITE)
	datei.store_string(JSON.stringify({"reihen": reihen, "schilf": schilf, "karte": karte}))
	datei.close()
	return true


func _im_bild(p: Vector3) -> Array:
	if _kamera.is_position_behind(p):
		return []
	var q: Vector2 = _kamera.unproject_position(p)
	return [snappedf(q.x, 0.1), snappedf(q.y, 0.1)]
