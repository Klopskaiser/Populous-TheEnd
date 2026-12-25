extends RefCounted

## Trailer Nr. 7: Netze fuer den Strand aus Code: Kokospalmen in drei Feinheiten (jede Fieder einzeln, keine Alphatextur), Muscheln,
## Treibholz und Moewen. Farben und Wind der Palmen stehen in palme.gdshader (dort auch, was die Eckpunktfarben bedeuten).

var _st: SurfaceTool = SurfaceTool.new()
var _z: RandomNumberGenerator = RandomNumberGenerator.new()


func _punkt(p: Vector3, n: Vector3, uv: Vector2, farbe: Color) -> void:
	_st.set_normal(n)
	_st.set_uv(uv)
	_st.set_color(farbe)
	_st.add_vertex(p)


func _dreieck(a: Vector3, b: Vector3, c: Vector3, n: Vector3, uv: Array, farben: Array) -> void:
	_punkt(a, n, uv[0], farben[0])
	_punkt(b, n, uv[1], farben[1])
	_punkt(c, n, uv[2], farben[2])


## Rohr um eine Mittellinie; `farbe` bekommt den Anteil 0..1, uv.x liegt bei `art` + Umlauf/2.
func _rohr(mitte: PackedVector3Array, dick: PackedFloat32Array, ecken: int, art: float, farbe: Callable) -> void:
	var ringe: Array = []
	var weg: float = 0.0
	for k in mitte.size():
		var achse: Vector3 = (mitte[mini(k + 1, mitte.size() - 1)] - mitte[maxi(k - 1, 0)]).normalized()
		var a: Vector3 = achse.cross(Vector3(0.31, 0.12, 0.94)).normalized()
		var b: Vector3 = achse.cross(a)
		weg += mitte[k].distance_to(mitte[maxi(k - 1, 0)])
		var ring: Array = []
		for s in ecken + 1:
			var w: float = TAU * s / ecken
			var n: Vector3 = a * cos(w) + b * sin(w)
			ring.append([mitte[k] + n * dick[k], n, Vector2(art + 0.45 * s / ecken, weg), farbe.call(float(k) / (mitte.size() - 1))])
		ringe.append(ring)
	for k in mitte.size() - 1:
		for s in ecken:
			for q in [ringe[k][s], ringe[k + 1][s], ringe[k][s + 1], ringe[k][s + 1], ringe[k + 1][s], ringe[k + 1][s + 1]]:
				_punkt(q[0], q[1], q[2], q[3])


## Kokospalme, Fuss im Ursprung. `lehnt` = Versatz der Krone, fein 0..2.
func palme(saat: int, hoch: float, lehnt: Vector2, fein: int) -> ArrayMesh:
	_z.seed = saat
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var reihen: int = [5, 12, 30][fein]
	var mitte: PackedVector3Array = PackedVector3Array()
	var dick: PackedFloat32Array = PackedFloat32Array()
	for k in reihen + 1:
		var t: float = float(k) / reihen
		var bogen: float = pow(t, 1.75) if lehnt.length() < hoch * 0.45 else 1.0 - pow(1.0 - t, 1.6)
		mitte.append(Vector3(lehnt.x * bogen, hoch * (t if lehnt.length() < hoch * 0.45 else pow(t, 1.35)) - 0.25 * (1.0 - t), lehnt.y * bogen))
		dick.append(lerpf(0.150, 0.092, t) + 0.15 * exp(-t * 14.0) + (0.008 * (k & 1) if fein == 2 else 0.0) + 0.05 * exp(-pow((t - 1.0) * 16.0, 2.0)))
	_rohr(mitte, dick, [5, 7, 12][fein], 2.0, func(t: float) -> Color: return Color(lerpf(1.0, 0.55, smoothstep(0.85, 1.0, t)), t, 0.0, 0.0))
	var krone: Vector3 = mitte[-1]
	var zahl: int = [11, 16, 20][fein]
	for i in zahl:
		var u: float = float(i) / (zahl - 1)
		_wedel(krone + Vector3(0, 0.05, 0), i * 2.399 + _z.randf_range(-0.2, 0.2), lerpf(1.25, -0.42, pow(u, 0.85)) + _z.randf_range(-0.1, 0.1), _z.randf_range(3.0, 3.8) * lerpf(0.80, 1.0, u), u, fein)
	if fein > 0:
		for i in 7 if fein == 2 else 4:
			_nuss(krone + Vector3(cos(i * 2.2) * 0.20, -0.16 - 0.07 * (i % 3), sin(i * 2.2) * 0.20), 0.125, fein)
	return _st.commit()


