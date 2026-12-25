extends RefCounted

## Trailer Nr. 7: alles, was am Strand Sturm und Wasser macht. Welle ueber der Linse (strandlinse.gdshader), Wasser am Koerper der Lamia
## (strandkranz, strandtropfen), die drei Perlen (perle, perlenschein, strandkrone) und ihre Schaumwirbel (schaumwirbel). Im zweiten Teil
## laufen die Wirbel in die Bucht hinaus; dazu die Wasserhose (wasserhose.gd), Spuren, Regen und Ringe auf dem Wasser (strand_regen.gd) und
## der Dunst am Schluss (strand_dunst.gd). Alles haengt nur an der Bildzeit.

const Zeit: GDScript = preload("res://tools/trailer/strand_zeit.gd")
const Hose: GDScript = preload("res://tools/trailer/wasserhose.gd")
const Regen: GDScript = preload("res://tools/trailer/strand_regen.gd")
const Dunst: GDScript = preload("res://tools/trailer/strand_dunst.gd")
const SPUR: String = "D:/game/gymnastikschuh/einheiten/out/trailer/karten/lamia_spur.json"
const PERLE: Color = Color(0.16, 1.0, 0.62)
## Perlen: erscheinen in der Klaue, fallen; ZIEL ist der Abstand des Aufschlags (x, z) zur Klaue im Augenblick des Loslassens
const DA: float = 8.00
const FAELLT: Array[float] = [8.76, 8.84, 8.94]
## Mitte der drei Aufschlaege (x, z); ZIEL liegt darum herum
const SAAT: Vector2 = Vector2(-1.088, 3.615)
const ZIEL: Array[Vector2] = [Vector2(0.02, 0.02), Vector2(-0.52, -0.10), Vector2(-0.24, -0.56)]
const FALLZEIT: float = 0.42
const PERLE_R: float = 0.030
## Nachleuchten im Fall: so viele Lichter je Perle, Abstand (s)
const SCHWEIF: int = 7
const SCHWEIF_T: float = 0.016
## Schaumwirbel: groesster Halbmesser, so lange waechst er (s), Tempo der Drehung (rad/s)
const WIRBEL_R: float = 0.37
const WAECHST: float = 1.55
const DREHT: float = 6.2
## Ab hier kreisen sie umeinander und wandern hinaus (s); Richtung aufs Meer
const WANDERT: float = 9.35
const HINAUS: Vector2 = Vector2(-0.90, -0.44)
## Ab Zeit.HINAUS schiessen sie zum Ort der Wasserhose: Zeit, Ort. Im Bogen am Rand des Bildes entlang, das nach links schwenkt, zwischen
## den Strohpuppen hindurch. Dabei kreisen sie bis KREIST m auseinander und werden WEIT_R m gross.
const LAUFBAHN: Array = [[10.67, Vector2(-1.7, 2.6)], [10.92, Vector2(-1.95, 0.3)], [11.17, Vector2(-2.1, -3.2)], [11.42, Vector2(-3.0, -6.8)],
	[11.67, Vector2(-5.6, -8.4)], [11.92, Vector2(-9.7, -9.6)], [12.17, Vector2(-15.6, -11.2)], [12.42, Vector2(-23.0, -12.7)], [ANKUNFT, Vector2(-31.8, -13.2)],
	[12.93, Vector2(-31.6, -13.7)]]
const ANKUNFT: float = 12.68
const KREIST: float = 1.25
const WEIT_R: float = 2.3
## Wasser am Koerper: so lange tropft sie
const NASS_BIS: float = 4.6
const TROPFEN: int = 420
const QUELLEN: Array[String] = ["hand.L", "forearm.L", "upper_arm.L", "hand.R", "forearm.R", "upper_arm.R", "zopf10", "zopf6", "locke10", "locke5", "head", "spine", "tail13", "tail16"]

