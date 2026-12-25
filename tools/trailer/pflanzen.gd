extends RefCounted

## Trailer: Baeume, Buesche und Gras aus Karten mit gemalten Zweigen (pflanzen_malen.py). Jede Art gibt es fein,
## mittel und grob. Hoehe 1; COLOR.r = Licht, COLOR.g = Wind.

var _st: SurfaceTool
var _zufall: RandomNumberGenerator = RandomNumberGenerator.new()


func _karte(fuss: Vector3, laengs: Vector3, quer: Vector3, normale: Vector3, hell: Vector2, wind: Vector2, nur_rechts: int = 0) -> void:
	# UV.x laeuft vom Fuss zur Spitze, UV.y quer.
	var von: float = 0.5 if nur_rechts == 1 else 0.0
	var bis: float = 0.5 if nur_rechts == -1 else 1.0
	var ecken: Array[Vector3] = [fuss + quer * (von * 2.0 - 1.0), fuss + laengs + quer * (von * 2.0 - 1.0),
		fuss + laengs + quer * (bis * 2.0 - 1.0), fuss + quer * (bis * 2.0 - 1.0)]
	var uv: Array[Vector2] = [Vector2(0, von), Vector2(1, von), Vector2(1, bis), Vector2(0, bis)]
	for i in [0, 1, 2, 0, 2, 3]:
		var aussen: bool = i == 1 or i == 2
		_st.set_color(Color(hell.y if aussen else hell.x, wind.y if aussen else wind.x, 0))
		_st.set_normal(normale)
		_st.set_uv(uv[i])
		_st.add_vertex(ecken[i])


func _stamm(st: SurfaceTool, von: Vector3, bis: Vector3, r0: float, r1: float, ecken: int, reihen: int, krumm: float) -> void:
	var achse: Vector3 = (bis - von).normalized()
	var a: Vector3 = achse.cross(Vector3.RIGHT if absf(achse.x) < 0.8 else Vector3.FORWARD).normalized()
	var b: Vector3 = achse.cross(a)
	var ring: Array = []
	for k in range(reihen + 1):
		var t: float = float(k) / reihen
		var m: Vector3 = von.lerp(bis, t) + a * sin(t * 5.0) * krumm
		var r: float = lerpf(r0, r1, t) * (1.0 + (0.7 * pow(1.0 - t, 12.0) if von.y < 0.05 else 0.0))
		var zeile: Array[Vector3] = []
		for s in range(ecken + 1):
			var w: float = TAU * s / ecken
			zeile.append(m + (a * cos(w) + b * sin(w)) * r)
		ring.append([zeile, m, t])
	for k in range(reihen):
		for s in range(ecken):
			for q in [[k, s], [k + 1, s], [k, s + 1], [k, s + 1], [k + 1, s], [k + 1, s + 1]]:
				var p: Vector3 = ring[q[0]][0][q[1]]
				st.set_normal((p - ring[q[0]][1]).normalized())
				st.set_uv(Vector2(float(q[1]) / ecken * 2.0, ring[q[0]][2] * 6.0 * von.distance_to(bis)))
				st.set_color(Color(1, 0, 0))
				st.add_vertex(p)


func _anfang(saat: int) -> SurfaceTool:
	_zufall.seed = saat
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var holz: SurfaceTool = SurfaceTool.new()
	holz.begin(Mesh.PRIMITIVE_TRIANGLES)
	return holz


func _ende(holz: SurfaceTool, laub: Material, rinde: Material) -> ArrayMesh:
	var mesh: ArrayMesh = _st.commit()
	mesh.surface_set_material(0, laub)
	if holz != null:
		holz.commit(mesh)
		mesh.surface_set_material(1, rinde)
	return mesh