func _nuss(ort: Vector3, r: float, fein: int) -> void:
	var m: PackedVector3Array = PackedVector3Array()
	var d: PackedFloat32Array = PackedFloat32Array()
	for k in 6:
		var w: float = PI * k / 5.0
		m.append(ort + Vector3(0, -cos(w) * r * 1.2, 0))
		d.append(maxf(sin(w) * r, 0.002))
	_rohr(m, d, 5 + fein * 2, 3.0, func(_t: float) -> Color: return Color(0.7, 1.0, 0.0, 0.0))


## Ein Wedel: Mittelrippe, die sich unter ihrem Gewicht biegt, daran beidseits schmale haengende Fiedern.
func _wedel(fuss: Vector3, wohin: float, steil: float, lang: float, alter: float, fein: int) -> void:
	var stufen: int = [7, 15, 32][fein]
	var aus: Vector3 = Vector3(cos(wohin), 0, sin(wohin))
	var quer: Vector3 = Vector3(-aus.z, 0, aus.x)
	var kenn: float = _z.randf() * 0.95 if alter < 0.86 or _z.randf() < 0.6 else 0.98
	var p: Vector3 = fuss
	var neig: float = steil
	var fall: float = _z.randf_range(1.15, 1.75) * lerpf(0.95, 0.8, alter)
	var dreh: float = _z.randf_range(-0.35, 0.35)
	var rippe: PackedVector3Array = PackedVector3Array([p])
	for k in stufen:
		var t: float = (k + 0.5) / stufen
		var ri: Vector3 = aus * cos(neig) + Vector3.UP * sin(neig)
		neig -= fall / stufen * (0.45 + 1.25 * t)
		p += ri * lang / stufen
		rippe.append(p)
	var licht: float = lerpf(0.95, 0.42, alter)
	for k in stufen:
		var t: float = float(k) / stufen
		var ri: Vector3 = (rippe[k + 1] - rippe[k]).normalized()
		var auf: Vector3 = quer.cross(ri).normalized()
		if auf.y < 0.0 and neig > -1.4:
			auf = -auf
		var q: Vector3 = quer.rotated(ri, dreh * t)
		if fein == 2:
			var d: float = 0.022 * (1.0 - t) + 0.004
			for v in [[q * d, -q * d], [auf * d, -auf * d]]:
				var fa: Color = Color(licht * 0.9, 1.0, t, kenn)
				var fb: Color = Color(licht * 0.9, 1.0, t + 1.0 / stufen, kenn)
				_dreieck(rippe[k] + v[0], rippe[k + 1] + v[0], rippe[k] + v[1], auf, [Vector2(0.9, t), Vector2(0.9, t), Vector2(0.9, t)], [fa, fb, fa])
				_dreieck(rippe[k] + v[1], rippe[k + 1] + v[0], rippe[k + 1] + v[1], auf, [Vector2(0.9, t), Vector2(0.9, t), Vector2(0.9, t)], [fa, fb, fb])
		if t < 0.10:
			continue
		var weit: float = lang * 0.235 * pow(sin(PI * clampf(0.16 + 0.80 * t, 0.0, 1.0)), 0.7) * _z.randf_range(0.9, 1.1)
		var breit: float = lang / stufen * [1.05, 0.95, 0.62][fein]
		for seite in [-1.0, 1.0]:
			var haengt: float = 0.30 + 0.75 * t + _z.randf_range(-0.12, 0.12) + 0.25 * alter
			var hin: Vector3 = (q * seite * 0.90 + ri * (0.42 + 0.55 * t) - auf * haengt * 0.45).normalized()
			var fuss_a: Vector3 = rippe[k] - ri * breit * 0.5
			var fuss_b: Vector3 = rippe[k] + ri * breit * 0.5
			var knick: Vector3 = rippe[k] + hin * weit * 0.55
			var spitze: Vector3 = knick + (hin - Vector3.UP * (0.35 + 0.45 * haengt)).normalized() * weit * 0.5
			var n: Vector3 = ri.cross(hin).normalized()
			if n.dot(auf) < 0.0:
				n = -n
			n = (n + Vector3.UP * 0.35).normalized()
			var c0: Color = Color(licht * 0.72, 1.0, t, kenn)
			var c1: Color = Color(licht, 1.0, minf(t + 0.10, 1.0), kenn)
			if fein == 2:
				var b: Vector3 = ri * breit * 0.42
				_dreieck(fuss_a, fuss_b, knick + b, n, [Vector2(0, t), Vector2(0, t), Vector2(0.5, t)], [c0, c0, c1])
				_dreieck(fuss_a, knick + b, knick - b, n, [Vector2(0, t), Vector2(0.5, t), Vector2(0.5, t)], [c0, c1, c1])
				_dreieck(knick - b, knick + b, spitze, (n + hin * 0.35).normalized(), [Vector2(0.5, t), Vector2(0.5, t), Vector2(1, t)], [c1, c1, c1])
			else:
				_dreieck(fuss_a, fuss_b, spitze, n, [Vector2(0, t), Vector2(0, t), Vector2(0.8, t)], [c0, c0, c1])