var _szene: SceneTree = null
var _decke: CanvasLayer = null
var _linse: ShaderMaterial = null
var _kranz: MeshInstance3D = null
var _tropfen: MultiMesh = null
var _tropfen_inst: MultiMeshInstance3D = null
var _spritzer: MultiMesh = null
var _spritzer_inst: MultiMeshInstance3D = null
var _perlen: Array[MeshInstance3D] = []
var _scheine: Array[MeshInstance3D] = []
var _schweife: Array[MeshInstance3D] = []
var _ziele: Array[Vector2] = []
var _lichter: Array[OmniLight3D] = []
var _kronen: Array[MeshInstance3D] = []
var _wirbel: MeshInstance3D = null
var _spur: Dictionary = {}
## Je 1/24 s die Orte der QUELLEN (Welt), sobald die Figur im Baum haengt
var _quellen: Array[PackedVector3Array] = []
var _hose: RefCounted = null
var _regen: RefCounted = null
var _dunst: RefCounted = null


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	_decke = CanvasLayer.new()
	_decke.layer = 10
	szene._buehne.add_child(_decke)
	var flaeche: ColorRect = ColorRect.new()
	flaeche.size = Vector2(szene._buehne.size)
	_linse = szene._stoff("strandlinse")
	flaeche.material = _linse
	_decke.add_child(flaeche)
	if FileAccess.file_exists(SPUR):
		_spur = JSON.parse_string(FileAccess.get_file_as_string(SPUR))
	_kranz = _flaeche("strandkranz", 72, 3)
	_wirbel = _flaeche("schaumwirbel", 150, 6)
	_tropfen_inst = _schwarm(TROPFEN)
	_tropfen = _tropfen_inst.multimesh
	_spritzer_inst = _schwarm(3 * 34)
	_spritzer = _spritzer_inst.multimesh
	var kugel: SphereMesh = SphereMesh.new()
	kugel.radius = PERLE_R
	kugel.height = 2.0 * PERLE_R
	for i in 3:
		_perlen.append(szene._setzen(kugel, szene._stoff("perle", {"eigen": i * 2.7, "perle": _v(PERLE)}), Vector3.ZERO))
		var schein: MeshInstance3D = szene._setzen(QuadMesh.new(), szene._stoff("perlenschein", {"perle": _v(PERLE)}), Vector3.ZERO)
		schein.material_override.render_priority = 9
		_scheine.append(schein)
		for k in SCHWEIF:
			_schweife.append(szene._setzen(schein.mesh, szene._stoff("perlenschein", {"perle": _v(PERLE)}), Vector3.ZERO))
			_schweife[-1].material_override.render_priority = 9
		var licht: OmniLight3D = OmniLight3D.new()
		licht.light_color = Color(0.20, 0.85, 1.0)
		licht.omni_range = 1.5
		licht.omni_attenuation = 1.3
		szene._buehne.add_child(licht)
		_lichter.append(licht)
		var krone: MeshInstance3D = szene._setzen(_rohr(48, 8), szene._stoff("strandkrone", {"eigen": i * 4.1, "perle": _v(PERLE)}), Vector3.ZERO)
		krone.material_override.render_priority = 8
		krone.extra_cull_margin = 1.0
		_kronen.append(krone)
	_hose = Hose.new()
	_hose.aufstellen(szene, self)
	_regen = Regen.new()
	_regen.aufstellen(szene, self)
	_dunst = Dunst.new()
	_dunst.aufstellen(szene)


static func _v(farbe: Color) -> Vector3:
	return Vector3(farbe.r, farbe.g, farbe.b)


## Waagerechtes Netz (Kante 1) fuer Schichten auf dem Wasser; die Shader setzen es selbst in die Welt.
func _flaeche(stoff: String, teile: int, rang: int) -> MeshInstance3D:
	var netz: PlaneMesh = PlaneMesh.new()
	netz.size = Vector2.ONE
	netz.subdivide_width = teile
	netz.subdivide_depth = teile
	var inst: MeshInstance3D = _szene._setzen(netz, _szene._stoff(stoff), Vector3.ZERO)
	inst.material_override.render_priority = rang
	inst.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 20, 120))
	return inst


func _schwarm(anzahl: int) -> MultiMeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2, 2)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = anzahl
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = _szene._stoff("strandtropfen", {"perle": _v(PERLE)})
	inst.material_override.render_priority = 8
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 20, 40))
	_szene._buehne.add_child(inst)
	return inst


static func _rohr(rund: int, hoch: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in hoch + 1:
		for i in rund + 1:
			st.set_uv(Vector2(float(i) / rund, float(j) / hoch))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(cos(TAU * i / rund), float(j) / hoch, sin(TAU * i / rund)))
	for j in hoch:
		for i in rund:
			var a: int = j * (rund + 1) + i
			for k in [a, a + 1, a + rund + 1, a + 1, a + rund + 2, a + rund + 1]:
				st.add_index(k)
	return st.commit()