func tanne(saat: int, fein: int, laub: Material, rinde: Material) -> ArrayMesh:
	var holz: SurfaceTool = _anfang(saat)
	_stamm(holz, Vector3.ZERO, Vector3(0, 0.97, 0), 0.017, 0.002, [4, 6, 9][fein], [2, 4, 10][fein], 0.004)
	var kraenze: int = [8, 13, 25][fein]
	var aeste: int = [4, 5, 8][fein]
	for k in range(kraenze):
		var t: float = float(k) / (kraenze - 1)
		var y: float = lerpf(0.13, 0.955, pow(t, 0.92))
		var lang: float = lerpf(0.215, 0.030, pow(t, 0.80)) * _zufall.randf_range(0.88, 1.12)
		if k == 0:
			lang *= 0.75
		for i in range(aeste):
			var w: float = TAU * (i + _zufall.randf_range(-0.25, 0.25)) / aeste + k * 1.9
			var d: Vector3 = Vector3(cos(w), 0, sin(w))
			var l: float = lang * _zufall.randf_range(0.78, 1.15)
			var fall: float = lerpf(-0.42, 0.35, t) + _zufall.randf_range(-0.10, 0.10)
			var laengs: Vector3 = (d + Vector3(0, fall, 0)).normalized() * l
			var quer: Vector3 = Vector3(-d.z, 0, d.x) * l * [0.62, 0.52, 0.40][fein]
			var fuss: Vector3 = Vector3(0, y + _zufall.randf_range(-0.008, 0.008), 0)
			var n: Vector3 = (d * 0.75 + Vector3(0, 0.75, 0)).normalized()
			var hell: Vector2 = Vector2(0.10, lerpf(0.55, 1.0, t))
			var wind: Vector2 = Vector2(t * 0.8, t * 0.8 + 0.5)
			if fein == 0:
				_karte(fuss, laengs, quer, n, hell, wind)
				continue
			# Dachfoermig geknickt: von der Seite sieht man so keine Pappe.
			var hang: Vector3 = Vector3(0, l * 0.16, 0)
			_karte(fuss, laengs, quer - hang, n, hell, wind, 1)
			_karte(fuss, laengs, quer + hang, n, hell, wind, -1)
	return _ende(holz, laub, rinde)


func laubbaum(saat: int, fein: int, laub: Material, rinde: Material) -> ArrayMesh:
	var holz: SurfaceTool = _anfang(saat)
	_stamm(holz, Vector3.ZERO, Vector3(0, 0.55, 0), 0.026, 0.013, [4, 6, 9][fein], [2, 4, 8][fein], 0.012)
	var ballen: Array[Vector4] = [Vector4(0, 0.76, 0, 0.215)]
	for i in range(7):
		var w: float = TAU * i / 7.0 + _zufall.randf_range(-0.3, 0.3)
		var hoch: float = _zufall.randf_range(0.46, 0.74)
		var ab: float = _zufall.randf_range(0.15, 0.24)
		ballen.append(Vector4(cos(w) * ab, hoch, sin(w) * ab, _zufall.randf_range(0.13, 0.18)))
		if fein > 0:
			_stamm(holz, Vector3(0, hoch * 0.62, 0), Vector3(cos(w) * ab, hoch, sin(w) * ab), 0.010, 0.003, 5, 3, 0.006)
	var karten: int = [5, 13, 42][fein]
	var mitte: Vector3 = Vector3(0, 0.62, 0)
	for b in ballen:
		for i in range(karten):
			var r: Vector3 = Vector3(_zufall.randfn(), _zufall.randfn() * 0.85, _zufall.randfn()).normalized()
			var ort: Vector3 = Vector3(b.x, b.y, b.z) + r * b.w * _zufall.randf_range(0.55, 1.0)
			var g: float = b.w * [1.25, 0.85, 0.50][fein] * _zufall.randf_range(0.8, 1.25)
			var a: Vector3 = Vector3(_zufall.randfn(), _zufall.randfn(), _zufall.randfn()).normalized()
			var l: Vector3 = r.lerp(a, 0.6).cross(a).normalized()
			var q: Vector3 = l.cross(r.lerp(a, 0.55).normalized()).normalized()
			var n: Vector3 = ((ort - mitte).normalized() * 0.8 + r * 0.6 + Vector3(0, 0.35, 0)).normalized()
			var hell: float = clampf(0.30 + (ort.distance_to(mitte) - 0.06) * 2.4 + (ort.y - 0.62) * 0.8, 0.12, 1.0)
			_karte(ort - l * g, l * g * 2.0, q * g, n, Vector2(hell, hell), Vector2(0.7, 0.8))
	return _ende(holz, laub, rinde)