## Faechermuschel, etwa 1 breit, gewoelbt, mit Rippen.
func muschel() -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gitter: Array = []
	for k in 7:
		var zeile: Array = []
		for i in 25:
			var w: float = lerpf(-1.25, 1.25, i / 24.0)
			var r: float = k / 6.0
			zeile.append(Vector3(sin(w) * r * 0.55, 0.30 * sin(PI * minf(r * 0.62, 1.0)) * cos(w * 0.9) + 0.022 * r * (i & 1), cos(w) * r * 0.62 - 0.25))
		gitter.append(zeile)
	for k in 6:
		for i in 24:
			for q in [[k, i], [k + 1, i], [k, i + 1], [k, i + 1], [k + 1, i], [k + 1, i + 1]]:
				_st.set_color(Color(1, 1, 1).lerp(Color(0.95, 0.62, 0.50), absf(sin(q[0] * 1.3)) * 0.6))
				_st.add_vertex(gitter[q[0]][q[1]])
	_st.generate_normals()
	return _st.commit()


## Angeschwemmter Ast, rund `lang` m, mit zwei Stummeln.
func treibholz(saat: int, lang: float) -> ArrayMesh:
	_z.seed = saat
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var teile: Array = [[Vector3.ZERO, Vector3(1, 0.05, 0), lang, 0.085 * lang / 1.6]]
	for i in 3:
		teile.append([Vector3(lang * _z.randf_range(0.25, 0.8), 0.06, 0), Vector3(_z.randf_range(0.2, 0.8), _z.randf_range(0.4, 0.9), _z.randf_range(-0.8, 0.8)).normalized(), lang * _z.randf_range(0.12, 0.35), 0.035])
	for t in teile:
		var m: PackedVector3Array = PackedVector3Array()
		var d: PackedFloat32Array = PackedFloat32Array()
		for k in 11:
			var u: float = maxf((k - 0.9) / 9.1, 0.0)
			m.append(t[0] + t[1] * t[2] * u + Vector3(0, 0.05 * sin(u * 5.0 + saat), 0.13 * lang * 0.5 * sin(u * 3.6 + saat * 1.7)) * (t[2] / lang))
			d.append(t[3] * (1.0 - 0.65 * u) * _z.randf_range(0.95, 1.05) * (0.02 if k == 0 or k == 10 else 1.0))
		_rohr(m, d, 8, 2.0, func(_u: float) -> Color: return Color.WHITE)
	return _st.commit()


## Ein Fluegel der Moewe (nach +x), zwei Glieder; `spitze` dunkel.
func fluegel() -> ArrayMesh:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vorn: Array[Vector3] = [Vector3(0, 0, -0.10), Vector3(0.36, 0.09, -0.15), Vector3(0.72, 0.03, -0.02)]
	var hint: Array[Vector3] = [Vector3(0, 0, 0.12), Vector3(0.36, 0.08, 0.05), Vector3(0.70, 0.03, 0.03)]
	for k in 2:
		for q in [vorn[k], vorn[k + 1], hint[k], hint[k], vorn[k + 1], hint[k + 1]]:
			_st.set_color(Color(0.93, 0.95, 0.97) if q.x < 0.6 else Color(0.12, 0.13, 0.15))
			_st.add_vertex(q)
	_st.generate_normals()
	return _st.commit()