static func _zufall(i: int, k: float) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)


## Wasserspiegel (r) und Sand (g) rund um `mitte` als kleine Karte fuer die Shader.
func _spiegel(inst: MeshInstance3D, mitte: Vector2, breit: float, zeit: float) -> void:
	const N: int = 24
	var werte: PackedFloat32Array = PackedFloat32Array()
	werte.resize(N * N * 2)
	for j in N:
		for i in N:
			var x: float = mitte.x + ((i + 0.5) / N - 0.5) * breit
			var z: float = mitte.y + ((j + 0.5) / N - 0.5) * breit
			werte[(j * N + i) * 2] = _szene._wasser(x, z, zeit)
			werte[(j * N + i) * 2 + 1] = _szene._boden(x, z)
	var bild: Image = Image.create_from_data(N, N, false, Image.FORMAT_RGF, werte.to_byte_array())
	inst.material_override.set_shader_parameter("spiegel", ImageTexture.create_from_image(bild))
	inst.material_override.set_shader_parameter("feld", Vector3(mitte.x, mitte.y, breit))


func stellen(zeit: float) -> void:
	_decke.visible = zeit < 2.5
	_linse.set_shader_parameter("zeit", zeit)
	_koerper(zeit)
	_perlen_stellen(zeit)
	_hose.stellen(zeit)
	_regen.stellen(zeit)
	_dunst.stellen(zeit)


# ---------------------------------------------------------------- Wasser am Koerper

func _koerper(zeit: float) -> void:
	_kranz.visible = zeit < 5.2
	_tropfen_inst.visible = zeit < NASS_BIS + 0.8
	if _kranz.visible:
		var ort: Vector3 = _szene._lamia(zeit).origin
		var weg: Array[Vector4] = []
		for i in 14:
			var alt: float = i * 0.13
			var a: Vector3 = _ort(zeit - alt)
			weg.append(Vector4(a.x, a.z, alt, clampf((_ort(zeit - alt + 0.05) - _ort(zeit - alt - 0.05)).length() * 10.0 / 1.45, 0.0, 1.0)))
		var vorn: Vector3 = (_ort(zeit + 0.05) - _ort(zeit - 0.05)).normalized()
		var schwanz: Array[Vector4] = []
		for i in 14:
			var hinten: float = float(_spur.get("lang", 1.76)) * i / 13.0
			var p: Vector2 = _schwanz(zeit, hinten)
			var halb: float = lerpf(0.0975, 0.012, float(i) / 13.0)
			var tief: float = _szene._wasser(p.x, p.y, zeit) - _szene._boden(p.x, p.y) - 2.0 * halb
			schwanz.append(Vector4(p.x, p.y, halb, 1.0 - smoothstep(0.02, 0.30, tief)))
		_spiegel(_kranz, Vector2(ort.x, ort.z) - Vector2(vorn.x, vorn.z) * 0.5, 5.0, zeit)
		var stoff: ShaderMaterial = _kranz.material_override
		stoff.set_shader_parameter("weg", weg)
		stoff.set_shader_parameter("schwanz", schwanz)
		stoff.set_shader_parameter("fahrt", Vector2(vorn.x, vorn.z))
		var tiefe: float = _szene._wasser(ort.x, ort.z, zeit) - ort.y
		stoff.set_shader_parameter("rumpf", lerpf(0.10, 0.18, smoothstep(0.1, 0.8, tiefe)))
		stoff.set_shader_parameter("kraft", smoothstep(0.0, 0.08, tiefe))
	if _tropfen_inst.visible:
		_tropfen_stellen(zeit)


## Ihr Ort; vor Bild 0 gerade nach hinten verlaengert.
func _ort(zeit: float) -> Vector3:
	if zeit >= 0.0:
		return _szene._lamia(zeit).origin
	var a: Vector3 = _szene._lamia(0.0).origin
	return a + (_szene._lamia(0.05).origin - a) * (zeit / 0.05)


