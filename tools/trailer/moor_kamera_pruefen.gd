extends "res://tools/trailer/einstellung_8.gd"

## Trailer Nr. 8, Messlauf der Kamera: je Bild Ort, Tempo, Beschleunigung, Abstand zu Boden, Steg, Leuten, Schilf und Fuchsmagierin und wo ihre
## Augen im Bild stehen. Schreibt kamera.json (Karte und Fahrt) in den Ordner. Aufruf wie einstellung_8.gd.

var _lauf: int = 0


func _process(_delta: float) -> bool:
	_lauf += 1
	_warm = 6
	if _lauf < 6:
		return false
	var fuchs: RefCounted = _teile["moor_fuechsin"]
	for mi: MeshInstance3D in fuchs._figur.find_children("*", "MeshInstance3D", true, false):
		for f in mi.mesh.get_surface_count():
			var mat: Material = mi.mesh.surface_get_material(f)
			if mat != null and mat.resource_name.begins_with("fn_iris"):
				var a: Array = mi.mesh.surface_get_arrays(f)
				var ecken: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
				var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
				var je: int = b.size() / ecken.size()
				for seite in [-1.0, 1.0]:
					var box: AABB = AABB()
					var n: int = 0
					var kn: Dictionary = {}
					for i in ecken.size():
						if ecken[i].x * seite > 0.0:
							box = AABB(ecken[i], Vector3.ZERO) if n == 0 else box.expand(ecken[i])
							n += 1
							for q in je:
								if w[i * je + q] > 0.01:
									var nr: int = b[i * je + q]
									var name: String = mi.skin.get_bind_name(nr) if mi.skin and mi.skin.get_bind_name(nr) != "" else fuchs._knochen.get_bone_name(mi.skin.get_bind_bone(nr))
									kn[name] = kn.get(name, 0) + 1
					var c: Vector3 = box.get_center()
					var kopf: int = fuchs._knochen.find_bone("head")
					var ruhe: Transform3D = fuchs._knochen.get_bone_global_rest(kopf)
					print("%s seite %d: mitte %s groesse %s knochen %s -> im Kopfknochen %s" % [mat.resource_name, seite, c, box.size, kn, ruhe.affine_inverse() * c])
	for name in ["auge.L", "auge.R"]:
		print(name, " Ruhe ", fuchs._knochen.get_bone_global_rest(fuchs._knochen.find_bone(name)).origin)
	var schilf: Array = []
	for inst: MultiMeshInstance3D in _buehne.find_children("*", "MultiMeshInstance3D", false, false):
		var hoch: float = inst.multimesh.mesh.get_aabb().size.y
		for i in inst.multimesh.instance_count:
			var o: Vector3 = inst.multimesh.get_instance_transform(i).origin
			schilf.append([snappedf(o.x, 0.01), snappedf(o.y, 0.01), snappedf(o.z, 0.01), snappedf(hoch, 0.01)])
	var reihen: Array = []
	for bild in int(DAUER * FPS):
		_stellen(bild)
		var zeit: float = bild / FPS
		var o: Vector3 = _kamera.position
		var moor: RefCounted = _teile["moor"]
		var auge: Vector3 = _pupille()
		var auge2: Vector3 = fuchs.ort("auge.R") + fuchs._iris("R") * AUGAPFEL
		var leute: float = 99.0
		var orte: Array = []
		for m in _teile["moor_leute"]._maenner:
			var p: Vector3 = m["figur"].position
			orte.append([p.x, p.y, p.z, m["figur"].visible])
			if m["figur"].visible:
				leute = minf(leute, Vector2(p.x - o.x, p.z - o.z).length())
		var gras: float = 99.0
		for g in schilf:
			if o.y < g[1] + g[3] + 0.1:
				gras = minf(gras, Vector2(g[0] - o.x, g[2] - o.z).length())
		var kopf: Vector3 = fuchs.ort("head")
		reihen.append({"t": zeit, "o": [o.x, o.y, o.z], "boden": _boden(o.x, o.z), "steg": absf(o.x - moor.steg_x(o.z)) - moor.STEG_HALB if o.z > 5.6 else 9.0,
			"leute": leute, "gras": gras, "fov": _kamera.fov, "kopf": [kopf.x, kopf.y, kopf.z], "auge": [auge.x, auge.y, auge.z], "d_auge": auge.distance_to(o),
			"bild_l": _im_bild(auge), "bild_r": _im_bild(auge2), "bild_altar": _im_bild(Vector3(0, 1.9, 0)), "bild_fuss": _im_bild(fuchs._figur.position),
			"bild_mann": orte.map(func(p: Array) -> Array: return _im_bild(Vector3(p[0], p[1] + 1.0, p[2])) if p[3] else []),
			"blick": [-_kamera.basis.z.x, -_kamera.basis.z.y, -_kamera.basis.z.z], "leute_orte": orte})
	var karte: Array = []
	for j in 200:
		for i in 160:
			karte.append(snappedf(_boden((i + 0.5) * 0.2 - 16.0, (j + 0.5) * 0.2 - 6.0), 0.01))
	var datei: FileAccess = FileAccess.open(_ordner + "/kamera.json", FileAccess.WRITE)
	datei.store_string(JSON.stringify({"reihen": reihen, "schilf": schilf, "karte": karte}))
	datei.close()
	return true


func _im_bild(p: Vector3) -> Array:
	if _kamera.is_position_behind(p):
		return []
	var q: Vector2 = _kamera.unproject_position(p)
	return [snappedf(q.x, 1.0), snappedf(q.y, 1.0)]