func busch(saat: int, laub: Material) -> ArrayMesh:
	_anfang(saat)
	for i in range(46):
		var r: Vector3 = Vector3(_zufall.randfn(), absf(_zufall.randfn()), _zufall.randfn()).normalized()
		var ort: Vector3 = r * Vector3(0.55, 0.80, 0.55) * _zufall.randf_range(0.5, 1.0)
		var a: Vector3 = Vector3(_zufall.randfn(), _zufall.randfn(), _zufall.randfn()).normalized()
		var l: Vector3 = r.cross(a).normalized()
		var q: Vector3 = l.cross(r.lerp(a, 0.5).normalized()).normalized()
		var g: float = _zufall.randf_range(0.20, 0.32)
		var hell: float = clampf(0.25 + ort.y * 0.9, 0.2, 1.0)
		_karte(ort - l * g, l * g * 2.0, q * g, (r + Vector3(0, 0.4, 0)).normalized(), Vector2(hell, hell), Vector2(0.4, 0.5))
	return _ende(null, laub, null)


func gras(saat: int, stoff: Material) -> ArrayMesh:
	_anfang(saat)
	for i in range(3):
		var w: float = PI * i / 3.0 + _zufall.randf_range(-0.2, 0.2)
		var d: Vector3 = Vector3(cos(w), 0, sin(w)) * 0.85
		var nei: Vector3 = Vector3(-d.z, 0, d.x) * _zufall.randf_range(-0.25, 0.25)
		var ecken: Array[Vector3] = [-d, d, d + nei + Vector3.UP, -d + nei + Vector3.UP]
		var uv: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in [0, 1, 2, 0, 2, 3]:
			_st.set_color(Color(1.0 if k > 1 else 0.45, 0.35 if k > 1 else 0.0, 0))
			_st.set_normal(Vector3.UP)
			_st.set_uv(uv[k])
			_st.add_vertex(ecken[k])
	return _ende(null, stoff, null)


func stein(saat: int, stoff: Material) -> ArrayMesh:
	var rau: FastNoiseLite = FastNoiseLite.new()
	rau.seed = saat
	rau.frequency = 0.9
	rau.fractal_octaves = 4
	var kugel: SphereMesh = SphereMesh.new()
	kugel.radius = 1.0
	kugel.height = 2.0
	kugel.radial_segments = 22
	kugel.rings = 12
	var werkzeug: MeshDataTool = MeshDataTool.new()
	var roh: ArrayMesh = ArrayMesh.new()
	roh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, kugel.get_mesh_arrays())
	werkzeug.create_from_surface(roh, 0)
	for i in range(werkzeug.get_vertex_count()):
		var p: Vector3 = werkzeug.get_vertex(i)
		var q: Vector3 = p.clamp(Vector3(-0.72, -0.6, -0.78), Vector3(0.80, 0.62, 0.70))
		werkzeug.set_vertex(i, q * (1.0 + 0.42 * rau.get_noise_3dv(p * 1.3)) * Vector3(1.0, 0.8, 0.85))
	roh.clear_surfaces()
	werkzeug.commit_to_surface(roh)
	var st: SurfaceTool = SurfaceTool.new()
	st.create_from(roh, 0)
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, stoff)
	return mesh