## Punkt der Schwanzlinie `hinten` Meter hinter dem Aufsetzpunkt.
func _schwanz(zeit: float, hinten: float) -> Vector2:
	if _spur.is_empty():
		var o: Vector3 = _ort(zeit - hinten / 1.3)
		return Vector2(o.x, o.z)
	var auf: Array = _spur["auf"]
	var f: float = clampf(zeit * 24.0, 0.0, auf.size() - 1.001)
	var s: float = (lerpf(auf[int(f)], auf[int(f) + 1], f - int(f)) - hinten) / float(_spur["schritt"])
	var punkte: Array = _spur["punkte"]
	s = clampf(s, 0.0, punkte.size() - 1.001)
	var a: Array = punkte[int(s)]
	var b: Array = punkte[int(s) + 1]
	return Vector2(a[0], a[1]).lerp(Vector2(b[0], b[1]), s - int(s))


## Orte von Haenden, Armen und Haar je 1/24 s aus dem Clip lesen; ohne die Figur feste Stellen um ihren Weg.
func _abtasten(jetzt: float) -> void:
	var figur: RefCounted = _szene._teile.get("strand_lamia")
	var knochen: Skeleton3D = null
	if figur != null and figur.get("_figur") != null:
		var gefunden: Array[Node] = figur._figur.find_children("*", "Skeleton3D", true, false)
		knochen = gefunden[0] if not gefunden.is_empty() else null
		if knochen == null or not knochen.is_inside_tree():
			return
	for f in int(NASS_BIS * 24.0) + 3:
		var orte: PackedVector3Array = PackedVector3Array()
		if knochen != null:
			figur.stellen(f / 24.0)
		for i in QUELLEN.size():
			var k: int = knochen.find_bone(QUELLEN[i]) if knochen != null else -1
			if k >= 0:
				orte.append(knochen.global_transform * knochen.get_bone_global_pose(k).origin)
			else:
				orte.append(_szene._lamia(f / 24.0) * Vector3(0.5 * sin(i * 2.4), 1.0 + 0.5 * cos(i * 1.7), 0.1))
		_quellen.append(orte)
	if knochen != null:
		figur.stellen(jetzt)


func _quelle(nr: int, zeit: float) -> Vector3:
	var f: float = clampf(zeit * 24.0, 0.0, _quellen.size() - 1.001)
	return _quellen[int(f)][nr].lerp(_quellen[int(f) + 1][nr], f - int(f))


func _tropfen_stellen(zeit: float) -> void:
	if _quellen.is_empty():
		_abtasten(zeit)
	if _quellen.is_empty():
		return
	const LEBT: float = 0.62
	for i in TROPFEN:
		var takt: float = zeit / LEBT + float(i) / TROPFEN
		var s: float = fposmod(takt, 1.0) * LEBT
		var geboren: float = zeit - s
		var nr: int = i + TROPFEN * int(floor(takt))
		var da: bool = _zufall(nr, 1.0) < 1.0 - smoothstep(0.6, NASS_BIS, geboren)
		var ort: Vector3 = Vector3(0, -50, 0)
		var lauf: Vector3 = Vector3.DOWN
		var g: float = 0.0001
		var art: Color = Color(0, 0, 0, 0)
		if da and _zufall(nr, 2.0) < 0.66:
			# von Armen, Haar und Huefte
			var q: int = int(_zufall(nr, 3.0) * 13.0)
			var u: float = _zufall(nr, 4.0)
			var a: Vector3 = _quelle(q, geboren).lerp(_quelle(q + 1, geboren), u) if q in [0, 1, 3, 4, 6, 8] else _quelle(q, geboren)
			var schwung: Vector3 = (_quelle(q, geboren + 0.04) - _quelle(q, geboren - 0.04)) / 0.08
			lauf = schwung * 0.55 + Vector3(_zufall(nr, 5.0) - 0.5, 0.1, _zufall(nr, 6.0) - 0.5) * 0.35
			ort = a + Vector3(_zufall(nr, 7.0) - 0.5, -0.6, _zufall(nr, 8.0) - 0.5) * 0.09
			g = lerpf(0.0045, 0.010, pow(_zufall(nr, 9.0), 2.0))
			art = Color(1.6, 0.95, 0.0, 0.35)
		elif _zufall(nr, 2.0) >= 0.66:
			# Spritzer vom Bug, wo der Rumpf das Wasser teilt
			var o: Vector3 = _ort(geboren)
			var v: Vector3 = (_ort(geboren + 0.04) - _ort(geboren - 0.04)) / 0.08
			var tief: float = _szene._wasser(o.x, o.z, geboren) - o.y
			if tief > 0.03 and _zufall(nr, 1.0) < 0.9 * smoothstep(0.03, 0.4, tief):
				var w: float = (_zufall(nr, 3.0) - 0.5) * 3.4
				var aus: Vector3 = v.normalized().rotated(Vector3.UP, w)
				ort = o + aus * 0.19
				ort.y = _szene._wasser(ort.x, ort.z, geboren)
				lauf = aus * lerpf(0.4, 1.0, _zufall(nr, 4.0)) + v * 0.45 + Vector3.UP * lerpf(0.6, 1.9, pow(_zufall(nr, 5.0), 1.6))
				g = lerpf(0.004, 0.012, pow(_zufall(nr, 6.0), 2.0))
				art = Color(0.8, 0.95, 0.0, 0.75)
		_tropfen.set_instance_transform(i, _flug(ort, lauf, s, g, zeit, 9.81))
		_tropfen.set_instance_custom_data(i, art)


## Wurfbahn; im Wasser ist Schluss.
func _flug(ort: Vector3, lauf: Vector3, s: float, g: float, zeit: float, schwer: float) -> Transform3D:
	var p: Vector3 = ort + lauf * s + Vector3.DOWN * (0.5 * schwer * s * s)
	var v: Vector3 = lauf + Vector3.DOWN * schwer * s
	if p.y < -20.0 or p.y < _szene._wasser(p.x, p.z, zeit) or p.y < _szene._boden(p.x, p.z):
		return Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -50, 0))
	var vorn: Vector3 = v.normalized() if v.length() > 0.01 else Vector3.DOWN
	var quer: Vector3 = vorn.cross(Vector3.UP if absf(vorn.y) < 0.98 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(vorn, quer.cross(vorn), quer).scaled_local(Vector3.ONE * g), p)


# ---------------------------------------------------------------- Perlen und Schaumwirbel

func _klaue(zeit: float) -> Vector3:
	var figur: RefCounted = _szene._teile.get("strand_lamia")
	return figur.klaue(zeit) if figur != null and figur.has_method("klaue") else Vector3(-0.95, 0.52, 4.05)


## Lage der Perle i in der Klaue: ein kleines Dreieck, das sich langsam dreht.
func _in_klaue(i: int, zeit: float) -> Vector3:
	var w: float = TAU * (i + 1) / 3.0 + 0.8 * (zeit - DA)
	return _klaue(zeit) + Vector3(cos(w) * 0.036, 0.018 + 0.004 * sin(zeit * 5.0 + i * 2.0), sin(w) * 0.036)


## Sie rollt aus der Klaue: waagerecht gleichmaessig, senkrecht im Fall (u 0..1 bis zum Aufschlag)
func _im_fall(i: int, u: float, spiegel: float) -> Vector3:
	var a: Vector3 = _in_klaue(i, FAELLT[i])
	return Vector3(lerpf(a.x, _ziele[i].x, u), lerpf(a.y, spiegel, 0.12 * u + 0.88 * u * u), lerpf(a.z, _ziele[i].y, u))


func _aufschlag(i: int) -> float:
	return FAELLT[i] + FALLZEIT


## 0..1: so weit sind die Wirbel auf dem Weg zur Wasserhose
func hinaus(zeit: float) -> float:
	return smoothstep(Zeit.HINAUS, ANKUNFT, zeit)


## Mitte des Wirbels i (x, z). Sie treffen nacheinander auf, beginnen umeinander zu kreisen und wandern zusammen hinaus; dann schiessen sie
## umeinander kreisend zum Ort der Wasserhose und fallen dort in einen Strudel zusammen.
func wirbel_ort(i: int, zeit: float) -> Vector2:
	var mitte: Vector2 = (_ziele[0] + _ziele[1] + _ziele[2]) / 3.0
	var ab: Vector2 = _ziele[i] - mitte
	var t: float = maxf(zeit - WANDERT, 0.0)
	# weicher Anlauf: Tempo waechst in 1,2 s auf den vollen Wert
	var lauf: float = t * t / (2.0 * 1.2) if t < 1.2 else t - 0.6
	ab = ab.rotated(1.15 * lauf) * (1.0 + 0.16 * smoothstep(0.0, 1.2, t) + 0.35 * maxf(t - 1.2, 0.0))
	var alt: Vector2 = mitte + HINAUS * (0.30 * lauf + 0.55 * maxf(t - 1.0, 0.0) * maxf(t - 1.0, 0.0))
	var s: float = maxf(zeit - Zeit.HINAUS, 0.0)
	if s <= 0.0:
		return alt + ab
	var k: int = 0
	while k < LAUFBAHN.size() - 3 and zeit > LAUFBAHN[k + 1][0]:
		k += 1
	var a: Array = LAUFBAHN[k]
	var b: Array = LAUFBAHN[k + 1]
	var v: Array = LAUFBAHN[maxi(k - 1, 0)]
	var n: Array = LAUFBAHN[k + 2]
	var dauer: float = b[0] - a[0]
	var u: float = clampf((zeit - a[0]) / dauer, -0.6, 1.0)
	var va: Vector2 = (b[1] - v[1]) / (b[0] - v[0])
	var vb: Vector2 = (n[1] - a[1]) / (n[0] - a[0])
	var bahn: Vector2 = a[1] + va * u * dauer
	if u > 0.0:
		bahn = (a[1] as Vector2).bezier_interpolate(a[1] + va * dauer / 3.0, b[1] - vb * dauer / 3.0, b[1], u)
	var weg: float = hinaus(zeit)
	var kreis: float = lerpf(ab.length(), 0.0, weg) + KREIST * 4.0 * weg * (1.0 - weg)
	return alt.lerp(bahn, smoothstep(Zeit.HINAUS, 10.80, zeit)) + ab.normalized().rotated(2.6 * s * s) * kreis


func wirbel_halb(i: int, zeit: float) -> float:
	var u: float = clampf((zeit - _aufschlag(i)) / WAECHST, 0.0, 1.0)
	return lerpf(lerpf(0.05, WIRBEL_R, 1.0 - pow(1.0 - u, 1.8)), WEIT_R, hinaus(zeit))


func _perlen_stellen(zeit: float) -> void:
	if _ziele.is_empty():
		for i in 3:
			_ziele.append(SAAT + ZIEL[i])
	var schwund: float = 1.0 - smoothstep(ANKUNFT - 0.10, ANKUNFT + 0.30, zeit)
	_wirbel.visible = zeit > FAELLT[0] and schwund > 0.0
	_spritzer_inst.visible = zeit > _aufschlag(0) and zeit < _aufschlag(2) + 0.9
	var wirbel: Array[Vector4] = []
	var stand: Array[Vector4] = []
	for i in 3:
		var treff: float = _aufschlag(i)
		var alt: float = zeit - treff
		var wo: Vector2 = wirbel_ort(i, zeit)
		var halb: float = wirbel_halb(i, zeit)
		var spiegel: float = _szene._wasser(_ziele[i].x, _ziele[i].y, treff)
		var ort: Vector3 = Vector3.ZERO
		var schein: float = 0.0
		if zeit < FAELLT[i]:
			ort = _in_klaue(i, zeit)
			schein = smoothstep(DA + i * 0.10, DA + 0.35 + i * 0.10, zeit)
		elif alt < 0.0:
			ort = _im_fall(i, (zeit - FAELLT[i]) / FALLZEIT, spiegel)
			schein = 1.0
		else:
			ort = Vector3(wo.x, spiegel - minf(0.22 * alt, 0.045), wo.y)
			schein = 1.0
		_perlen[i].visible = schein > 0.0 and alt < 0.35
		_perlen[i].position = ort
		_perlen[i].rotation = Vector3(0.4 * i, zeit * 2.0, 0.3)
		_perlen[i].scale = Vector3.ONE * maxf(schein, 0.01)
		_perlen[i].material_override.set_shader_parameter("kraft", 0.75 + 0.25 * schein)
		_scheine[i].visible = schein > 0.0 and alt < 0.30
		_scheine[i].position = ort
		_scheine[i].scale = Vector3.ONE * lerpf(0.26, 0.56, smoothstep(FAELLT[i] - 0.1, FAELLT[i] + 0.15, zeit))
		_scheine[i].material_override.set_shader_parameter("kraft", schein * (0.80 + 0.08 * sin(zeit * 11.0 + i * 2.1)) * (1.0 - smoothstep(0.0, 0.30, alt)))
		for k in SCHWEIF:
			var licht: MeshInstance3D = _schweife[i * SCHWEIF + k]
			var her: float = (zeit - (k + 1) * SCHWEIF_T - FAELLT[i]) / FALLZEIT
			licht.visible = her > 0.0 and her < 1.0
			if licht.visible:
				licht.position = _im_fall(i, her, spiegel)
				licht.scale = Vector3.ONE * lerpf(0.26, 0.09, float(k) / SCHWEIF)
				licht.material_override.set_shader_parameter("kraft", 0.75 * (1.0 - float(k) / SCHWEIF))
		_lichter[i].visible = schein > 0.0 and schwund > 0.0
		_lichter[i].position = ort + Vector3.UP * (0.02 if alt < 0.0 else 0.16)
		_lichter[i].light_energy = schein * lerpf(0.12, 0.50, smoothstep(-0.10, 0.05, alt))
		# Aufblitzen beim Aufschlag, danach ruhiges Glimmen in der Tiefe
		var glut: float = 0.0 if alt < 0.0 else (0.62 + 0.75 * exp(-alt * 3.0) + 0.07 * sin(zeit * 9.0 + i * 2.0)) * schwund
		wirbel.append(Vector4(_ziele[i].x if alt < 0.0 else wo.x, _ziele[i].y if alt < 0.0 else wo.y, halb, DREHT * maxf(alt, 0.0) + i * 2.1))
		stand.append(Vector4(smoothstep(0.10, 0.75, alt) * schwund * lerpf(1.0, 0.10, sqrt(hinaus(zeit))), smoothstep(0.02, 0.40, alt) * schwund, glut, alt if alt > 0.0 else -1.0))
		_krone(i, alt, spiegel)
	if _wirbel.visible:
		var mitte: Vector2 = (wirbel_ort(0, zeit) + wirbel_ort(1, zeit) + wirbel_ort(2, zeit)) / 3.0
		_spiegel(_wirbel, mitte, lerpf(3.0, 14.0, sqrt(hinaus(zeit))), zeit)
		_wirbel.material_override.set_shader_parameter("wirbel", wirbel)
		_wirbel.material_override.set_shader_parameter("stand", stand)


func _krone(i: int, alt: float, spiegel: float) -> void:
	var u: float = alt / 0.36
	_kronen[i].visible = u > 0.0 and u < 1.0
	if _kronen[i].visible:
		var auf: float = sin(minf(u * 1.25, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.55, 1.0, u) * 0.6)
		_kronen[i].position = Vector3(_ziele[i].x, spiegel - 0.004, _ziele[i].y)
		_kronen[i].scale = Vector3(lerpf(0.025, 0.115, sqrt(u)), 0.17 * auf + 0.001, lerpf(0.025, 0.115, sqrt(u)))
		_kronen[i].material_override.set_shader_parameter("alt", u)
	for k in 34:
		var nr: int = i * 34 + k
		var w: float = TAU * (k + 0.7 * _zufall(nr, 1.0)) / 34.0
		var hoch: float = lerpf(1.0, 2.35, _zufall(nr, 2.0))
		var weit: float = lerpf(0.25, 0.75, _zufall(nr, 3.0))
		if k < 4:
			# Der Nachstoss in der Mitte: ein paar Tropfen steigen gerade auf
			hoch = 2.1 + 0.25 * k
			weit = 0.06
		var s: float = alt - (0.10 if k < 4 else 0.02)
		var t: Transform3D = Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -50, 0))
		if s > 0.0 and s < 0.7:
			var r: Vector3 = Vector3(cos(w), 0.0, sin(w))
			t = _flug(Vector3(_ziele[i].x, spiegel + 0.01, _ziele[i].y) + r * 0.035, r * weit + Vector3.UP * hoch, s, lerpf(0.0045, 0.0125, pow(_zufall(nr, 4.0), 1.5)), alt + _aufschlag(i), 9.81)
		_spritzer.set_instance_transform(nr, t)
		_spritzer.set_instance_custom_data(nr, Color(0.7, 1.0, 0.75 * exp(-maxf(alt, 0.0) * 2.2), 0.6))
